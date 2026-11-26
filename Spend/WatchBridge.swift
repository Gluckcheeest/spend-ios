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
    private struct Summary: Codable {
        var currency: String; var today: Double; var month: Double; var budget: Double?; var perDay: Double?; var quick: [Quick]
    }

    func push(_ d: AppData) {
        guard WCSession.isSupported(), WCSession.default.activationState == .activated, WCSession.default.isPaired, WCSession.default.isWatchAppInstalled else { return }
        let quick = d.templates.prefix(4).map { Quick(name: $0.name, amount: d.convert($0.amount, from: $0.currency, to: d.base), categoryID: $0.categoryID) }
        let s = Summary(currency: d.base, today: d.spentToday, month: d.spentThisMonth, budget: d.budget, perDay: d.perDayAllowance, quick: Array(quick))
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
