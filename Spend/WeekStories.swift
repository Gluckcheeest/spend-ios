import SwiftUI
import Charts

// MARK: - Данные недели

struct WeekRecap {
    let interval: DateInterval
    let spent: Double
    let previous: Double
    let count: Int
    let days: [(date: Date, sum: Double)]
    let topCategory: CategorySum?
    let topPlace: MerchantSum?
    let biggest: Txn?
    let noSpendDays: Int
    let loyalty: Double
    let upcoming: [RecurringPayment]
    let upcomingSum: Double
    let budgetLeft: Double?

    var change: Double? { previous > 0 ? spent / previous - 1 : nil }
    var topDay: (date: Date, sum: Double)? { days.max { $0.sum < $1.sum } }
}

extension AppData {
    /// Последняя полная неделя (или со сдвигом назад на `back` недель).
    func weekInterval(back: Int = 0) -> DateInterval {
        let cal = Cal.current
        let thisWeek = cal.dateInterval(of: .weekOfYear, for: Date()) ?? DateInterval(start: Date(), duration: 7 * 86_400)
        let start = cal.date(byAdding: .weekOfYear, value: -(back + 1), to: thisWeek.start) ?? thisWeek.start
        return DateInterval(start: start, end: cal.date(byAdding: .day, value: 7, to: start) ?? start)
    }

    func weekRecap(_ w: DateInterval) -> WeekRecap {
        let cal = Cal.current
        let prev = DateInterval(start: cal.date(byAdding: .day, value: -7, to: w.start) ?? w.start, end: w.start)
        let list = txns.filter { $0.kind == .expense && w.contains($0.date) && $0.excluded != true }
        let days: [(Date, Double)] = (0..<7).map { i in
            let day = cal.date(byAdding: .day, value: i, to: w.start) ?? w.start
            return (day, list.filter { cal.isDate($0.date, inSameDayAs: day) }.reduce(0) { $0 + baseAmount($1) })
        }
        let nextWeek = DateInterval(start: w.end, end: cal.date(byAdding: .day, value: 7, to: max(w.end, Date())) ?? w.end)
        let upcoming = upcomingPayments(until: nextWeek.end).filter { $0.nextDate >= max(nextWeek.start, Date().addingTimeInterval(-86_400)) }
        let month = Period.month.interval(containing: Date())
        return WeekRecap(
            interval: w, spent: spent(in: w), previous: spent(in: prev), count: list.count, days: days,
            topCategory: byCategory(.expense, in: w).first, topPlace: merchants(in: w).max { $0.total < $1.total },
            biggest: list.max { baseAmount($0) < baseAmount($1) },
            noSpendDays: days.filter { $0.1 == 0 && $0.0 <= Date() }.count,
            loyalty: loyaltyGain(in: w).total,
            upcoming: upcoming, upcomingSum: upcoming.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) },
            budgetLeft: budget.map { $0 - spent(in: month) }
        )
    }
}

// MARK: - Баннер на главной

/// Карточка-приглашение: «Ваша неделя готова». Кружки как у историй.
struct WeekStoriesBanner: View {
    @Environment(SpendStore.self) private var store
    @State private var open = false
    @AppStorage("weekStoriesSeen") private var seen = 0.0

    var body: some View {
        let d = store.data
        let w = d.weekInterval()
        let r = d.weekRecap(w)
        let fresh = seen < w.start.timeIntervalSince1970
        let early = Date().timeIntervalSince(w.end) < 3 * 86_400
        if r.count > 0 && (fresh || early) { button(r, d, fresh: fresh, w: w) }
    }

    private func button(_ r: WeekRecap, _ d: AppData, fresh: Bool, w: DateInterval) -> some View {
        Button { open = true; seen = w.start.timeIntervalSince1970 } label: {
            HStack(spacing: DS.s14) {
                ZStack {
                    Circle().strokeBorder(
                        AngularGradient(colors: fresh ? [Palette.amber, Palette.coral, Palette.violet, Palette.amber] : [Palette.faint], center: .center),
                        lineWidth: 3)
                    Image(systemName: "play.fill").font(.title3).foregroundStyle(Palette.ink)
                }
                .frame(width: 52, height: 52)
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(localized: "Ваша неделя в историях")).font(.headline).foregroundStyle(Palette.ink)
                    Text(subtitle(r, d.base)).font(.subheadline).foregroundStyle(Palette.muted).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(Palette.faint)
            }
            .padding(DS.s14)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        }
        .buttonStyle(PressStyle())
        .fullScreenCover(isPresented: $open) { WeekStoriesView(back: 0).environment(store) }
    }

    private func subtitle(_ r: WeekRecap, _ cur: String) -> String {
        // Короткий диапазон: «13–19 дек.», через месяц — «29 дек. – 4 янв.» (длинные названия месяцев не влезали).
        let start = r.interval.start, end = r.interval.end.addingTimeInterval(-1)
        let sameMonth = Cal.current.isDate(start, equalTo: end, toGranularity: .month)
        let range = sameMonth
            ? "\(start.formatted(.dateTime.day()))–\(end.formatted(.dateTime.day().month(.abbreviated)))"
            : "\(start.formatted(.dateTime.day().month(.abbreviated))) – \(end.formatted(.dateTime.day().month(.abbreviated)))"
        return "\(range) · \(Money.format(r.spent, cur))"
    }
}

// MARK: - Истории

struct WeekStoriesView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State var back: Int
    @State private var page = 0
    @State private var progress: Double = 0
    @State private var paused = false
    private let duration: Double = 5.5
    private let tick = Timer.publish(every: 0.05, on: .main, in: .common).autoconnect()

    var body: some View {
        let d = store.data
        let r = d.weekRecap(d.weekInterval(back: back))
        let pages = slides(r, d)
        ZStack(alignment: .top) {
            pages[min(page, pages.count - 1)]
                .id(page)
                .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                .ignoresSafeArea()
            // Зоны касания: слева — назад, справа — вперёд; удержание — пауза.
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).onTapGesture { go(-1, pages.count) }
                    .accessibilityLabel(Text(String(localized: "Назад")))
                Color.clear.contentShape(Rectangle()).onTapGesture { go(1, pages.count) }
                    .accessibilityLabel(Text(String(localized: "Дальше")))
            }
            .simultaneousGesture(LongPressGesture(minimumDuration: 0.25).onChanged { _ in paused = true }.onEnded { _ in paused = false })
            .gesture(DragGesture(minimumDistance: 40).onEnded { v in if v.translation.height > 80 { dismiss() } })
            VStack(spacing: DS.s10) {
                HStack(spacing: 4) {
                    ForEach(0..<pages.count, id: \.self) { i in
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.3))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(.white).frame(width: g.size.width * (i < page ? 1 : i == page ? progress : 0))
                                }
                        }
                        .frame(height: 3)
                    }
                }
                HStack {
                    let from = DayFormat.dayMonth(r.interval.start), to = DayFormat.dayMonth(r.interval.end.addingTimeInterval(-1))
                    Text(String(localized: "Неделя \(from) – \(to)"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                    Spacer()
                    if page == pages.count - 1 {
                        ShareLink(item: shareImage(r, d), preview: SharePreview(String(localized: "Моя неделя в Embera"), image: shareImage(r, d))) {
                            Image(systemName: "square.and.arrow.up").font(.headline).foregroundStyle(.white).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(Text(String(localized: "Поделиться")))
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.headline).foregroundStyle(.white).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel(Text(String(localized: "Закрыть")))
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.top, DS.s8)
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden()
        .onReceive(tick) { _ in
            guard !paused, !reduceMotion || page < pages.count - 1 else { return }
            progress += 0.05 / duration
            if progress >= 1 { go(1, pages.count) }
        }
        .sensoryFeedback(.selection, trigger: page)
        .task {
            #if DEBUG
            if let p = DebugFlags.value("-week-page").flatMap(Int.init) { page = p; paused = true; progress = 0.5 }
            #endif
        }
    }

    private func go(_ step: Int, _ count: Int) {
        let next = page + step
        if next >= count { dismiss(); return }
        withAnimation(.snappy(duration: 0.3)) { page = max(0, next) }
        progress = 0
    }

    // MARK: Слайды

    private func slides(_ r: WeekRecap, _ d: AppData) -> [AnyView] {
        var out: [AnyView] = []
        // 1. Итог и сравнение с прошлой неделей.
        out.append(AnyView(slide([0x7C3AED, 0x1E1B4B], symbol: "sparkles") {
            Text(String(localized: "За неделю вы потратили")).font(.title3.weight(.semibold)).opacity(0.85)
            big(Money.format(r.spent, d.base))
            if let c = r.change {
                let diff = abs(c).formatted(.percent.precision(.fractionLength(0...1)))
                Text(c > 0 ? String(localized: "На \(diff) больше, чем на прошлой неделе")
                           : String(localized: "На \(diff) меньше, чем на прошлой неделе"))
                    .font(.title3.weight(.semibold))
                    .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
                    .background(Capsule().fill(.white.opacity(0.16)))
            }
            Text(String(localized: "Операций: \(r.count)")).font(.headline).opacity(0.8)
        }))
        // 2. По дням: самый дорогой день подсвечен.
        if let top = r.topDay, top.sum > 0 {
            out.append(AnyView(slide([0x0EA5E9, 0x0C4A6E], symbol: "calendar") {
                Text(String(localized: "Самый дорогой день")).font(.title3.weight(.semibold)).opacity(0.85)
                big(top.date.formatted(.dateTime.weekday(.wide).locale(AppLocale.locale)).capitalized, money: false)
                Text(Money.format(top.sum, d.base)).font(.title2.weight(.bold)).monospacedDigit()
                Chart(Array(r.days.enumerated()), id: \.offset) { i, day in
                    BarMark(x: .value("d", day.date.formatted(.dateTime.weekday(.narrow).locale(AppLocale.locale)) + "\(i)"), y: .value("s", day.sum))
                        .foregroundStyle(day.date == top.date ? .white : .white.opacity(0.35))
                        .cornerRadius(6)
                }
                .chartXAxis {
                    AxisMarks { v in
                        AxisValueLabel { if let s = v.as(String.self) { Text(String(s.dropLast())).foregroundStyle(.white.opacity(0.8)) } }
                    }
                }
                .chartYAxis(.hidden)
                .frame(height: 180)
                if r.noSpendDays > 0 {
                    Text(String(localized: "Дней без трат: \(r.noSpendDays)")).font(.headline).opacity(0.85)
                }
            }))
        }
        // 3. Главная категория.
        if let c = r.topCategory, r.spent > 0 {
            out.append(AnyView(slide([c.category.colorHex, 0x111827], symbol: c.category.symbol) {
                Text(String(localized: "Больше всего ушло на")).font(.title3.weight(.semibold)).opacity(0.85)
                big(c.category.name, money: false)
                Text(Money.format(c.sum, d.base)).font(.title2.weight(.bold)).monospacedDigit()
                let share = (c.sum / r.spent).formatted(.percent.precision(.fractionLength(0)))
                Text(String(localized: "\(share) недели")).font(.headline).opacity(0.85)
            }))
        }
        // 4. Любимое место.
        if let m = r.topPlace, m.count >= 2 {
            out.append(AnyView(slide([0xF59E0B, 0xB91C1C], symbol: "storefront.fill") {
                Text(String(localized: "Чаще всего — здесь")).font(.title3.weight(.semibold)).opacity(0.85)
                big(m.name, money: false)
                Text(String(localized: "\(m.count) раз · \(Money.format(m.total, d.base))")).font(.title2.weight(.bold)).monospacedDigit()
            }))
        }
        // 5. Самая крупная покупка.
        if let b = r.biggest {
            out.append(AnyView(slide([0xFF6B5E, 0x7C2D12], symbol: "flame.fill") {
                Text(String(localized: "Самая крупная трата")).font(.title3.weight(.semibold)).opacity(0.85)
                big(Money.format(d.baseAmount(b), d.base))
                Text(d.title(of: b)).font(.title2.weight(.bold)).lineLimit(2)
                Text(b.date.formatted(.dateTime.weekday(.wide).day().month(.wide).locale(AppLocale.locale))).font(.headline).opacity(0.85)
            }))
        }
        // 6. Победы недели: выгода по картам, бюджет.
        if r.loyalty > 0.005 || (r.budgetLeft ?? -1) >= 0 {
            out.append(AnyView(slide([0x10B981, 0x064E3B], symbol: "trophy.fill") {
                Text(String(localized: "Победы недели")).font(.title3.weight(.semibold)).opacity(0.85)
                if r.loyalty > 0.005 {
                    big(Money.format(r.loyalty, d.base))
                    Text(String(localized: "сэкономили по картам лояльности")).font(.title3.weight(.semibold))
                }
                if let left = r.budgetLeft, left >= 0 {
                    Label(String(localized: "В бюджете месяца ещё \(Money.format(left, d.base))"), systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
                        .background(Capsule().fill(.white.opacity(0.16)))
                }
            }))
        }
        // 7. Что впереди.
        if !r.upcoming.isEmpty {
            out.append(AnyView(slide([0x6366F1, 0x0F172A], symbol: "arrow.forward.circle.fill") {
                Text(String(localized: "На следующей неделе спишется")).font(.title3.weight(.semibold)).opacity(0.85)
                big(Money.format(r.upcomingSum, d.base))
                VStack(alignment: .leading, spacing: DS.s10) {
                    ForEach(r.upcoming.prefix(4)) { p in
                        HStack(spacing: DS.s10) {
                            SubIcon(p, size: 34)
                            Text(p.name).font(.headline).lineLimit(1)
                            Spacer()
                            Text(DayFormat.dayMonth(p.nextDate)).font(.subheadline).opacity(0.8)
                        }
                    }
                }
            }))
        }
        // 8. Финал: карточка, которой не стыдно поделиться.
        out.append(AnyView(slide([0x111827, 0x7C3AED], symbol: nil) {
            shareCard(r, d)
        }))
        return out
    }

    private func big(_ s: String, money: Bool = true) -> some View {
        Text(s).font(.system(size: 56, weight: .bold, design: .rounded)).monospacedDigit()
            .lineLimit(2).minimumScaleFactor(0.4)
            .moneyPrivacy(money && store.hide)
    }

    private func slide<Content: View>(_ colors: [UInt32], symbol: String?, @ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: colors.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing)
            if let symbol {
                Image(systemName: symbol).font(.system(size: 220)).foregroundStyle(.white.opacity(0.08))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 120).offset(x: 40)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: DS.s14) { content() }
                .foregroundStyle(.white)
                .padding(.horizontal, DS.s24)
                .padding(.bottom, 90)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func shareCard(_ r: WeekRecap, _ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s14) {
            Text(String(localized: "Моя неделя")).font(.title3.weight(.semibold)).opacity(0.85)
            Text(Money.format(r.spent, d.base)).font(.system(size: 52, weight: .bold, design: .rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.4).moneyPrivacy(store.hide)
            VStack(alignment: .leading, spacing: DS.s8) {
                if let c = r.change { row("chart.line.uptrend.xyaxis", String(localized: "\(pct(c)) к прошлой неделе")) }
                if let c = r.topCategory { row(c.category.symbol, c.category.name) }
                if r.noSpendDays > 0 { row("leaf.fill", String(localized: "Дней без трат: \(r.noSpendDays)")) }
                if r.loyalty > 0.005 { row("creditcard.and.123", String(localized: "Выгода по картам: \(Money.format(r.loyalty, d.base))")) }
            }
            .font(.headline)
            Text(verbatim: "Embera").font(.system(.title3, design: .rounded).weight(.bold)).opacity(0.6).padding(.top, DS.s8)
        }
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: DS.s10) {
            Image(systemName: symbol).frame(width: 24)
            Text(text).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    @MainActor private func shareImage(_ r: WeekRecap, _ d: AppData) -> Image {
        let view = ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Color(hex: 0x111827), Color(hex: 0x7C3AED)], startPoint: .topLeading, endPoint: .bottomTrailing)
            shareCard(r, d).foregroundStyle(.white).padding(40)
        }
        .frame(width: 1080 / 3, height: 1920 / 3)
        .environment(store)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        return renderer.uiImage.map { Image(uiImage: $0) } ?? Image(systemName: "photo")
    }
}


// MARK: - Все недели

/// Раздел: прошлые недели — каждую можно пересмотреть историями.
struct WeekStoriesList: View {
    @Environment(SpendStore.self) private var store
    @State private var open: Int?

    var body: some View {
        let d = store.data
        let any = (0..<12).contains { d.weekRecap(d.weekInterval(back: $0)).count > 0 }
        let weeks = (0..<12).map { (back: $0, r: d.weekRecap(d.weekInterval(back: $0))) }.filter { $0.r.count > 0 }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                // Истории собираются из завершённых недель: пока их нет — объясняем, а не показываем пустой экран.
                if !any {
                    EmptyState(symbol: "play.rectangle.on.rectangle.fill",
                               title: String(localized: "Первая история — в понедельник"),
                               subtitle: String(localized: "Когда закончится неделя с тратами, здесь появится её история: сколько ушло, на что больше всего и как по сравнению с прошлой."),
                               tint: Palette.violet)
                        .padding(.top, DS.s40)
                }
                if let first = weeks.first {
                    cover(first.r, back: first.back, hero: true)
                }
                if weeks.count > 1 {
                    Text(String(localized: "Прошлые недели")).font(.headline).padding(.top, DS.s4).padding(.horizontal, DS.s4)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(weeks.dropFirst(), id: \.back) { w in cover(w.r, back: w.back, hero: false) }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .contentMargins(.top, DS.s8, for: .scrollContent)
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "Неделя в историях"))
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: Binding(get: { open.map { IDInt(id: $0) } }, set: { open = $0?.id })) { b in
            WeekStoriesView(back: b.id).environment(store)
        }
        .task {
            #if DEBUG
            if DebugFlags.args.contains("-week-open") { try? await Task.sleep(for: .milliseconds(700)); open = 0 }
            #endif
        }
    }
}

extension WeekStoriesList {
    /// Обложка истории: цвет главной категории недели, полоски «кадров», сумма и сравнение с прошлой неделей.
    @ViewBuilder func cover(_ r: WeekRecap, back: Int, hero: Bool) -> some View {
        let d = store.data
        let c = Color(hex: r.topCategory?.category.colorHex ?? 0x8B5CF6)
        let maxDay = max(r.days.map(\.sum).max() ?? 0, 1)
        Button { open = back } label: {
            VStack(alignment: .leading, spacing: hero ? DS.s12 : DS.s8) {
                HStack(spacing: 3) {
                    ForEach(0..<5, id: \.self) { _ in Capsule().fill(.white.opacity(0.55)).frame(height: 3) }
                }
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(back == 0 ? String(localized: "Прошлая неделя") : "\(DayFormat.dayMonth(r.interval.start)) – \(DayFormat.dayMonth(r.interval.end.addingTimeInterval(-1)))")
                            .font(hero ? .headline : .footnote.weight(.semibold)).foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.8)
                        if hero {
                            Text("\(DayFormat.dayMonth(r.interval.start)) – \(DayFormat.dayMonth(r.interval.end.addingTimeInterval(-1)))")
                                .font(.subheadline).foregroundStyle(.white.opacity(0.75))
                        }
                    }
                    Spacer(minLength: 0)
                    if let sym = r.topCategory?.category.symbol {
                        Image(systemName: sym).font(hero ? .title3.weight(.semibold) : .footnote.weight(.semibold)).foregroundStyle(.white)
                            .frame(width: hero ? 40 : 28, height: hero ? 40 : 28).background(Circle().fill(.white.opacity(0.2)))
                    }
                }
                Spacer(minLength: hero ? DS.s8 : DS.s4)
                if hero {
                    // Неделя по дням — мини-столбики.
                    HStack(alignment: .bottom, spacing: DS.s6) {
                        ForEach(Array(r.days.enumerated()), id: \.offset) { _, day in
                            Capsule().fill(.white.opacity(day.sum == maxDay ? 0.95 : 0.4))
                                .frame(height: max(4, 44 * day.sum / maxDay))
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 44, alignment: .bottom)
                }
                Text(Money.format(r.spent, d.base))
                    .font(.system(hero ? .largeTitle : .title3, design: .rounded, weight: .bold)).monospacedDigit()
                    .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.5)
                    .moneyPrivacy(store.hide)
                HStack(spacing: DS.s6) {
                    if let top = r.topCategory {
                        Text(top.category.name).lineLimit(1)
                    }
                    if let ch = r.change {
                        Text(verbatim: (ch > 0 ? "↑ " : "↓ ") + DebtHero.pct(abs(ch)))
                            .padding(.horizontal, DS.s6).padding(.vertical, 2)
                            .background(Capsule().fill(.white.opacity(0.2)))
                    }
                    Spacer(minLength: 0)
                    if hero {
                        Label(String(localized: "Смотреть"), systemImage: "play.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(c.mix(with: .black, by: 0.35))
                            .padding(.horizontal, DS.s14).frame(height: 36).background(Capsule().fill(.white))
                    }
                }
                .font(hero ? .subheadline.weight(.medium) : .caption.weight(.medium)).foregroundStyle(.white.opacity(0.9))
            }
            .padding(hero ? DS.s20 : DS.s14)
            .frame(maxWidth: .infinity, minHeight: hero ? 260 : 170, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                    .fill(LinearGradient(colors: [c.mix(with: .white, by: 0.1), c.mix(with: .black, by: 0.45)], startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(.white.opacity(0.12)))
            .shadow(color: c.opacity(hero ? 0.3 : 0.15), radius: hero ? 16 : 8, y: 6)
        }
        .buttonStyle(PressStyle())
    }
}

struct IDInt: Identifiable { let id: Int }
