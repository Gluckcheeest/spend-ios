import Foundation
import WatchConnectivity

/// Связь с часами: отправляет сводку, принимает траты с часов.
final class WatchBridge: NSObject, WCSessionDelegate {
    static let shared = WatchBridge()
    weak var store: SpendStore?

    func start(_ store: SpendStore) {
        self.store = store
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    private struct Quick: Codable { var name: String; var amount: Double; var categoryID: String? }
    private struct Card: Codable { var id: String; var name: String; var code: String; var colorHex: UInt32; var png: Data? }
    private struct Recent: Codable { var title: String; var amount: Double; var income: Bool; var symbol: String; var colorHex: UInt32; var date: Date }
    private struct Cat: Codable { var id: String; var name: String; var symbol: String; var colorHex: UInt32; var amount: Double }
    private struct Payment: Codable { var name: String; var amount: Double; var date: Date; var variable: Bool }
    private struct GoalItem: Codable { var name: String; var symbol: String; var colorHex: UInt32; var saved: Double; var target: Double }
    private struct Summary: Codable {
        var currency: String; var today: Double; var month: Double; var budget: Double?; var perDay: Double?; var quick: [Quick]
        var cards: [Card]?
        // Полноценные часы: ленты, категории, платежи, цели, темп бюджета.
        var expected: Double?
        var recent: [Recent]?
        var categories: [Cat]?
        var entry: [Cat]?
        var payments: [Payment]?
        var goals: [GoalItem]?
        var income: Double?
    }

    func push(_ d: AppData) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        let quick = d.templates.prefix(4).map { Quick(name: $0.name, amount: d.convert($0.amount, from: $0.currency, to: d.base), categoryID: $0.categoryID) }
        // Недавно показанные карты первыми; штрихкод рисуем здесь — на часах нет Core Image.
        let cards = d.loyaltyCards.sorted { ($0.lastShown ?? .distantPast) > ($1.lastShown ?? .distantPast) }.prefix(6).map {
            Card(id: $0.id.uuidString, name: $0.name, code: $0.code, colorHex: $0.colorHex, png: Barcode.uiImage($0.code, format: $0.format)?.pngData())
        }
        let span = d.budgetSpan
        let expected = min(1, max(0, Date().timeIntervalSince(span.start) / span.duration))
        let recent = d.txns.filter { $0.kind != .transfer && $0.excluded != true }.sorted { $0.date > $1.date }.prefix(10).map { t -> Recent in
            let c = d.category(t.categoryID)
            return Recent(title: t.merchant.isEmpty ? (t.note.isEmpty ? (c?.name ?? "") : t.note) : t.merchant, amount: d.baseAmount(t),
                          income: t.kind == .income, symbol: c?.symbol ?? "circle", colorHex: c?.colorHex ?? 0x94A3B8, date: t.date)
        }
        let cats = d.byCategory(.expense, in: span).filter { $0.category.id != "__none" }.prefix(6).map {
            Cat(id: $0.category.id, name: $0.category.name, symbol: $0.category.symbol, colorHex: $0.category.colorHex, amount: $0.sum)
        }
        // Для ввода на часах — категории, которыми пользуются чаще всего, остальные по порядку.
        var counts: [String: Int] = [:]
        for t in d.txns.suffix(300) where t.kind == .expense { if let top = d.topCategory(t.categoryID)?.id { counts[top, default: 0] += 1 } }
        let entry = d.categories.filter { $0.kind == .expense && $0.parentID == nil && !$0.isHidden }
            .sorted { (counts[$0.id] ?? 0, -$0.order) > (counts[$1.id] ?? 0, -$1.order) }.prefix(8)
            .map { Cat(id: $0.id, name: $0.name, symbol: $0.symbol, colorHex: $0.colorHex, amount: 0) }
        let payments = d.upcomingPayments(until: Date().addingTimeInterval(30 * 86_400)).filter { $0.kind == .expense }
            .sorted { $0.nextDate < $1.nextDate }.prefix(5)
            .map { Payment(name: $0.name, amount: d.convert($0.isVariable ? $0.estimate : $0.amount, from: $0.currency, to: d.base), date: $0.nextDate, variable: $0.isVariable) }
        let goals = d.goals.prefix(4).map { GoalItem(name: $0.name, symbol: $0.symbol, colorHex: $0.colorHex, saved: d.convert($0.saved, from: $0.currency, to: d.base), target: d.convert($0.target, from: $0.currency, to: d.base)) }
        let s = Summary(currency: d.base, today: d.spentToday, month: d.spentThisMonth, budget: d.budget, perDay: d.perDayAllowance, quick: Array(quick),
                        cards: cards.isEmpty ? nil : Array(cards), expected: expected, recent: Array(recent), categories: Array(cats), entry: Array(entry),
                        payments: Array(payments), goals: Array(goals), income: d.earned(in: span))
        guard let data = try? JSONEncoder().encode(s) else { return }
        try? WCSession.default.updateApplicationContext(["summary": data])
    }

    private func handle(_ msg: [String: Any]) {
        guard let amount = msg["add"] as? Double, amount > 0 else { return }
        let cat = (msg["category"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let note = msg["note"] as? String ?? ""
        DispatchQueue.main.async {
            guard let store = self.store else { return }
            store.change { d in
                d.add(Txn(kind: .expense, amount: amount, currency: d.base, accountID: d.defaultAccount?.id,
                          categoryID: cat ?? d.matchCategory(note)?.id, note: note, source: .manual))
            }
        }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        DispatchQueue.main.async { if let d = self.store?.data { self.push(d) } }
    }
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) { WCSession.default.activate() }
    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) { handle(message) }
    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) { handle(userInfo) }
}
