import SwiftUI
import WatchConnectivity

/// Spend на часах: сколько потрачено и осталось, быстрая запись траты.
@main
struct SpendWatchApp: App {
    @State private var model = WatchModel()
    var body: some Scene {
        WindowGroup { WatchHome().environment(model) }
    }
}

struct QuickItem: Codable, Hashable, Identifiable {
    var name: String
    var amount: Double
    var categoryID: String?
    var id: String { name + "\(amount)" }
}

struct WatchSummary: Codable {
    var currency: String = "EUR"
    var today: Double = 0
    var month: Double = 0
    var budget: Double?
    var perDay: Double?
    var quick: [QuickItem] = []
    /// Карты лояльности: штрихкод уже нарисован на телефоне.
    var cards: [WatchCard]? = nil
}

struct WatchCard: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var code: String
    var colorHex: UInt32
    var png: Data?
}

@Observable
final class WatchModel: NSObject, WCSessionDelegate {
    var summary = WatchSummary()
    var sent: String?

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: "summary"), let s = try? JSONDecoder().decode(WatchSummary.self, from: data) { summary = s }
        if WCSession.isSupported() { WCSession.default.delegate = self; WCSession.default.activate() }
    }

    func add(_ amount: Double, categoryID: String?, note: String) {
        let msg: [String: Any] = ["add": amount, "category": categoryID ?? "", "note": note]
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(msg, replyHandler: nil)
        } else {
            WCSession.default.transferUserInfo(msg)
        }
        summary.today += amount
        summary.month += amount
        sent = note.isEmpty ? String(format: "%.2f", amount) : note
    }

    private func apply(_ ctx: [String: Any]) {
        guard let data = ctx["summary"] as? Data, let s = try? JSONDecoder().decode(WatchSummary.self, from: data) else { return }
        UserDefaults.standard.set(data, forKey: "summary")
        DispatchQueue.main.async { self.summary = s }
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        apply(session.receivedApplicationContext)
    }
    func session(_ session: WCSession, didReceiveApplicationContext ctx: [String: Any]) { apply(ctx) }
    #if os(iOS)
    func sessionDidBecomeInactive(_ session: WCSession) {}
    func sessionDidDeactivate(_ session: WCSession) {}
    #endif
}

private func money(_ v: Double, _ code: String) -> String {
    v.formatted(.currency(code: code).precision(.fractionLength(v >= 100 ? 0 : 2)))
}

struct WatchHome: View {
    @Environment(WatchModel.self) private var model
    @State private var amount = 0.0
    @State private var entering = false

    var body: some View {
        let s = model.summary
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    if let b = s.budget {
                        let left = b - s.month
                        Gauge(value: min(max(s.month / b, 0), 1)) { EmptyView() } currentValueLabel: {
                            Text(money(abs(left), s.currency)).font(.system(.caption, design: .rounded).weight(.bold))
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(left < 0 ? .red : .mint)
                        .scaleEffect(1.4).padding(.vertical, 10)
                        Text(left < 0 ? "Перерасход" : "Осталось").font(.caption2).foregroundStyle(.secondary)
                        if let p = s.perDay { Text("В день можно \(money(p, s.currency))").font(.caption2).foregroundStyle(.mint) }
                    }
                    HStack {
                        VStack(alignment: .leading) { Text("Сегодня").font(.caption2).foregroundStyle(.secondary); Text(money(s.today, s.currency)).font(.headline) }
                        Spacer()
                        VStack(alignment: .trailing) { Text("Месяц").font(.caption2).foregroundStyle(.secondary); Text(money(s.month, s.currency)).font(.headline) }
                    }
                    Button { entering = true } label: { Label("Трата", systemImage: "plus") }.tint(.mint)
                    ForEach(s.quick) { q in
                        Button { model.add(q.amount, categoryID: q.categoryID, note: q.name) } label: {
                            HStack { Text(q.name).lineLimit(1); Spacer(); Text(money(q.amount, s.currency)).foregroundStyle(.secondary) }
                        }
                    }
                    if let sent = model.sent { Label("Записано: \(sent)", systemImage: "checkmark.circle.fill").font(.caption2).foregroundStyle(.mint) }
                    if let cards = s.cards, !cards.isEmpty {
                        Text("Карты лояльности").font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 6)
                        ForEach(cards) { c in
                            NavigationLink { WatchCardView(card: c) } label: {
                                HStack {
                                    Circle().fill(Color(red: Double((c.colorHex >> 16) & 0xFF) / 255, green: Double((c.colorHex >> 8) & 0xFF) / 255, blue: Double(c.colorHex & 0xFF) / 255)).frame(width: 12, height: 12)
                                    Text(c.name).lineLimit(1)
                                    Spacer()
                                    Image(systemName: "barcode").foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Spend")
            .sheet(isPresented: $entering) {
                VStack(spacing: 8) {
                    Text(money(amount, s.currency)).font(.title2.weight(.bold))
                        .focusable().digitalCrownRotation($amount, from: 0, through: 1000, by: 0.5, sensitivity: .medium)
                    Text("Крутите колёсико").font(.caption2).foregroundStyle(.secondary)
                    Button("Записать") { model.add(amount, categoryID: nil, note: ""); amount = 0; entering = false }
                        .tint(.mint).disabled(amount <= 0)
                }
            }
        }
    }
}


/// Штрихкод на часах: белый фон на весь экран, чтобы касса считала.
struct WatchCardView: View {
    var card: WatchCard
    var body: some View {
        VStack(spacing: 6) {
            if let data = card.png, let img = UIImage(data: data) {
                Image(uiImage: img).interpolation(.none).resizable().aspectRatio(contentMode: .fit)
                    .padding(6).background(Color.white).clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Text(card.code).font(.system(.caption2, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .navigationTitle(card.name)
    }
}
