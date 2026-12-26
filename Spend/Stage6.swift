import SwiftUI
import Charts

// MARK: - Работа: две недели смен

/// Герой «Работы»: заработано за месяц и столбики часов за 14 дней; неоплаченные смены — штриховкой.
struct WorkHero: View {
    var shifts: [WorkShift]
    var earned: Double
    var base: String
    @Environment(SpendStore.self) private var store

    private struct Day: Identifiable { var date: Date; var paid: Double; var unpaid: Double; var id: Date { date } }

    private var days: [Day] {
        let cal = Cal.current, today = cal.startOfDay(for: Date())
        return (0..<14).reversed().compactMap { i in
            guard let d = cal.date(byAdding: .day, value: -i, to: today) else { return nil }
            let list = shifts.filter { cal.isDate($0.date, inSameDayAs: d) }
            return Day(date: d, paid: list.filter(\.paid).reduce(0) { $0 + $1.hours }, unpaid: list.filter { !$0.paid }.reduce(0) { $0 + $1.hours })
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Заработано в этом месяце")).font(.subheadline).foregroundStyle(Palette.muted)
            BigAmount(value: earned, currency: base, size: 44, color: Palette.income).moneyPrivacy(store.hide)
            let top = max(8, days.map { $0.paid + $0.unpaid }.max() ?? 0)
            let total = days.reduce(0) { $0 + $1.paid + $1.unpaid }
            HStack {
                Text(String(localized: "Последние 14 дней")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                Spacer()
                Text(String(localized: "\(String(format: "%.1f", total).replacingOccurrences(of: ".0", with: "")) ч")).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.amber)
            }
            // Каждый день — дорожка: видно и рабочие дни, и пустые.
            Chart(days) { d in
                BarMark(x: .value("d", d.date, unit: .day), yStart: .value("h", 0), yEnd: .value("h", top), width: .ratio(0.62))
                    .foregroundStyle(Palette.ink.opacity(0.06)).cornerRadius(5)
                BarMark(x: .value("d", d.date, unit: .day), y: .value("h", d.paid), width: .ratio(0.62))
                    .foregroundStyle(Palette.amber.gradient).cornerRadius(5)
                BarMark(x: .value("d", d.date, unit: .day), y: .value("h", d.unpaid), width: .ratio(0.62))
                    .foregroundStyle(Palette.amber.opacity(0.4)).cornerRadius(5)
            }
            .chartYScale(domain: 0...top)
            .chartYAxis(.hidden)
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { AxisValueLabel(format: .dateTime.weekday(.narrow)).foregroundStyle(Palette.muted) } }
            .frame(height: 96)
            .reveal()
            .accessibilityHidden(true)
            HStack(spacing: DS.s16) {
                Label(String(localized: "Оплачено"), systemImage: "square.fill").foregroundStyle(Palette.amber)
                Label(String(localized: "Ждёт оплаты"), systemImage: "square.fill").foregroundStyle(Palette.amber.opacity(0.45))
            }
            .font(.caption2.weight(.semibold))
        }
        .card(tint: Palette.amber)
    }
}

// MARK: - Бизнес: прибыль месяца

struct BusinessHero: View {
    var income: Double
    var expense: Double
    var tax: Double
    var base: String
    @Environment(SpendStore.self) private var store

    var body: some View {
        let profit = income - expense - tax
        let sum = max(0.01, income + expense + tax)
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Чистыми за месяц")).font(.subheadline).foregroundStyle(Palette.muted)
            BigAmount(value: abs(profit), currency: base, size: 44, color: profit >= 0 ? Palette.ink : Palette.coral)
                .moneyPrivacy(store.hide)
            GeometryReader { g in
                HStack(spacing: DS.s2) {
                    Capsule().fill(Palette.income).frame(width: max(DS.s4, g.size.width * income / sum))
                    Capsule().fill(Palette.coral).frame(width: max(DS.s4, g.size.width * expense / sum))
                    if tax > 0 { Capsule().fill(Palette.amber) }
                }
            }
            .frame(height: DS.s8)
            .growIn()
            .accessibilityHidden(true)
            HStack {
                legend(String(localized: "Доход"), income, Palette.income)
                Spacer()
                legend(String(localized: "Расходы"), expense, Palette.coral)
                Spacer()
                legend(String(localized: "Налог"), tax, Palette.amber)
            }
        }
        .card(padding: DS.s20, radius: DS.rCard, tint: profit >= 0 ? Palette.income : Palette.coral)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
    }

    private func legend(_ title: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.s2) {
            HStack(spacing: DS.s4) { Circle().fill(c).frame(width: DS.s6, height: DS.s6); Text(title) }
                .font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
            Text(Money.short(v, store.data.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                .moneyPrivacy(store.hide)
        }
    }
}

// MARK: - Активы: из чего состоит портфель

struct AssetMix: View {
    var parts: [(AssetKind, Double)]

    private func color(_ k: AssetKind) -> Color {
        switch k {
        case .deposit: return Palette.sky
        case .stocks: return Palette.violet
        case .crypto: return Palette.amber
        case .property: return Palette.income
        case .vehicle: return Palette.orange
        case .pension: return Palette.magenta
        case .other: return Palette.slate
        }
    }

    var body: some View {
        let total = max(0.01, parts.reduce(0) { $0 + $1.1 })
        if parts.count > 1 {
            VStack(alignment: .leading, spacing: DS.s10) {
                GeometryReader { g in
                    HStack(spacing: DS.s2) {
                        ForEach(parts, id: \.0) { p in
                            Capsule().fill(color(p.0)).frame(width: max(DS.s4, (g.size.width - DS.s2 * CGFloat(parts.count - 1)) * p.1 / total))
                        }
                    }
                }
                .frame(height: DS.s10)
                .growIn()
                FlowLayout(spacing: DS.s10) {
                    ForEach(parts, id: \.0) { p in
                        HStack(spacing: DS.s4) {
                            Image(systemName: p.0.symbol).foregroundStyle(color(p.0))
                            Text("\(p.0.title) \(Int((p.1 / total * 100).rounded()))%")
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
            }
            .padding(.top, DS.s6)
            .accessibilityElement(children: .combine)
        }
    }
}

// MARK: - Онбординг: первая трата

struct FirstExpenseStep: View {
    @Environment(SpendStore.self) private var store
    var currency: String
    @Binding var amount: Double?
    @Binding var categoryID: String?
    /// Страница сейчас на экране: поле суммы сразу готово к вводу.
    var active: Bool = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s20) {
                Text(String(localized: "Первая трата"))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .padding(.top, DS.s40)
                Text(String(localized: "Запишите то, что купили сегодня, — так вы сразу увидите, как всё работает. Можно пропустить."))
                    .foregroundStyle(Palette.muted)
                AmountField(placeholder: "0", value: $amount, currency: currency, focus: active)
                    .font(.system(size: DS.fixed(48), weight: .bold, design: .rounded))
                    .card(padding: DS.s20, radius: DS.rCard)
                CategoryPlates(categories: store.data.recentCategories(.expense, limit: 12), selection: $categoryID) {}
            }
            .padding(.horizontal, DS.s24)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}

/// Строки с переносом: элементы идут слева направо и переходят на новую строку, когда не помещаются.
struct FlowLayout: Layout {
    var spacing: CGFloat = DS.s8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, maxX: CGFloat = 0
        for s in subviews {
            let size = fit(s, width)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            x += size.width + spacing
            row = max(row, size.height)
            maxX = max(maxX, x - spacing)
        }
        return CGSize(width: min(maxX, width), height: y + row)
    }

    /// Элемент шире строки (длинная подсказка на французском) переносится внутри себя, а не вылезает за край.
    private func fit(_ s: LayoutSubview, _ width: CGFloat) -> CGSize {
        let ideal = s.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : s.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for s in subviews {
            let size = fit(s, bounds.width)
            if x > bounds.minX, x + size.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            row = max(row, size.height)
        }
    }
}


// MARK: - Перелёт новой траты

/// Новая строка влетает снизу (оттуда, где была кнопка «+»), уменьшенной и размытой, и встаёт на место.
private struct FlyInModifier: ViewModifier {
    var active: Bool
    func body(content: Content) -> some View {
        content
            .scaleEffect(active ? 0.7 : 1, anchor: .bottom)
            .offset(y: active ? 160 : 0)
            .blur(radius: active ? 8 : 0)
            .opacity(active ? 0 : 1)
    }
}

extension AnyTransition {
    static var flyIn: AnyTransition {
        .modifier(active: FlyInModifier(active: true), identity: FlyInModifier(active: false))
    }
}

// MARK: - Загрузка и ошибка

/// Скелет вместо пустоты, пока данные грузятся: контур строк с мягким бликом.
struct SkeletonRows: View {
    var count = 4
    @State private var phase: CGFloat = -1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: DS.s14) {
            ForEach(0..<count, id: \.self) { i in
                HStack(spacing: DS.s12) {
                    Squircle().fill(Palette.ink.opacity(0.08)).frame(width: 36, height: 36)
                    VStack(alignment: .leading, spacing: DS.s6) {
                        Capsule().fill(Palette.ink.opacity(0.1)).frame(width: CGFloat(120 - i * 12), height: DS.s10)
                        Capsule().fill(Palette.ink.opacity(0.06)).frame(width: 70, height: DS.s8)
                    }
                    Spacer()
                    Capsule().fill(Palette.ink.opacity(0.08)).frame(width: 54, height: DS.s10)
                }
            }
        }
        .overlay {
            GeometryReader { g in
                LinearGradient(colors: [.clear, Palette.ink.opacity(0.08), .clear], startPoint: .leading, endPoint: .trailing)
                    .frame(width: g.size.width * 0.5)
                    .offset(x: phase * g.size.width)
            }
            .mask(VStack(spacing: DS.s14) { ForEach(0..<count, id: \.self) { _ in Rectangle().frame(height: 36) } })
            .allowsHitTesting(false)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1.5 }
        }
        .accessibilityLabel(String(localized: "Загрузка"))
    }
}

/// Ошибка по-человечески: что случилось и одна кнопка, чтобы попробовать снова.
struct ErrorNote: View {
    var title: String
    var text: String
    var retry: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: DS.s12) {
            Image(systemName: "wifi.exclamationmark").font(.title3.weight(.semibold)).foregroundStyle(Palette.coral)
                .symbolEffect(.pulse, options: .repeat(2))
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(text).font(.footnote).foregroundStyle(Palette.muted)
                if let retry {
                    Button(String(localized: "Попробовать снова"), action: retry)
                        .font(.footnote.weight(.semibold)).foregroundStyle(Palette.control)
                        .padding(.top, DS.s2)
                }
            }
            Spacer(minLength: 0)
        }
        .card(padding: DS.s16)
    }
}

// MARK: - Сквозной перелёт траты

/// Записанная трата летит «чипом» (значок и сумма) от места ввода к блоку «Недавние» на главной.
@MainActor @Observable
final class Flight {
    static let shared = Flight()

    struct Item: Equatable {
        var id = UUID()
        var symbol: String
        var color: UInt32
        var amount: String
    }

    /// Где на экране список «Недавние» (в глобальных координатах); nil, если главная не на экране.
    var target: CGRect?
    var item: Item?

    func launch(symbol: String, color: UInt32, amount: String) {
        guard target != nil else { return }
        item = Item(symbol: symbol, color: color, amount: amount)
    }
}

struct FlightLayer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var flight = Flight.shared
    @State private var phase = 0

    var body: some View {
        GeometryReader { g in
            if let item = flight.item, let target = flight.target, !reduceMotion {
                let origin = g.frame(in: .global).origin
                // Если «Недавние» вне экрана, чип улетает к вкладке «Операции», а не за таб-бар.
                let rawY = target.minY - origin.y + 70
                let hidden = rawY > g.size.height - 150 || rawY < 60
                // Старт там, где была кнопка «Сдвиньте, чтобы записать»; для вкладки — выше, чтобы дуга была видна.
                let start = CGPoint(x: g.size.width / 2, y: hidden ? g.size.height * 0.55 : g.size.height - 200)
                let end = hidden ? CGPoint(x: g.size.width * 0.3, y: g.size.height - 70)
                                 : CGPoint(x: target.midX - origin.x, y: rawY)
                chip(item)
                    .scaleEffect(phase == 0 ? 1.15 : phase == 1 ? 0.9 : 0.6)
                    .opacity(phase == 2 ? 0 : 1)
                    .position(phase == 0 ? start : end)
                    .id(item.id)
                    .task(id: item.id) {
                        phase = 0
                        // Ждём, пока лист ввода уедет вниз, потом летим к списку.
                        try? await Task.sleep(for: .milliseconds(120))
                        withAnimation(.spring(duration: 0.6, bounce: 0.18)) { phase = 1 }
                        try? await Task.sleep(for: .milliseconds(560))
                        withAnimation(.easeOut(duration: 0.25)) { phase = 2 }
                        try? await Task.sleep(for: .milliseconds(260))
                        if flight.item?.id == item.id { flight.item = nil }
                    }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func chip(_ item: Flight.Item) -> some View {
        HStack(spacing: DS.s8) {
            CategoryIcon(symbol: item.symbol, color: Color(hex: item.color), size: DS.iconS)
            Text(item.amount).font(.system(.headline, design: .rounded)).monospacedDigit()
        }
        .padding(.leading, DS.s6).padding(.trailing, DS.s14).padding(.vertical, DS.s6)
        .background(Capsule().fill(.surface).shadow(color: .black.opacity(0.35), radius: DS.s12, y: DS.s6))
        .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.1)))
    }
}
