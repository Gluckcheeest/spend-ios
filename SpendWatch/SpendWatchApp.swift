import SwiftUI
import WatchConnectivity

/// Spend на часах: бюджет и темп, быстрая запись с категорией, лента, категории, платежи, цели и карты лояльности.
@main
struct SpendWatchApp: App {
    @State private var model = WatchModel()
    var body: some Scene {
        WindowGroup { WatchRoot().environment(model) }
    }
}

// MARK: - Данные с телефона

struct QuickItem: Codable, Hashable, Identifiable {
    var name: String
    var amount: Double
    var categoryID: String?
    var id: String { name + "\(amount)" }
}

struct WatchRecent: Codable, Hashable, Identifiable {
    var title: String
    var amount: Double
    var income: Bool
    var symbol: String
    var colorHex: UInt32
    var date: Date
    var id: String { title + "\(date.timeIntervalSince1970)" }
}

struct WatchCat: Codable, Hashable, Identifiable {
    var id: String
    var name: String
    var symbol: String
    var colorHex: UInt32
    var amount: Double
}

struct WatchPayment: Codable, Hashable, Identifiable {
    var name: String
    var amount: Double
    var date: Date
    var variable: Bool
    var id: String { name + "\(date.timeIntervalSince1970)" }
}

struct WatchGoal: Codable, Hashable, Identifiable {
    var name: String
    var symbol: String
    var colorHex: UInt32
    var saved: Double
    var target: Double
    var id: String { name }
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
    var expected: Double? = nil
    var recent: [WatchRecent]? = nil
    var categories: [WatchCat]? = nil
    var entry: [WatchCat]? = nil
    var payments: [WatchPayment]? = nil
    var goals: [WatchGoal]? = nil
    var income: Double? = nil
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
        if let p = summary.perDay { summary.perDay = max(0, p - amount) }
        let cat = summary.entry?.first { $0.id == categoryID }
        summary.recent = [WatchRecent(title: note.isEmpty ? (cat?.name ?? "") : note, amount: amount, income: false,
                                      symbol: cat?.symbol ?? "circle", colorHex: cat?.colorHex ?? 0x94A3B8, date: Date())] + (summary.recent ?? [])
        sent = note.isEmpty ? (cat?.name ?? money(amount, summary.currency)) : note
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

func money(_ v: Double, _ code: String) -> String {
    v.formatted(.currency(code: code).precision(.fractionLength(abs(v) >= 100 ? 0 : 2)))
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

/// Цвета часов — как в тёмной теме телефона.
enum WatchPalette {
    static let accent = Color(hex: 0xFFB27A)
    static let income = Color(hex: 0x34D399)
    static let cyan = Color(hex: 0x22D3EE)
    static let amber = Color(hex: 0xFBBF24)
    static let coral = Color(hex: 0xFF7A70)
    static let indigo = Color(hex: 0x818CF8)
    static let violet = Color(hex: 0xA78BFA)
    static let card = Color(hex: 0x161619)
    static let muted = Color(hex: 0x9A9AA3)
}

// MARK: - Корень: страницы листаются колёсиком

struct WatchRoot: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let s = model.summary
        NavigationStack {
            TabView {
                OverviewPage().tag(0)
                AddPage().tag(1)
                if let r = s.recent, !r.isEmpty { RecentPage(items: r, currency: s.currency).tag(2) }
                if let c = s.categories, !c.isEmpty { CategoriesPage(items: c, currency: s.currency).tag(3) }
                if !(s.payments ?? []).isEmpty || !(s.goals ?? []).isEmpty { PlansPage(payments: s.payments ?? [], goals: s.goals ?? [], currency: s.currency).tag(4) }
                if let cards = s.cards, !cards.isEmpty { CardsPage(cards: cards).tag(5) }
            }
            .tabViewStyle(.verticalPage)
        }
    }
}

/// Свет страницы — как свет разделов на телефоне.
private struct PageGlow: ViewModifier {
    var tint: Color
    func body(content: Content) -> some View {
        content.containerBackground(LinearGradient(colors: [tint.opacity(0.45), tint.opacity(0.08), .black], startPoint: .top, endPoint: .bottom), for: .tabView)
    }
}

extension View { func pageGlow(_ tint: Color) -> some View { modifier(PageGlow(tint: tint)) } }

// MARK: Обзор

enum Pace { case calm, ahead, over }

struct OverviewPage: View {
    @Environment(WatchModel.self) private var model

    var body: some View {
        let s = model.summary
        let pace: Pace = {
            guard let b = s.budget, b > 0 else { return .calm }
            let p = s.month / b
            return p > 1 ? .over : (p > (s.expected ?? 1) + 0.05 ? .ahead : .calm)
        }()
        let tint: Color = pace == .over ? WatchPalette.coral : (pace == .ahead ? WatchPalette.amber : WatchPalette.income)
        ScrollView {
            VStack(spacing: 8) {
                if let b = s.budget {
                    let left = b - s.month
                    ZStack {
                        Circle().stroke(.white.opacity(0.12), lineWidth: 9)
                        Circle().trim(from: 0, to: min(max(s.month / b, 0), 1))
                            .stroke(AngularGradient(colors: pace == .calm ? [WatchPalette.cyan, tint] : [tint, tint], center: .center),
                                    style: StrokeStyle(lineWidth: 9, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        if let e = s.expected {
                            Capsule().fill(.white).frame(width: 3, height: 13)
                                .offset(y: -50).rotationEffect(.degrees(e * 360))
                        }
                        VStack(spacing: 0) {
                            Text(left < 0 ? String(localized: "Перерасход") : String(localized: "Осталось")).font(.caption2).foregroundStyle(WatchPalette.muted)
                            Text(money(abs(left), s.currency)).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                                .minimumScaleFactor(0.6).lineLimit(1)
                        }
                        .padding(.horizontal, 14)
                    }
                    .frame(width: 112, height: 112)
                    .accessibilityElement(children: .combine)
                    Text(pace == .over ? String(localized: "Перерасход") : (pace == .ahead ? String(localized: "Быстрее плана") : String(localized: "В графике")))
                        .font(.caption2.weight(.semibold)).foregroundStyle(tint)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(tint.opacity(0.18), in: Capsule())
                    if let p = s.perDay {
                        Text(String(localized: "В день можно") + " " + money(p, s.currency)).font(.footnote.weight(.semibold))
                    }
                } else {
                    Text(money(s.month, s.currency)).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    Text(String(localized: "Потрачено за месяц")).font(.caption2).foregroundStyle(WatchPalette.muted)
                }
                HStack(spacing: 6) {
                    stat(String(localized: "Сегодня"), money(s.today, s.currency), WatchPalette.accent)
                    stat(String(localized: "Месяц"), money(s.month, s.currency), WatchPalette.indigo)
                }
                if let sent = model.sent {
                    Label(String(localized: "Записано: \(sent)"), systemImage: "checkmark.circle.fill").font(.caption2).foregroundStyle(WatchPalette.income)
                }
            }
        }
        .navigationTitle("Embera")
        .pageGlow(tint)
    }

    private func stat(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2).foregroundStyle(tint)
            Text(value).font(.system(.footnote, design: .rounded).weight(.bold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8).background(WatchPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Запись траты

struct AddPage: View {
    @Environment(WatchModel.self) private var model
    @State private var amount = 0.0
    @State private var category: String?

    var body: some View {
        let s = model.summary
        ScrollView {
            VStack(spacing: 8) {
                Text(money(amount, s.currency)).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                    .foregroundStyle(amount > 0 ? .white : WatchPalette.muted)
                    .focusable()
                    .digitalCrownRotation($amount, from: 0, through: 2000, by: 0.5, sensitivity: .medium, isContinuous: false, isHapticFeedbackEnabled: true)
                    .accessibilityLabel(String(localized: "Сумма"))
                    .accessibilityValue(money(amount, s.currency))
                    .accessibilityAdjustableAction { dir in amount = max(0, amount + (dir == .increment ? 1 : -1)) }
                Text(String(localized: "Крутите колёсико")).font(.caption2).foregroundStyle(WatchPalette.muted)
                if let cats = s.entry, !cats.isEmpty {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
                        ForEach(cats) { c in
                            let on = category == c.id
                            Button { category = on ? nil : c.id } label: {
                                Image(systemName: c.symbol).font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(on ? .black : Color(hex: c.colorHex))
                                    .frame(width: 36, height: 36)
                                    .background(on ? Color(hex: c.colorHex) : Color(hex: c.colorHex).opacity(0.2), in: Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(c.name)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    if let c = cats.first(where: { $0.id == category }) { Text(c.name).font(.caption2.weight(.semibold)) }
                }
                Button {
                    model.add(amount, categoryID: category, note: "")
                    amount = 0; category = nil
                } label: { Label(String(localized: "Записать"), systemImage: "plus") }
                .tint(WatchPalette.accent).disabled(amount <= 0)
                ForEach(s.quick) { q in
                    Button { model.add(q.amount, categoryID: q.categoryID, note: q.name) } label: {
                        HStack { Text(q.name).lineLimit(1); Spacer(); Text(money(q.amount, s.currency)).foregroundStyle(WatchPalette.muted) }
                    }
                }
            }
        }
        .navigationTitle(String(localized: "Трата"))
        .pageGlow(WatchPalette.indigo)
    }
}

// MARK: Лента

struct RecentPage: View {
    var items: [WatchRecent]
    var currency: String

    var body: some View {
        List(items) { t in
            HStack(spacing: 8) {
                Image(systemName: t.symbol).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(hex: t.colorHex))
                    .frame(width: 28, height: 28).background(Color(hex: t.colorHex).opacity(0.2), in: Circle())
                VStack(alignment: .leading, spacing: 0) {
                    Text(t.title).font(.footnote.weight(.semibold)).lineLimit(1)
                    Text(t.date, format: .dateTime.day().month(.abbreviated).hour().minute()).font(.caption2).foregroundStyle(WatchPalette.muted)
                }
                Spacer(minLength: 0)
                Text((t.income ? "+" : "−") + money(t.amount, currency)).font(.footnote.weight(.bold)).monospacedDigit()
                    .foregroundStyle(t.income ? WatchPalette.income : .white)
            }
            .accessibilityElement(children: .combine)
        }
        .navigationTitle(String(localized: "Недавние"))
        .pageGlow(Color(hex: 0x60A5FA))
    }
}

// MARK: Категории месяца

struct CategoriesPage: View {
    var items: [WatchCat]
    var currency: String

    var body: some View {
        let total = max(items.reduce(0) { $0 + $1.amount }, 1)
        ScrollView {
            VStack(spacing: 8) {
                ForEach(items) { c in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack {
                            Image(systemName: c.symbol).foregroundStyle(Color(hex: c.colorHex)).font(.caption)
                            Text(c.name).font(.footnote.weight(.semibold)).lineLimit(1)
                            Spacer(minLength: 0)
                            Text(money(c.amount, currency)).font(.footnote.weight(.bold)).monospacedDigit()
                        }
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.1))
                                .overlay(alignment: .leading) { Capsule().fill(Color(hex: c.colorHex)).frame(width: g.size.width * c.amount / total) }
                        }
                        .frame(height: 5)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle(String(localized: "На что уходят деньги"))
        .pageGlow(WatchPalette.violet)
    }
}

// MARK: Платежи и цели

struct PlansPage: View {
    var payments: [WatchPayment]
    var goals: [WatchGoal]
    var currency: String

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if !payments.isEmpty {
                    Text(String(localized: "Платежи")).font(.caption2.weight(.semibold)).foregroundStyle(WatchPalette.muted)
                    ForEach(payments) { p in
                        HStack {
                            VStack(alignment: .leading, spacing: 0) {
                                Text(p.name).font(.footnote.weight(.semibold)).lineLimit(1)
                                Text(p.date, format: .relative(presentation: .named)).font(.caption2).foregroundStyle(WatchPalette.amber)
                            }
                            Spacer(minLength: 0)
                            Text((p.variable ? "~" : "") + money(p.amount, currency)).font(.footnote.weight(.bold)).monospacedDigit()
                        }
                        .padding(8).background(WatchPalette.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .accessibilityElement(children: .combine)
                    }
                }
                if !goals.isEmpty {
                    Text(String(localized: "Цели")).font(.caption2.weight(.semibold)).foregroundStyle(WatchPalette.muted).padding(.top, 4)
                    ForEach(goals) { g in
                        let p = g.target > 0 ? min(g.saved / g.target, 1) : 0
                        HStack(spacing: 8) {
                            ZStack {
                                Circle().stroke(.white.opacity(0.12), lineWidth: 4)
                                Circle().trim(from: 0, to: p).stroke(Color(hex: g.colorHex), style: StrokeStyle(lineWidth: 4, lineCap: .round)).rotationEffect(.degrees(-90))
                                Image(systemName: g.symbol).font(.system(size: 11, weight: .bold)).foregroundStyle(Color(hex: g.colorHex))
                            }
                            .frame(width: 32, height: 32)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(g.name).font(.footnote.weight(.semibold)).lineLimit(1)
                                Text("\(Int(p * 100))% · " + money(g.saved, currency)).font(.caption2).foregroundStyle(WatchPalette.muted)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
        .navigationTitle(String(localized: "Планы"))
        .pageGlow(WatchPalette.coral)
    }
}

// MARK: Карты лояльности

struct CardsPage: View {
    var cards: [WatchCard]
    var body: some View {
        List(cards) { c in
            NavigationLink { WatchCardView(card: c) } label: {
                HStack {
                    Circle().fill(Color(hex: c.colorHex)).frame(width: 12, height: 12)
                    Text(c.name).lineLimit(1)
                    Spacer()
                    Image(systemName: "barcode").foregroundStyle(WatchPalette.muted)
                }
            }
        }
        .navigationTitle(String(localized: "Карты лояльности"))
        .pageGlow(Color(hex: 0xA3E635))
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
                    .accessibilityLabel(String(localized: "Штрихкод"))
            }
            Text(card.code).font(.system(.caption2, design: .monospaced)).lineLimit(1).minimumScaleFactor(0.6)
        }
        .navigationTitle(card.name)
    }
}
