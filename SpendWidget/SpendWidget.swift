import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

#if WIDGET_EXT || DEBUG
#if WIDGET_EXT
@main
struct SpendWidgetBundle: WidgetBundle {
    var body: some Widget {
        SummaryWidget()
        QuickAddWidget()
        WaysWidget()
        LockScreenWidget()
        WeekendLockWidget()
        PaymentsWidget()
        LoyaltyWidget()
        MonthWidget()
        GoalWidget()
        MoneyLiveActivity()
        TripLiveActivity()
        AddControl()
        VoiceControl()
        ScanControl()
        ShoppingLiveActivity()
        TrialLiveActivity()
    }
}
#endif

// MARK: - Данные для виджетов

struct QuickCategory: Hashable {
    var id: String
    var name: String
    var symbol: String
    var color: UInt32
}

struct QuickTemplate: Hashable {
    var id: String
    var name: String
    var amount: String
    var symbol: String
    var color: UInt32
}

struct SpendEntry: TimelineEntry {
    let date: Date
    let currency: String
    let today: Double
    let month: Double
    let budget: Double?
    let perDay: Double?
    let week: [Double]
    let quick: [QuickCategory]
    let hidden: Bool
    var templates: [QuickTemplate] = []
    var weekendBudget: Double? = nil
    var weekendSpent: Double = 0
    var weekendStart: Date = .distantFuture
    var weekendEnd: Date = .distantFuture

    var left: Double? { budget.map { $0 - month } }
    var progress: Double { budget.map { $0 > 0 ? min(month / $0, 1) : 0 } ?? 0 }

    static func current() -> SpendEntry {
        let d = SharedStore.load()
        // Частые категории за 60 дней — для быстрых кнопок.
        let since = Cal.current.date(byAdding: .day, value: -60, to: Date()) ?? Date()
        var counts: [String: Int] = [:]
        for t in d.txns where t.kind == .expense && t.date >= since {
            if let c = d.topCategory(t.categoryID) { counts[c.id, default: 0] += 1 }
        }
        var ids = counts.sorted { $0.value > $1.value }.map { $0.key }
        for fallback in ["food", "cafe", "transport", "shopping", "home", "fun"] where !ids.contains(fallback) { ids.append(fallback) }
        let quick = ids.compactMap { d.category($0) }.prefix(4).map { QuickCategory(id: $0.id, name: $0.name, symbol: $0.symbol, color: $0.colorHex) }
        let templates = d.templates.prefix(4).map { t in
            QuickTemplate(id: t.id.uuidString, name: t.name, amount: Money.short(t.amount, t.currency),
                          symbol: d.category(t.categoryID)?.symbol ?? "bookmark.fill", color: d.category(t.categoryID)?.colorHex ?? 0x8B5CF6)
        }
        let wk = d.weekendInterval
        return SpendEntry(date: Date(), currency: d.base, today: d.spentToday, month: d.spentThisMonth, budget: d.budget,
                          perDay: d.perDayAllowance, week: d.lastWeek.map(\.sum), quick: Array(quick), hidden: d.settings.hideAmounts,
                          templates: Array(templates), weekendBudget: d.settings.weekendBudget,
                          weekendSpent: d.spent(in: DateInterval(start: wk.start, end: max(wk.start, min(Date(), wk.end)))),
                          weekendStart: wk.start, weekendEnd: wk.end)
    }

    static let sample = SpendEntry(date: Date(), currency: "EUR", today: 23.4, month: 812, budget: 1500, perDay: 41,
                                   week: [32, 18, 54, 12, 40, 66, 23],
                                   quick: [QuickCategory(id: "food", name: String(localized: "Продукты"), symbol: "cart.fill", color: 0x34D399),
                                           QuickCategory(id: "cafe", name: String(localized: "Кафе"), symbol: "fork.knife", color: 0xFB923C),
                                           QuickCategory(id: "transport", name: String(localized: "Транспорт"), symbol: "car.fill", color: 0x60A5FA),
                                           QuickCategory(id: "shopping", name: String(localized: "Покупки"), symbol: "bag.fill", color: 0xA78BFA)],
                                   hidden: false)

    func money(_ v: Double) -> String { hidden ? "•••" : Money.format(v, currency) }
    func short(_ v: Double) -> String { hidden ? "•••" : Money.short(v, currency) }
}

/// Копейки приглушены — та же подача суммы, что в приложении.
func dimmedMoney(_ s: String) -> Text {
    guard let r = s.range(of: AppLocale.decimalSeparator), s[r.upperBound...].first?.isNumber == true else { return Text(s) }
    let tail = s[r.lowerBound...]
    let cents = tail.prefix { $0.isNumber || String($0) == AppLocale.decimalSeparator }
    return Text(s[..<r.lowerBound]) + Text(cents).foregroundStyle(.secondary) + Text(tail.dropFirst(cents.count))
}

/// Фон виджета: бумага или чёрный — по теме системы — со свечением цвета раздела снизу — тот же приём, что у карточек приложения.
struct WidgetBackdrop: View {
    var tint: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        // Как свет разделов в приложении: цвет сверху тает к середине, лёгкий отсвет снизу.
        ZStack {
            Palette.bg
            LinearGradient(stops: [.init(color: tint.opacity(scheme == .dark ? 0.30 : 0.20), location: 0),
                                   .init(color: tint.opacity(scheme == .dark ? 0.08 : 0.05), location: 0.5),
                                   .init(color: .clear, location: 0.75),
                                   .init(color: tint.opacity(scheme == .dark ? 0.12 : 0.08), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            EllipticalGradient(colors: [tint.opacity(scheme == .dark ? 0.28 : 0.16), .clear], center: .init(x: 0.8, y: -0.05),
                               startRadiusFraction: 0, endRadiusFraction: 0.7)
        }
    }
}

/// Линейка из штрихов: сколько бюджета уже ушло.
struct WidgetTicks: View {
    var progress: Double
    var tint: Color
    var count = 22
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(Double(i) < progress * Double(count) ? tint : Palette.ink.opacity(0.14))
                    .frame(maxWidth: .infinity)
            }
        }
        .frame(height: 9)
        .widgetAccentable()
        .accessibilityHidden(true)
    }
}

/// Линейка для экрана блокировки: одноцветная, пройденная часть плотнее.
struct LockTicks: View {
    var progress: Double
    var count = 26
    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<count, id: \.self) { i in
                Capsule().fill(.primary.opacity(Double(i) < progress * Double(count) ? 1 : 0.28)).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

struct SpendProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpendEntry { .sample }

    func getSnapshot(in context: Context, completion: @escaping (SpendEntry) -> Void) {
        completion(context.isPreview ? .sample : .current())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpendEntry>) -> Void) {
        // Обновляем в полночь, чтобы «сегодня» обнулилось, и в начале/конце выходных; приложение и Siri обновляют виджет сразу после записи.
        let e = SpendEntry.current()
        let midnight = Cal.current.startOfDay(for: Date().addingTimeInterval(86_400))
        let next = [midnight, e.weekendStart, e.weekendEnd].filter { $0 > Date() }.min() ?? midnight
        completion(Timeline(entries: [e], policy: .after(next)))
    }
}

private func addURL(_ category: String? = nil) -> URL {
    var s = "spend://add?source=widget"
    if let category { s += "&category=\(category)" }
    return URL(string: s) ?? URL(string: "spend://add")!
}

// MARK: - Кольцо

struct WidgetRing: View {
    var progress: Double
    var tint: Color
    var width: CGFloat = 10
    var body: some View {
        ZStack {
            Circle().stroke(Palette.ink.opacity(0.1), lineWidth: width)
            Circle().trim(from: 0, to: max(0.001, progress))
                .stroke(tint, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        // В режимах tinted и clear кольцо красится системным акцентом, дорожка остаётся полупрозрачной.
        .widgetAccentable()
    }
}

private func ringTint(_ e: SpendEntry) -> Color {
    e.progress > 0.999 ? Palette.coral : e.progress > 0.85 ? Palette.amber : Palette.accent
}

// MARK: - Сводка (Домой)

struct SummaryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendSummary", provider: SpendProvider()) { e in
            SummaryView(entry: e)
                .containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.accent) }
        }
        .configurationDisplayName("Сводка")
        .description("Остаток бюджета, траты за сегодня и неделю.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct SummaryView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: SpendEntry

    var body: some View {
        switch family {
        case .systemMedium: medium
        default: small
        }
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: DS.s6) {
            HStack {
                ZStack {
                    WidgetRing(progress: entry.budget == nil ? 0 : entry.progress, tint: ringTint(entry), width: 7)
                    Image(systemName: "plus").font(.system(size: DS.fixed(13), weight: .bold)).foregroundStyle(Palette.accent)
                }
                .frame(width: DS.iconM, height: DS.iconM)
                Spacer()
                Text("Embera").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 0)
            if let left = entry.left {
                Text(left >= 0 ? String(localized: "Осталось") : String(localized: "Перерасход")).font(.caption).foregroundStyle(Palette.muted)
                dimmedMoney(entry.money(abs(left)))
                    .font(.system(size: DS.fixed(24), weight: .bold, design: .rounded))
                    .foregroundStyle(left >= 0 ? Palette.ink : Palette.coral)
                    .minimumScaleFactor(0.5).lineLimit(1)
                    .contentTransition(.numericText())
                Text(entry.perDay.map { String(localized: "\(entry.short($0)) в день") } ?? "").font(.caption2.weight(.semibold)).foregroundStyle(Palette.accent)
            } else {
                Text(String(localized: "Сегодня")).font(.caption).foregroundStyle(Palette.muted)
                Text(entry.money(entry.today)).font(.system(size: DS.fixed(24), weight: .bold, design: .rounded)).minimumScaleFactor(0.5).lineLimit(1).contentTransition(.numericText())
                Text(String(localized: "месяц: \(entry.short(entry.month))")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
            }
        }
        .widgetURL(addURL())
    }

    private var medium: some View {
        HStack(spacing: DS.s14) {
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(entry.budget == nil ? String(localized: "За месяц") : String(localized: "Осталось")).font(.caption).foregroundStyle(Palette.muted)
                dimmedMoney(entry.money(entry.left.map(abs) ?? entry.month))
                    .contentTransition(.numericText())
                    .font(.system(size: DS.fixed(26), weight: .bold, design: .rounded))
                    .foregroundStyle((entry.left ?? 0) < 0 ? Palette.coral : Palette.ink)
                    .minimumScaleFactor(0.5).lineLimit(1)
                HStack(spacing: DS.s4) {
                    Text(String(localized: "Сегодня")).foregroundStyle(Palette.muted)
                    Text(entry.short(entry.today)).foregroundStyle(Palette.ink)
                }
                .font(.caption2.weight(.semibold))
                if entry.budget != nil { WidgetTicks(progress: entry.progress, tint: ringTint(entry)).padding(.top, DS.s2) }
                Spacer(minLength: 4)
                WeekBars(values: entry.week)
                    .frame(height: entry.budget == nil ? 34 : 26)
            }
            VStack(spacing: DS.s8) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: DS.s8) {
                        ForEach(0..<2, id: \.self) { col in
                            let i = row * 2 + col
                            if i < entry.quick.count { QuickButton(category: entry.quick[i]) }
                        }
                    }
                }
            }
            .frame(width: 132)
        }
    }
}

struct WeekBars: View {
    var values: [Double]
    var body: some View {
        let m = max(values.max() ?? 1, 1)
        HStack(alignment: .bottom, spacing: DS.s4) {
            ForEach(values.indices, id: \.self) { i in
                RoundedRectangle(cornerRadius: DS.rXS)
                    .fill(i == values.count - 1 ? Palette.accent : Palette.ink.opacity(0.25))
                    .frame(height: max(3, CGFloat(values[i] / m) * 34))
            }
        }
    }
}

struct QuickButton: View {
    var category: QuickCategory
    var body: some View {
        Link(destination: addURL(category.id)) {
            VStack(spacing: DS.s4) {
                SymbolView(category.symbol).font(.system(size: DS.fixed(17), weight: .semibold)).foregroundStyle(Color(hex: category.color))
                Text(category.name).font(.system(size: DS.fixed(9), weight: .semibold)).foregroundStyle(Palette.ink.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Color(hex: category.color).opacity(0.16)))
        }
    }
}

// MARK: - Быстрое добавление

struct QuickAddWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendQuickAdd", provider: SpendProvider()) { e in
            QuickAddView(entry: e)
                .containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.sky) }
        }
        .configurationDisplayName("Быстрая запись")
        .description("Шаблоны записываются одним касанием, без открытия Embera. Без шаблонов — частые категории.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct QuickAddView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    @Environment(\.widgetRenderingMode) private var mode
    let entry: SpendEntry

    /// Кнопка «+» нейтральная, как в приложении; в тонированном и прозрачном режимах — полупрозрачная, значок красится системой.
    private var plusFill: Color { mode == .fullColor ? Palette.ink : Palette.ink.opacity(0.22) }
    private var plusInk: Color { mode == .fullColor ? Palette.onInk : Palette.ink }

    var body: some View {
        if family == .systemMedium {
            HStack(spacing: DS.s8) {
                Link(destination: addURL()) {
                    VStack(spacing: DS.s6) {
                        Image(systemName: "plus").font(.system(size: DS.fixed(26), weight: .bold)).foregroundStyle(plusInk)
                            .widgetAccentable()
                            .frame(width: 54, height: 54).background(Circle().fill(plusFill))
                        Text(String(localized: "Трата")).font(.caption.weight(.semibold))
                        Text(String(localized: "сегодня \(entry.short(entry.today))")).font(.system(size: DS.fixed(9))).foregroundStyle(Palette.muted)
                    }
                    .frame(width: 84)
                }
                if !entry.templates.isEmpty {
                    templateGrid
                } else {
                VStack(spacing: DS.s8) {
                    HStack(spacing: DS.s8) {
                        ForEach(entry.quick.prefix(2), id: \.self) { QuickButton(category: $0) }
                    }
                    HStack(spacing: DS.s8) {
                        ForEach(entry.quick.dropFirst(2).prefix(2), id: \.self) { QuickButton(category: $0) }
                        Link(destination: URL(string: "spend://scan")!) {
                            Image(systemName: "doc.viewfinder").font(.system(size: DS.fixed(17), weight: .semibold)).foregroundStyle(Palette.ink)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.1)))
                        }
                    }
                }
                }
            }
        } else {
            VStack(spacing: DS.s8) {
                HStack(spacing: DS.s8) {
                    ForEach(entry.quick.prefix(2), id: \.self) { QuickButton(category: $0) }
                }
                HStack(spacing: DS.s8) {
                    if entry.quick.count > 2 { QuickButton(category: entry.quick[2]) }
                    Link(destination: addURL()) {
                        Image(systemName: "plus").font(.system(size: DS.fixed(22), weight: .bold)).foregroundStyle(plusInk)
                            .widgetAccentable()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(plusFill))
                    }
                }
            }
        }
    }
}

extension QuickAddView {
    /// Шаблоны записываются сразу, без открытия приложения.
    var templateGrid: some View {
        let cols = [GridItem(.flexible(), spacing: DS.s8), GridItem(.flexible(), spacing: DS.s8)]
        return LazyVGrid(columns: cols, spacing: DS.s8) {
            ForEach(entry.templates, id: \.self) { t in
                Button(intent: LogTemplateIntent(templateID: t.id)) {
                    HStack(spacing: DS.s6) {
                        Image(systemName: t.symbol).font(.system(size: DS.fixed(14), weight: .semibold)).foregroundStyle(Color(hex: t.color))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(t.name).font(.system(size: DS.fixed(11), weight: .semibold)).lineLimit(1)
                            Text(t.amount).font(.system(size: DS.fixed(10))).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, DS.s8)
                    .frame(maxWidth: .infinity, minHeight: 50, maxHeight: .infinity)
                    .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Color(hex: t.color).opacity(0.16)))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Три способа записи: скан, голос, клавиатура

struct WaysWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendWays", provider: SpendProvider()) { e in
            WaysView(entry: e)
                .containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.violet) }
        }
        .configurationDisplayName("Записать")
        .description("Скан чека, голос или клавиатура — в одно касание.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct WaysView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: SpendEntry

    var body: some View {
        let ways: [(String, String, String, Color)] = [
            ("doc.viewfinder", String(localized: "Скан"), "spend://scan", Color(hex: 0x22D3EE)),
            ("mic.fill", String(localized: "Голос"), "spend://voice", Palette.violet),
            ("plus", String(localized: "Сумма"), "spend://add?source=widget", Palette.ink),
        ]
        VStack(alignment: .leading, spacing: DS.s8) {
            if family == .systemMedium {
                HStack {
                    Text(String(localized: "Сегодня")).font(.caption).foregroundStyle(Palette.muted)
                    dimmedMoney(entry.money(entry.today)).font(.system(.subheadline, design: .rounded).weight(.bold)).contentTransition(.numericText())
                    Spacer()
                    if let p = entry.perDay { Text(String(localized: "можно \(entry.short(p)) / день")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.accent) }
                }
            }
            HStack(spacing: DS.s8) {
                ForEach(ways.indices, id: \.self) { i in
                    Link(destination: URL(string: ways[i].2)!) {
                        VStack(spacing: DS.s6) {
                            Image(systemName: ways[i].0)
                                .font(.system(size: family == .systemSmall ? 17 : 22, weight: .bold))
                                .foregroundStyle(i == 2 ? Palette.onInk : ways[i].3)
                                .frame(width: family == .systemSmall ? 38 : 50, height: family == .systemSmall ? 38 : 50)
                                .background(Circle().fill(i == 2 ? ways[i].3 : ways[i].3.opacity(0.18)))
                            Text(ways[i].1).font(.system(size: DS.fixed(10), weight: .semibold)).foregroundStyle(Palette.ink.opacity(0.85))
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
    }
}

// MARK: - Экран блокировки

struct LockScreenWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendLock", provider: SpendProvider()) { e in
            LockScreenView(entry: e)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Embera")
        .description("Остаток бюджета на экране блокировки.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct LockScreenView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: SpendEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            if entry.budget != nil {
                Gauge(value: entry.progress) {
                    Image(systemName: "plus")
                } currentValueLabel: {
                    Text(entry.hidden ? "•" : Money.compact(max(0, entry.left ?? 0), entry.currency)).minimumScaleFactor(0.5)
                }
                .gaugeStyle(.accessoryCircular)
                .widgetURL(addURL())
            } else {
                ZStack {
                    AccessoryWidgetBackground()
                    Image(systemName: "plus").font(.title2.weight(.bold))
                }
                .widgetURL(addURL())
            }
        case .accessoryInline:
            if let left = entry.left {
                Text(String(localized: "\(entry.short(max(0, left))) осталось"))
            } else {
                Text(String(localized: "Сегодня \(entry.short(entry.today))"))
            }
        default:
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(entry.budget == nil ? String(localized: "Embera · месяц") : String(localized: "Embera · осталось")).font(.caption2.weight(.semibold)).widgetAccentable()
                dimmedMoney(entry.money(entry.left ?? entry.month)).font(.system(.headline, design: .rounded)).minimumScaleFactor(0.6).contentTransition(.numericText())
                if entry.budget != nil { LockTicks(progress: entry.progress).padding(.vertical, 1) }
                if let p = entry.perDay {
                    Text(String(localized: "\(entry.short(p)) в день · сегодня \(entry.short(entry.today))")).font(.caption2).minimumScaleFactor(0.7)
                } else {
                    Text(String(localized: "сегодня \(entry.short(entry.today))")).font(.caption2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(addURL())
        }
    }
}

// MARK: - Бюджет на выходные (экран блокировки)

struct WeekendLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendWeekend", provider: SpendProvider()) { e in
            WeekendLockView(entry: e)
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName(String(localized: "Выходные"))
        .description(String(localized: "Сколько осталось на выходные."))
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

struct WeekendLockView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: SpendEntry

    private var isWeekend: Bool { (entry.weekendStart...entry.weekendEnd).contains(entry.date) }
    private var left: Double? { entry.weekendBudget.map { $0 - (isWeekend ? entry.weekendSpent : 0) } }
    private var progress: Double {
        guard let b = entry.weekendBudget, b > 0 else { return 0 }
        return min(1, (isWeekend ? entry.weekendSpent : 0) / b)
    }
    private var daysTo: Int { max(0, Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: entry.date), to: Cal.current.startOfDay(for: entry.weekendStart)).day ?? 0) }

    var body: some View {
        Group {
            if entry.weekendBudget == nil {
                switch family {
                case .accessoryInline: Text(String(localized: "Задайте бюджет на выходные"))
                case .accessoryCircular: ZStack { AccessoryWidgetBackground(); Image(systemName: "sun.max.fill").font(.title3) }
                default:
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Label(String(localized: "Выходные"), systemImage: "sun.max.fill").font(.caption2).widgetAccentable()
                        Text(String(localized: "Задайте бюджет в Embera")).font(.caption)
                    }
                }
            } else {
                switch family {
                case .accessoryCircular:
                    Gauge(value: 1 - progress) {
                        Image(systemName: "sun.max.fill")
                    } currentValueLabel: {
                        Text(entry.hidden ? "•" : Money.compact(max(0, left ?? 0), entry.currency)).minimumScaleFactor(0.5)
                    }
                    .gaugeStyle(.accessoryCircular)
                case .accessoryInline:
                    Text(isWeekend ? String(localized: "Выходные: \(entry.short(max(0, left ?? 0))) осталось") : String(localized: "До выходных \(daysTo) дн. · \(entry.short(entry.weekendBudget ?? 0))"))
                default:
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Label(isWeekend ? String(localized: "Выходные · осталось") : String(localized: "Бюджет на выходные"), systemImage: "sun.max.fill")
                            .font(.caption2.weight(.semibold)).widgetAccentable()
                        dimmedMoney(entry.money(isWeekend ? max(0, left ?? 0) : (entry.weekendBudget ?? 0)))
                            .font(.system(.headline, design: .rounded)).minimumScaleFactor(0.6)
                        if isWeekend { LockTicks(progress: progress).padding(.vertical, 1) }
                        Text(isWeekend ? String(localized: "потрачено \(entry.short(entry.weekendSpent))") : String(localized: "начнутся через \(daysTo) дн."))
                            .font(.caption2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .widgetURL(URL(string: "spend://add?source=widget"))
    }
}

// MARK: - Пункт управления (iOS 18)

struct AddControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.gluckcheeest.spend.control.add") {
            ControlWidgetButton(action: OpenAddIntent()) {
                Label(String(localized: "Новая трата"), systemImage: "plus.circle.fill")
            }
        }
        .displayName("Новая трата")
        .description("Открывает Embera сразу на вводе суммы.")
    }
}

struct VoiceControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.gluckcheeest.spend.control.voice") {
            ControlWidgetButton(action: OpenVoiceIntent()) {
                Label(String(localized: "Трата голосом"), systemImage: "mic.fill")
            }
        }
        .displayName("Трата голосом")
        .description("Скажите «кофе 4,50» — Embera запишет.")
    }
}

struct ScanControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.gluckcheeest.spend.control.scan") {
            ControlWidgetButton(action: OpenScanIntent()) {
                Label(String(localized: "Скан чека"), systemImage: "doc.viewfinder")
            }
        }
        .displayName("Скан чека")
        .description("Открывает камеру для чека.")
    }
}

// MARK: - Живая активность «Поход в магазин»

struct ShoppingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ShoppingActivityAttributes.self) { ctx in
            ShoppingActivityCard(state: ctx.state, attributes: ctx.attributes)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("\(ctx.state.count)", systemImage: "cart.fill").foregroundStyle(Palette.accent)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(Money.format(ctx.state.total, ctx.attributes.currency)).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if let l = ctx.state.limit, l > 0 {
                        ProgressView(value: min(ctx.state.total, l), total: l).tint(ctx.state.total > l ? Palette.coral : Palette.accent)
                    }
                }
            } compactLeading: {
                Image(systemName: "cart.fill").foregroundStyle(Palette.accent)
            } compactTrailing: {
                Text(Money.short(ctx.state.total, ctx.attributes.currency)).font(.caption.weight(.semibold))
            } minimal: {
                Image(systemName: "cart.fill").foregroundStyle(Palette.accent)
            }
        }
    }
}

// MARK: - Живая активность «Пробный период»

struct TrialLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TrialActivityAttributes.self) { ctx in
            TrialActivityCard(state: ctx.state, attributes: ctx.attributes)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(ctx.attributes.name, systemImage: "hourglass").foregroundStyle(Palette.amber).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(Money.format(ctx.attributes.amount, ctx.attributes.currency)).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(String(localized: "Пробный период закончится"))
                        Text(ctx.state.ends, style: .relative).foregroundStyle(Palette.amber)
                    }
                    .font(.caption)
                }
            } compactLeading: {
                Image(systemName: "hourglass").foregroundStyle(Palette.amber)
            } compactTrailing: {
                Text(ctx.state.ends, style: .timer).font(.caption.weight(.semibold)).frame(maxWidth: 56).monospacedDigit()
            } minimal: {
                Image(systemName: "hourglass").foregroundStyle(Palette.amber)
            }
        }
    }
}


// MARK: - Ближайшие платежи и текущее дело

struct PaymentsEntry: TimelineEntry {
    struct Item: Hashable {
        var name: String
        var amount: Double
        var currency: String
        var date: Date
    }
    let date: Date
    var items: [Item]
    var matter: String?
    var matterSymbol: String = "exclamationmark.circle.fill"
    var hidden: Bool

    static func current() -> PaymentsEntry {
        let d = SharedStore.load()
        let end = Cal.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()
        let items = d.upcomingPayments(until: end).prefix(3).map { Item(name: $0.name, amount: $0.amount, currency: $0.currency, date: $0.nextDate) }
        let m = d.currentMatter
        return PaymentsEntry(date: Date(), items: Array(items), matter: d.settings.hideAmounts ? nil : m?.text(base: d.base),
                             matterSymbol: m?.symbol ?? "exclamationmark.circle.fill", hidden: d.settings.hideAmounts)
    }

    static var sample: PaymentsEntry {
        PaymentsEntry(date: Date(), items: [Item(name: "Netflix", amount: 13.99, currency: "EUR", date: Date().addingTimeInterval(86_400)),
                                           Item(name: "Spotify", amount: 9.99, currency: "EUR", date: Date().addingTimeInterval(86_400 * 4))],
                      matter: nil, hidden: false)
    }
}

struct PaymentsProvider: TimelineProvider {
    func placeholder(in context: Context) -> PaymentsEntry { .sample }
    func getSnapshot(in context: Context, completion: @escaping (PaymentsEntry) -> Void) {
        completion(context.isPreview ? .sample : .current())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PaymentsEntry>) -> Void) {
        let midnight = Cal.current.startOfDay(for: Date().addingTimeInterval(86_400))
        completion(Timeline(entries: [.current()], policy: .after(midnight)))
    }
}

struct PaymentsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendPayments", provider: PaymentsProvider()) { e in
            PaymentsWidgetView(entry: e)
        }
        .configurationDisplayName(String(localized: "Платежи"))
        .description(String(localized: "Три ближайших платежа и то, что требует внимания сегодня."))
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

struct PaymentsWidgetView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: PaymentsEntry

    private func money(_ i: PaymentsEntry.Item) -> String { entry.hidden ? "•••" : Money.format(i.amount, i.currency) }
    private var line: String {
        if let m = entry.matter { return m }
        guard let f = entry.items.first else { return String(localized: "Платежей на месяц нет") }
        return "\(f.name) · \(AppData.countdown(f.date))"
    }

    var body: some View {
        switch family {
        case .accessoryInline:
            Label(line, systemImage: entry.matter == nil ? "arrow.triangle.2.circlepath" : entry.matterSymbol)
                .containerBackground(for: .widget) { Color.clear }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: DS.s2) {
                Label(String(localized: "Платежи"), systemImage: "arrow.triangle.2.circlepath").font(.caption2).widgetAccentable()
                Text(line).font(.caption.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.8)
                if entry.matter == nil, let f = entry.items.first { Text(money(f)).font(.caption2) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .containerBackground(for: .widget) { Color.clear }
        default:
            VStack(alignment: .leading, spacing: DS.s6) {
                Label(String(localized: "Платежи"), systemImage: "arrow.triangle.2.circlepath")
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.violet).widgetAccentable()
                if entry.items.isEmpty {
                    Text(String(localized: "Платежей на месяц нет")).font(.footnote).foregroundStyle(Palette.muted)
                }
                ForEach(entry.items, id: \.self) { i in
                    HStack(spacing: DS.s6) {
                        Text(i.name).font(.footnote.weight(.semibold)).lineLimit(1).foregroundStyle(Palette.ink)
                        Spacer(minLength: 2)
                        if family == .systemMedium {
                            dimmedMoney(money(i)).font(.footnote).monospacedDigit().foregroundStyle(Palette.ink.opacity(0.75))
                        }
                        Text(AppData.countdown(i.date)).font(.caption2.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.violet).lineLimit(1)
                            .padding(.horizontal, DS.s6).padding(.vertical, DS.s2)
                            .background(Capsule().fill(Palette.violet.opacity(0.18)))
                    }
                }
                Spacer(minLength: 0)
                if let m = entry.matter {
                    Label(m, systemImage: entry.matterSymbol).font(.caption2.weight(.semibold)).foregroundStyle(Palette.amber).lineLimit(2).minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            
            .containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.violet) }
        }
    }
}


// MARK: - Карта лояльности: последняя показанная, штрихкод сразу на экране

struct LoyaltyEntry: TimelineEntry {
    var date = Date()
    var card: LoyaltyCard?
    var barcode: UIImage?

    static func current() -> LoyaltyEntry {
        let d = SharedStore.load()
        let c = d.loyaltyCards.max { ($0.lastShown ?? .distantPast) < ($1.lastShown ?? .distantPast) }
        return LoyaltyEntry(card: c, barcode: c.flatMap { Barcode.uiImage($0.code, format: $0.format) })
    }

    static let sample = LoyaltyEntry(card: LoyaltyCard(name: "Lidl", code: "4056489123457", format: "ean13", colorHex: 0x2563EB),
                                     barcode: Barcode.uiImage("4056489123457", format: "ean13"))
}

struct LoyaltyProvider: TimelineProvider {
    func placeholder(in context: Context) -> LoyaltyEntry { .sample }
    func getSnapshot(in context: Context, completion: @escaping (LoyaltyEntry) -> Void) {
        completion(context.isPreview ? .sample : .current())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<LoyaltyEntry>) -> Void) {
        completion(Timeline(entries: [.current()], policy: .never))
    }
}

struct LoyaltyWidgetView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    var entry: LoyaltyEntry

    var body: some View {
        if let c = entry.card {
            let tint = Color(hex: c.colorHex)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(c.name).font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(.white).lineLimit(1)
                    Spacer(minLength: 0)
                    Image(systemName: "barcode.viewfinder").foregroundStyle(.white.opacity(0.8))
                }
                if let img = entry.barcode {
                    // Белая плашка — чтобы сканер на кассе считал код прямо с виджета.
                    Image(uiImage: img).interpolation(.none).resizable()
                        .aspectRatio(contentMode: .fit)
                        .padding(family == .systemSmall ? 6 : 10)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
                        .widgetAccentable(false)
                }
                if family != .systemSmall {
                    Text(c.code).font(.caption.monospaced()).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
                }
            }
            .widgetURL(URL(string: "spend://card/\(c.id.uuidString)"))
            .containerBackground(for: .widget) {
                LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        } else {
            VStack(spacing: 6) {
                Image(systemName: "creditcard.and.123").font(.title2)
                Text("Добавьте карту лояльности").font(.caption).multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
            .widgetURL(URL(string: "spend://hub/loyalty"))
            .containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.income) }
        }
    }
}

struct LoyaltyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendLoyalty", provider: LoyaltyProvider()) { e in LoyaltyWidgetView(entry: e) }
            .configurationDisplayName("Карта лояльности")
            .description("Последняя показанная карта — штрихкод сразу на экране.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}


// MARK: - Живая активность «Деньги на виду»

struct MoneyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MoneyActivityAttributes.self) { ctx in
            MoneyActivityCard(state: ctx.state, attributes: ctx.attributes)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(ctx.attributes.title, systemImage: ctx.attributes.symbol).foregroundStyle(Palette.accent).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(Money.format(ctx.state.value, ctx.attributes.currency)).font(.headline).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        if let p = ctx.state.progress { ProgressView(value: p).tint(Palette.accent) }
                        Text(ctx.state.caption).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } compactLeading: {
                Image(systemName: ctx.attributes.symbol).foregroundStyle(Palette.accent)
            } compactTrailing: {
                Text(Money.short(ctx.state.value, ctx.attributes.currency)).font(.caption.weight(.semibold)).monospacedDigit()
            } minimal: {
                Image(systemName: ctx.attributes.symbol).foregroundStyle(Palette.accent)
            }
        }
    }
}


// MARK: - Живая активность «Поездка»

struct TripLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TripActivityAttributes.self) { ctx in
            TripActivityCard(state: ctx.state, attributes: ctx.attributes)
        } dynamicIsland: { ctx in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label { Text(ctx.attributes.name).lineLimit(1) } icon: { Text(ctx.attributes.flag) }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(Money.format(ctx.state.spent, ctx.attributes.currency)).font(.headline).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(String(localized: "День \(ctx.state.day) из \(ctx.state.days)")).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Text(String(localized: "Сегодня: \(Money.format(ctx.state.today, ctx.attributes.currency))")).font(.caption)
                    }
                }
            } compactLeading: {
                Image(systemName: "airplane").foregroundStyle(Palette.sky)
            } compactTrailing: {
                Text(Money.short(ctx.state.spent, ctx.attributes.currency)).font(.caption.weight(.semibold)).monospacedDigit()
            } minimal: {
                Image(systemName: "airplane").foregroundStyle(Palette.sky)
            }
        }
    }
}

// MARK: - Экран блокировки живых активностей

struct ShoppingActivityCard: View {
    let state: ShoppingActivityAttributes.ContentState
    let attributes: ShoppingActivityAttributes
    var body: some View {
        let s = state
        HStack(spacing: DS.s14) {
            Image(systemName: "cart.fill").font(.title2).foregroundStyle(Palette.accent)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(attributes.merchant.isEmpty ? String(localized: "В корзине") : attributes.merchant).font(.caption).foregroundStyle(.secondary)
                Text(Money.format(s.total, attributes.currency)).font(.system(.title, design: .rounded).weight(.bold))
            }
            Spacer()
            if let l = s.limit, l > 0 {
                VStack(alignment: .trailing, spacing: DS.s2) {
                    Text(l - s.total >= 0 ? String(localized: "До лимита") : String(localized: "Сверх лимита")).font(.caption2).foregroundStyle(.secondary)
                    Text(Money.format(abs(l - s.total), attributes.currency)).font(.headline)
                        .foregroundStyle(l - s.total >= 0 ? Palette.accent : Palette.coral)
                }
            }
        }
        .padding(DS.s16)
        // Живая активность следует теме системы: бумага днём, тёмная карточка ночью.
        .activityBackgroundTint(Palette.card.opacity(0.94))
        .activitySystemActionForegroundColor(Palette.ink)
        .foregroundStyle(Palette.ink)
    }
}

struct TrialActivityCard: View {
    let state: TrialActivityAttributes.ContentState
    let attributes: TrialActivityAttributes
    var body: some View {
        HStack(spacing: DS.s14) {
            Image(systemName: "hourglass").font(.title2).foregroundStyle(Palette.amber)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(attributes.name).font(.headline).lineLimit(1)
                Text(String(localized: "Пробный период закончится")).font(.caption).foregroundStyle(.secondary)
                Text(state.ends, style: .relative).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.amber)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text(String(localized: "Спишут")).font(.caption2).foregroundStyle(.secondary)
                Text(Money.format(attributes.amount, attributes.currency)).font(.headline)
            }
        }
        .padding(DS.s16)
        // Живая активность следует теме системы: бумага днём, тёмная карточка ночью.
        .activityBackgroundTint(Palette.card.opacity(0.94))
        .activitySystemActionForegroundColor(Palette.ink)
        .foregroundStyle(Palette.ink)
    }
}

struct MoneyActivityCard: View {
    let state: MoneyActivityAttributes.ContentState
    let attributes: MoneyActivityAttributes
    var body: some View {
        let s = state
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: DS.s10) {
                Image(systemName: attributes.symbol).font(.headline).foregroundStyle(Palette.accent)
                Text(attributes.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(s.caption).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(Money.format(s.value, attributes.currency)).font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                if let sec = s.secondary {
                    Text(attributes.kind == "today" ? "+" + Money.format(sec, attributes.currency) : "/ " + Money.format(sec, attributes.currency))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(attributes.kind == "today" ? Palette.income : .secondary)
                }
            }
            if let p = s.progress {
                ProgressView(value: p).tint(p > 0.999 && attributes.kind != "goal" && attributes.kind != "split" ? Palette.coral : Palette.accent)
            }
        }
        .padding(DS.s16)
        // Живая активность следует теме системы: бумага днём, тёмная карточка ночью.
        .activityBackgroundTint(Palette.card.opacity(0.94))
        .activitySystemActionForegroundColor(Palette.ink)
        .foregroundStyle(Palette.ink)
    }
}

struct TripActivityCard: View {
    let state: TripActivityAttributes.ContentState
    let attributes: TripActivityAttributes
    var body: some View {
        let s = state, a = attributes
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: DS.s8) {
                Text(a.flag).font(.title3)
                Text(a.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                Spacer()
                Text(s.paused ? String(localized: "Пауза") : String(localized: "День \(s.day) из \(s.days)"))
                    .font(.caption.weight(.semibold)).foregroundStyle(s.paused ? Palette.amber : .secondary)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(Money.format(s.spent, a.currency)).font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                if let b = a.budget { Text("/ " + Money.format(b, a.currency)).font(.subheadline).foregroundStyle(.secondary) }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(String(localized: "Сегодня")).font(.caption2).foregroundStyle(.secondary)
                    Text(Money.format(s.today, a.currency)).font(.subheadline.weight(.semibold)).monospacedDigit()
                }
            }
            if let b = a.budget, b > 0 {
                ProgressView(value: min(s.spent, b), total: b).tint(s.spent > b ? Palette.coral : Palette.sky)
            }
        }
        .padding(DS.s16)
        // Живая активность следует теме системы: бумага днём, тёмная карточка ночью.
        .activityBackgroundTint(Palette.card.opacity(0.94))
        .activitySystemActionForegroundColor(Palette.ink)
        .foregroundStyle(Palette.ink)
    }
}

// MARK: - Месяц: на что уходят деньги

struct MonthEntry: TimelineEntry {
    struct Cat: Hashable { var name: String; var symbol: String; var color: UInt32; var amount: Double }
    struct Recent: Hashable { var title: String; var amount: Double; var symbol: String; var color: UInt32 }
    var date: Date
    var currency: String
    var month: Double
    var previous: Double
    var cats: [Cat]
    var recent: [Recent]
    var hidden: Bool

    static func current() -> MonthEntry {
        let d = SharedStore.load()
        let span = d.budgetSpan
        let prevStart = Cal.current.date(byAdding: .month, value: -1, to: span.start) ?? span.start
        // Прошлый месяц — до того же дня, чтобы сравнение было честным.
        let prev = DateInterval(start: prevStart, end: max(prevStart, prevStart.addingTimeInterval(Date().timeIntervalSince(span.start))))
        let cats = d.byCategory(.expense, in: span).filter { $0.category.id != "__none" }.prefix(4)
            .map { Cat(name: $0.category.name, symbol: $0.category.symbol, color: $0.category.colorHex, amount: $0.sum) }
        let recent = d.txns.filter { $0.kind == .expense && $0.excluded != true }.sorted { $0.date > $1.date }.prefix(4).map { t -> Recent in
            let c = d.category(t.categoryID)
            return Recent(title: t.merchant.isEmpty ? (t.note.isEmpty ? (c?.name ?? "") : t.note) : t.merchant, amount: d.baseAmount(t),
                          symbol: c?.symbol ?? "circle", color: c?.colorHex ?? 0x94A3B8)
        }
        return MonthEntry(date: Date(), currency: d.base, month: d.spentThisMonth, previous: d.spent(in: prev), cats: Array(cats),
                          recent: Array(recent), hidden: d.settings.hideAmounts)
    }

    static var sample: MonthEntry {
        MonthEntry(date: Date(), currency: "EUR", month: 1_332, previous: 1_510,
                   cats: [Cat(name: String(localized: "Дом"), symbol: "house.fill", color: 0xA78BFA, amount: 950),
                          Cat(name: String(localized: "Продукты"), symbol: "cart.fill", color: 0x4ADE80, amount: 412),
                          Cat(name: String(localized: "Кафе и рестораны"), symbol: "fork.knife", color: 0xFB923C, amount: 203),
                          Cat(name: String(localized: "Транспорт"), symbol: "car.fill", color: 0x60A5FA, amount: 102)],
                   recent: [Recent(title: "Lidl", amount: 38, symbol: "basket.fill", color: 0x4ADE80),
                            Recent(title: "Starbucks", amount: 4.5, symbol: "cup.and.saucer.fill", color: 0xFB923C),
                            Recent(title: "Bolt", amount: 12.9, symbol: "car.side.fill", color: 0x60A5FA)],
                   hidden: false)
    }
}

struct MonthProvider: TimelineProvider {
    func placeholder(in context: Context) -> MonthEntry { .sample }
    func getSnapshot(in context: Context, completion: @escaping (MonthEntry) -> Void) { completion(context.isPreview ? .sample : .current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MonthEntry>) -> Void) {
        completion(Timeline(entries: [.current()], policy: .after(Cal.current.startOfDay(for: Date().addingTimeInterval(86_400)))))
    }
}

struct MonthWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendMonth", provider: MonthProvider()) { e in
            MonthWidgetView(entry: e).containerBackground(for: .widget) { WidgetBackdrop(tint: Palette.violet) }
        }
        .configurationDisplayName(String(localized: "На что уходят деньги"))
        .description(String(localized: "Траты месяца по категориям и сравнение с прошлым месяцем."))
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct MonthWidgetView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: MonthEntry

    private func m(_ v: Double) -> String { entry.hidden ? "•••" : Money.format(v, entry.currency) }

    var body: some View {
        let total = max(entry.cats.reduce(0) { $0 + $1.amount }, 1)
        let change = entry.previous > 0 ? Int(((entry.month - entry.previous) / entry.previous * 100).rounded()) : nil
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(String(localized: "Этот месяц")).font(.caption.weight(.semibold)).foregroundStyle(Palette.violet)
                    dimmedMoney(m(entry.month)).font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                        .minimumScaleFactor(0.7).lineLimit(1)
                }
                Spacer()
                if let change, !entry.hidden {
                    Text((change > 0 ? "↑ " : "↓ ") + "\(abs(change))%")
                        .font(.caption.weight(.bold)).foregroundStyle(change > 0 ? Palette.coral : Palette.income)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background((change > 0 ? Palette.coral : Palette.income).opacity(0.15), in: Capsule())
                        .accessibilityLabel(String(localized: "К прошлому месяцу") + " \(change)%")
                }
            }
            if entry.cats.isEmpty {
                Text(String(localized: "Трат в этом месяце пока нет")).font(.footnote).foregroundStyle(Palette.muted)
            }
            ForEach(entry.cats, id: \.self) { c in
                HStack(spacing: 6) {
                    Image(systemName: c.symbol).font(.caption2.weight(.bold)).foregroundStyle(Color(hex: c.color)).frame(width: 16)
                    Text(c.name).font(.caption.weight(.semibold)).lineLimit(1)
                    GeometryReader { g in
                        Capsule().fill(Palette.ink.opacity(0.08))
                            .overlay(alignment: .leading) { Capsule().fill(Color(hex: c.color)).frame(width: max(4, g.size.width * c.amount / total)) }
                    }
                    .frame(height: 6)
                    .widgetAccentable()
                    Text(entry.hidden ? "•••" : Money.short(c.amount, entry.currency)).font(.caption.weight(.bold)).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
            }
            if family == .systemLarge, !entry.recent.isEmpty {
                Divider().padding(.vertical, 2)
                Text(String(localized: "Недавние")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                ForEach(entry.recent, id: \.self) { r in
                    HStack(spacing: 8) {
                        Image(systemName: r.symbol).font(.caption.weight(.bold)).foregroundStyle(Color(hex: r.color))
                            .frame(width: 26, height: 26).background(Color(hex: r.color).opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text(r.title).font(.footnote.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 0)
                        Text("−" + m(r.amount)).font(.footnote.weight(.semibold)).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(URL(string: "spend://hub/analytics"))
    }
}

// MARK: - Цель

struct GoalEntry: TimelineEntry {
    var date: Date
    var name: String?
    var symbol: String
    var color: UInt32
    var saved: Double
    var target: Double
    var currency: String
    var monthly: Double?
    var hidden: Bool

    static func current() -> GoalEntry {
        let d = SharedStore.load()
        // Ближайшая к завершению цель, которая ещё не достигнута.
        let g = d.goals.filter { $0.saved < $0.target && $0.completedAt == nil }.max { ($0.saved / max($0.target, 1)) < ($1.saved / max($1.target, 1)) } ?? d.goals.first
        guard let g else { return GoalEntry(date: Date(), name: nil, symbol: "target", color: 0x34D399, saved: 0, target: 0, currency: d.base, monthly: nil, hidden: false) }
        var monthly: Double?
        if let dl = g.deadline, dl > Date() {
            let months = max(1, Cal.current.dateComponents([.month], from: Date(), to: dl).month ?? 1)
            monthly = max(0, g.target - g.saved) / Double(months)
        }
        return GoalEntry(date: Date(), name: g.name, symbol: g.symbol, color: g.colorHex, saved: g.saved, target: g.target,
                         currency: g.currency, monthly: monthly, hidden: d.settings.hideAmounts)
    }

    static var sample: GoalEntry {
        GoalEntry(date: Date(), name: String(localized: "Подушка безопасности"), symbol: "shield.fill", color: 0x34D399, saved: 3_000, target: 6_000,
                  currency: "EUR", monthly: 429, hidden: false)
    }
}

struct GoalProvider: TimelineProvider {
    func placeholder(in context: Context) -> GoalEntry { .sample }
    func getSnapshot(in context: Context, completion: @escaping (GoalEntry) -> Void) { completion(context.isPreview ? .sample : .current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<GoalEntry>) -> Void) {
        completion(Timeline(entries: [.current()], policy: .after(Cal.current.startOfDay(for: Date().addingTimeInterval(86_400)))))
    }
}

struct GoalWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpendGoal", provider: GoalProvider()) { e in
            GoalWidgetView(entry: e).containerBackground(for: .widget) { WidgetBackdrop(tint: Color(hex: e.color)) }
        }
        .configurationDisplayName(String(localized: "Цель"))
        .description(String(localized: "Сколько уже отложено и сколько осталось до цели."))
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

struct GoalWidgetView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily? = nil
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: GoalEntry

    var body: some View {
        let p = entry.target > 0 ? min(entry.saved / entry.target, 1) : 0
        let tint = Color(hex: entry.color)
        if family == .accessoryCircular {
            Gauge(value: p) { Image(systemName: entry.symbol) } currentValueLabel: { Text("\(Int(p * 100))") }
                .gaugeStyle(.accessoryCircularCapacity)
                .widgetURL(URL(string: "spend://hub/goals"))
        } else if let name = entry.name {
            VStack(alignment: .leading, spacing: 6) {
                ZStack {
                    WidgetRing(progress: p, tint: tint, width: 8)
                    Image(systemName: entry.symbol).font(.system(size: 17, weight: .bold)).foregroundStyle(tint).widgetAccentable()
                }
                .frame(width: 52, height: 52)
                Spacer(minLength: 0)
                Text(name).font(.footnote.weight(.bold)).lineLimit(2)
                Text(entry.hidden ? "\(Int(p * 100))%" : "\(Int(p * 100))% · " + Money.short(entry.saved, entry.currency))
                    .font(.caption.weight(.semibold)).foregroundStyle(tint).monospacedDigit()
                if let m = entry.monthly, !entry.hidden {
                    Text(String(localized: "В месяц") + " " + Money.short(m, entry.currency)).font(.caption2).foregroundStyle(Palette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .widgetURL(URL(string: "spend://hub/goals"))
        } else {
            VStack(spacing: 6) {
                Image(systemName: "target").font(.title2).foregroundStyle(tint)
                Text(String(localized: "Поставьте цель")).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
            }
            .widgetURL(URL(string: "spend://hub/goals"))
        }
    }
}

// MARK: - Галерея для снимков (только отладочная сборка приложения)

#if DEBUG && !WIDGET_EXT
struct WidgetGallery: View {
    private let small = CGSize(width: 170, height: 170)
    private let medium = CGSize(width: 364, height: 170)

    private func tile<V: View>(_ size: CGSize, _ tint: Color, @ViewBuilder _ v: () -> V) -> some View {
        v().padding(DS.s16)
            .frame(width: size.width, height: size.height)
            .background(WidgetBackdrop(tint: tint))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func activity<V: View>(@ViewBuilder _ v: () -> V) -> some View {
        v().frame(width: 364)
            .background(Palette.card.opacity(0.94))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.s14) {
                HStack(spacing: DS.s14) {
                    tile(small, Palette.accent) { SummaryView(forcedFamily: .systemSmall, entry: .sample) }
                    tile(small, Palette.sky) { QuickAddView(forcedFamily: .systemSmall, entry: .sample) }
                }
                tile(medium, Palette.accent) { SummaryView(forcedFamily: .systemMedium, entry: .sample) }
                tile(medium, Palette.sky) { QuickAddView(forcedFamily: .systemMedium, entry: .sample) }
                HStack(spacing: DS.s14) {
                    tile(small, Palette.violet) { WaysView(forcedFamily: .systemSmall, entry: .sample) }
                    tile(small, Palette.violet) { PaymentsWidgetView(forcedFamily: .systemSmall, entry: .sample) }
                }
                tile(medium, Palette.violet) { PaymentsWidgetView(forcedFamily: .systemMedium, entry: .sample) }
                HStack(spacing: DS.s14) {
                    tile(small, Palette.income) { LoyaltyWidgetView(forcedFamily: .systemSmall, entry: .sample) }
                    tile(small, Color(hex: 0x34D399)) { GoalWidgetView(forcedFamily: .systemSmall, entry: .sample) }
                }
                tile(medium, Palette.violet) { MonthWidgetView(forcedFamily: .systemMedium, entry: .sample) }
                tile(CGSize(width: 364, height: 382), Palette.violet) { MonthWidgetView(forcedFamily: .systemLarge, entry: .sample) }
                activity { MoneyActivityCard(state: .init(value: 41, secondary: 1500, progress: 0.54, caption: String(localized: "Сегодня")), attributes: .init(kind: "budget", title: String(localized: "Остаток бюджета"), symbol: "chart.pie.fill", currency: "EUR")) }
                activity { TripActivityCard(state: .init(spent: 612, today: 48, day: 4, days: 7, paused: false), attributes: .init(tripID: UUID(), name: "Lisbon", flag: "🇵🇹", currency: "EUR", budget: 1200)) }
                activity { ShoppingActivityCard(state: .init(total: 35.08, count: 4, limit: 100), attributes: .init(merchant: "Lidl", currency: "EUR")) }
                activity { TrialActivityCard(state: .init(ends: Date().addingTimeInterval(3 * 86_400)), attributes: .init(subscriptionID: UUID(), name: "Netflix", amount: 12.99, currency: "EUR")) }
            }
            .padding(.vertical, DS.s16)
            .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        // Подложка как у домашнего экрана: тёмные обои ночью, светлые днём.
        .background(Color(white: 0.5).opacity(0.25).ignoresSafeArea())
    }
}
#endif
#endif
