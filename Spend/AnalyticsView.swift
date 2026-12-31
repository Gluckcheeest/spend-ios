import SwiftUI
import Charts

/// Точка графика: столбик за день/месяц, разбитый по категории.
struct BarPoint: Identifiable, Hashable {
    var bucket: Date
    var group: String
    var color: UInt32
    var sum: Double
    var id: String { "\(bucket.timeIntervalSince1970)-\(group)" }
}

struct AnalyticsView: View {
    @State private var grownBars = Int.max
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SpendStore.self) private var store
    @State private var period: Period = .month
    @State private var anchor = Date()
    @State private var kind: TxKind = .expense
    @State private var selectedCategory: String?
    /// Категории, снятые галочкой: не входят в кольцо и итог.
    @State private var excluded: Set<String> = []
    @State private var customStart = Cal.current.date(byAdding: .day, value: -13, to: Date()) ?? Date()
    @State private var customEnd = Date()
    @State private var pickingRange = false
    @State private var accountFilter: UUID?
    @State private var scope = 0
    @State private var groupBy: GroupBy = .category
    @State private var lineChart = false
    /// Палец на графике: выбранный столбец периода и день месяца.
    @State private var scrub: Date?
    @State private var scrubDay: Int?
    @State private var naming = false
    @State private var rangeName = ""

    enum GroupBy: String, CaseIterable, Identifiable {
        case category, account, tag
        var id: String { rawValue }
        var title: String {
            switch self {
            case .category: return String(localized: "Категории")
            case .account: return String(localized: "Счета")
            case .tag: return String(localized: "Теги")
            }
        }
        var symbol: String {
            switch self {
            case .category: return "square.grid.2x2"
            case .account: return "creditcard"
            case .tag: return "number"
            }
        }
    }

    /// Данные с учётом фильтра по счёту.
    private var data: AppData {
        var d = store.data
        if let a = accountFilter { d.txns = d.txns.filter { $0.accountID == a || $0.toAccountID == a } }
        if scope == 1 { d.txns = d.txns.filter { $0.shared != true } }
        if scope == 2 { d.txns = d.txns.filter { $0.shared == true } }
        return d
    }

    private var interval: DateInterval {
        switch period {
        case .custom:
            let a = Cal.current.startOfDay(for: min(customStart, customEnd))
            let b = Cal.current.date(byAdding: .day, value: 1, to: Cal.current.startOfDay(for: max(customStart, customEnd))) ?? a
            return DateInterval(start: a, end: b)
        case .all:
            let first = store.data.txns.map(\.date).min() ?? Date()
            return DateInterval(start: Cal.current.startOfDay(for: first), end: Cal.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
        default: return period.interval(containing: anchor)
        }
    }
    private var previous: DateInterval { store.data.previousInterval(interval) }
    private var isCurrent: Bool { !period.shiftable || interval.contains(Date()) }
    private var unit: Calendar.Component {
        if period == .all || period == .custom { return interval.duration > 120 * 86_400 ? .month : .day }
        return period.bucket
    }

    var body: some View {
        let d = data
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                periodBar
                if period == .month { cumulativeCard(d).entrance(0) }
                trio(d).entrance(0)
                SubsFanCard().entrance(1)
                chartCard(d).entrance(1)
                donutCard(d).entrance(3)
                AnomalyCards().edgeSoftening()
                if let c = selectedCategory { CategoryYearCard(categoryID: c).edgeSoftening() }
                HabitFactsCard().edgeSoftening()
                insightsGrid(d).edgeSoftening()
                extremesCard(d).edgeSoftening()
                flowCard(d).edgeSoftening()
                if period == .month && isCurrent { forecastCard(d).edgeSoftening() }
                scoreCard(d).edgeSoftening()
                topMerchants(d).edgeSoftening()
                AccountsSpendCard(interval: interval).edgeSoftening()
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            .animation(.snappy, value: period)
            .animation(.snappy, value: anchor)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "Аналитика"))
        .navigationBarTitleDisplayMode(.inline)
        .haptic(.selection, trigger: anchor)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink { AskView() } label: { Image(systemName: "sparkles").spokenSymbol("sparkles") }
                    .accessibilityLabel(String(localized: "Спросить Embera"))
            }
            ToolbarItem(placement: .primaryAction) {
                ShareLink(item: report(d)) { Image(systemName: "square.and.arrow.up").offset(y: -1.5) } // значок «тяжёлый» снизу — чуть выше, чтобы стоял по центру круга
                    .accessibilityLabel(String(localized: "Поделиться отчётом"))
            }
        }
        .alert(String(localized: "Название периода"), isPresented: $naming) {
            TextField(String(localized: "Например: Отпуск"), text: $rangeName)
            Button(String(localized: "Сохранить")) {
                let r = SavedRange(name: rangeName.isEmpty ? period.label(anchor) : rangeName, start: interval.start, end: interval.end.addingTimeInterval(-1))
                store.updateSettings { $0.savedRanges.append(r) }
                rangeName = ""
            }
            Button(String(localized: "Отмена"), role: .cancel) {}
        }
    }

    // MARK: Период

    private var periodBar: some View {
        VStack(spacing: DS.s12) {
            ScrollView(.horizontal) {
                HStack(spacing: DS.s8) {
                    ForEach(Period.allCases) { p in
                        Button {
                            withAnimation(.snappy) {
                                period = p
                                anchor = Date()
                                selectedCategory = nil
                            }
                            if p == .custom { pickingRange = true }
                        } label: {
                            Chip(title: p.title, active: period == p)
                        }
                        .buttonStyle(.plain)
                    }
                    ForEach(store.settings.savedRanges) { r in
                        Button {
                            withAnimation(.snappy) { customStart = r.start; customEnd = r.end; period = .custom; selectedCategory = nil }
                        } label: {
                            Chip(title: r.name, symbol: "bookmark.fill", active: period == .custom && Cal.current.isDate(customStart, inSameDayAs: r.start) && Cal.current.isDate(customEnd, inSameDayAs: r.end), tint: Palette.violet)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) { store.updateSettings { $0.savedRanges.removeAll { $0.id == r.id } } } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            // Лента периодов доходит до краёв экрана: чипы уезжают за край, а не обрезаются на полуслове.
            .contentMargins(.horizontal, DS.s16, for: .scrollContent)
            .scrollClipDisabled()
            .padding(.horizontal, -DS.s16)
            HStack(spacing: DS.s8) {
                Menu {
                    // Пункты со значками счетов; отметку выбранного ставит сам Picker.
                    Picker(String(localized: "Счёт"), selection: $accountFilter) {
                        Label(String(localized: "Все счета"), systemImage: "rectangle.stack.fill").tag(UUID?.none)
                        ForEach(store.data.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(UUID?.some(a.id)) }
                    }
                } label: {
                    Chip(title: store.data.account(accountFilter)?.name ?? String(localized: "Все счета"), symbol: store.data.account(accountFilter)?.kind.symbol ?? "creditcard", active: accountFilter != nil, tint: Palette.blue)
                }
                if store.data.family.enabled {
                    Menu {
                        Picker(String(localized: "Чьи траты"), selection: $scope) {
                            Label(String(localized: "Все траты"), systemImage: "person.2").tag(0)
                            Label(String(localized: "Личные"), systemImage: "person").tag(1)
                            Label(String(localized: "Семейные"), systemImage: "house").tag(2)
                        }
                    } label: {
                        Chip(title: [String(localized: "Все траты"), String(localized: "Личные"), String(localized: "Семейные")][scope], symbol: "person.2", active: scope != 0, tint: Palette.violet)
                    }
                }
                Menu {
                    Picker(String(localized: "Группировка"), selection: $groupBy) { ForEach(GroupBy.allCases) { g in Label(g.title, systemImage: g.symbol).tag(g) } }
                } label: {
                    Chip(title: groupBy.title, symbol: groupBy.symbol, active: groupBy != .category, tint: Palette.amber)
                }
                Spacer()
                if period == .custom || period == .last7 || period == .last30 {
                    Button { naming = true } label: { Image(systemName: "bookmark").spokenSymbol("bookmark").font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.plain).foregroundStyle(Palette.muted)
                        .accessibilityLabel(String(localized: "Сохранить период"))
                }
            }
            PeriodPill(title: period == .custom ? "\(DayFormat.dayMonth(interval.start)) – \(DayFormat.dayMonth(interval.end.addingTimeInterval(-1)))" : period.label(anchor),
                       canBack: period.shiftable, canForward: period.shiftable && !isCurrent,
                       onTitle: period == .custom ? { pickingRange = true } : nil,
                       back: { withAnimation(.snappy) { anchor = period.shift(anchor, by: -1); selectedCategory = nil } },
                       forward: { withAnimation(.snappy) { anchor = period.shift(anchor, by: 1); selectedCategory = nil } })
        }
        .sheet(isPresented: $pickingRange) {
            RangeSheet(start: $customStart, end: $customEnd)
                .environment(store)
                .presentationDetents([.large])
                
                .themedSheet(Palette.violet)
        }
    }

    // MARK: Расходы · Доходы · Сбережения

    private func trio(_ d: AppData) -> some View {
        let spent = d.spent(in: interval), earned = d.earned(in: interval)
        let pSpent = d.spent(in: previous), pEarned = d.earned(in: previous)
        let saved = earned - spent, pSaved = pEarned - pSpent
        return HStack(spacing: DS.s10) {
            trioCell(String(localized: "Расходы"), spent, pSpent, Palette.coral, d.base, kind == .expense, lowerIsBetter: true) { kind = .expense }
            trioCell(String(localized: "Доходы"), earned, pEarned, Palette.income, d.base, kind == .income, lowerIsBetter: false) { kind = .income }
            trioCell(String(localized: "Накоплено"), saved, pSaved, Palette.blue, d.base, false, lowerIsBetter: false, footnote: earned > 0 ? String(localized: "\(Int((saved / earned * 100).rounded()))% дохода") : nil)
        }
    }

    private func trioCell(_ title: String, _ value: Double, _ prev: Double, _ tint: Color, _ code: String, _ active: Bool,
                          lowerIsBetter: Bool, footnote: String? = nil, action: (() -> Void)? = nil) -> some View {
        let delta = prev != 0 ? (value - prev) / abs(prev) : nil
        let good = delta.map { lowerIsBetter ? $0 <= 0 : $0 >= 0 } ?? true
        return Button { action?() } label: {
            VStack(alignment: .leading, spacing: DS.s6) {
                HStack(spacing: DS.s6) {
                    Circle().fill(tint).frame(width: 7, height: 7)
                    Text(title).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                        .lineLimit(1).minimumScaleFactor(0.7)
                }
                Text(Money.compact(value, code))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .lineLimit(1).minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
                    .moneyPrivacy(store.hide)
                if let f = footnote {
                    Text(f).font(.caption2).foregroundStyle(Palette.muted)
                } else if let delta, abs(delta) >= 0.005 {
                    Text("\(delta > 0 ? "↑" : "↓") \(Int(abs(delta * 100).rounded()))%")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(good ? Palette.income : Palette.coral)
                } else {
                    Text(" ").font(.caption2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.s14)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
            .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(active ? tint.opacity(0.7) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(PressStyle())
        .disabled(action == nil)
    }

    // MARK: Столбики по категориям

    private func points(_ d: AppData) -> [BarPoint] {
        let cal = Cal.current
        let top = d.byCategory(kind, in: interval).prefix(4).map(\.category.id)
        var dict: [String: BarPoint] = [:]
        if groupBy != .category {
            let palette: [UInt32] = [0x60A5FA, 0xA78BFA, 0xF472B6, 0xFBBF24, 0x34D399, 0x4B5563]
            let key: (Txn) -> String = { t in
                switch groupBy {
                case .account: return d.account(t.accountID)?.name ?? String(localized: "Без счёта")
                case .tag: return t.tags.first ?? String(localized: "Без тега")
                case .category: return ""
                }
            }
            let items = d.items(in: interval, kind: kind)
            var totals: [String: Double] = [:]
            for t in items { totals[key(t), default: 0] += d.baseAmount(t) }
            let topNames = totals.sorted { $0.value > $1.value }.prefix(5).map(\.key)
            for t in items {
                let bucket = cal.dateInterval(of: unit, for: t.date)?.start ?? t.date
                let k = key(t)
                let idx = topNames.firstIndex(of: k)
                let group = idx == nil ? String(localized: "Другое") : k
                let id = "\(bucket.timeIntervalSince1970)-\(group)"
                var p = dict[id] ?? BarPoint(bucket: bucket, group: group, color: palette[idx ?? 5], sum: 0)
                p.sum += d.baseAmount(t)
                dict[id] = p
            }
            return dict.values.sorted { $0.bucket < $1.bucket }
        }
        for t in d.items(in: interval, kind: kind) {
            let bucket = cal.dateInterval(of: unit, for: t.date)?.start ?? t.date
            let topID = d.topCategory(t.categoryID)?.id ?? "__none"
            let inTop = top.contains(topID)
            let c = d.category(topID)
            let group = inTop ? (c?.name ?? String(localized: "Без категории")) : String(localized: "Другое")
            let color = inTop ? (c?.colorHex ?? 0x6B7280) : 0x4B5563
            let key = "\(bucket.timeIntervalSince1970)-\(group)"
            var p = dict[key] ?? BarPoint(bucket: bucket, group: group, color: color, sum: 0)
            p.sum += d.baseAmount(t)
            dict[key] = p
        }
        return dict.values.sorted { $0.bucket < $1.bucket }
    }

    private func chartCard(_ d: AppData) -> some View {
        let pts = points(d)
        let groups = Array(pts.map(\.group).uniqued())
        let colors = groups.map { g in Color(hex: pts.first { $0.group == g }?.color ?? 0x6B7280) }
        let total = pts.reduce(0) { $0 + $1.sum }
        let buckets = max(1, Set(pts.map(\.bucket)).count)
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack(alignment: .firstTextBaseline) {
                Text(kind == .expense ? String(localized: "Расходы") : String(localized: "Доходы")).font(.headline)
                Button { withAnimation(.snappy) { lineChart.toggle() } } label: {
                    Image(systemName: lineChart ? "chart.bar.fill" : "chart.xyaxis.line").font(.caption.weight(.bold))
                        .foregroundStyle(Palette.muted).frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.ink.opacity(0.06)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(lineChart ? String(localized: "Столбики") : String(localized: "Линии"))
                Spacer()
                if total > 0 {
                    Text(String(localized: "в среднем \(Money.short(total / Double(max(buckets, 1)), d.base)) / \(unit == .month ? String(localized: "мес") : unit == .hour ? String(localized: "ч") : String(localized: "день"))"))
                        .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
            }
            if pts.isEmpty {
                Text(String(localized: "Нет данных за этот период")).font(.subheadline).foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                let avg = total / Double(max(buckets, 1))
                let bucketIndex = Dictionary(uniqueKeysWithValues: Array(Set(pts.map(\.bucket))).sorted().enumerated().map { ($1, $0) })
                let picked: Date? = scrub.flatMap { at in bucketIndex.keys.min { abs($0.timeIntervalSince(at)) < abs($1.timeIntervalSince(at)) } }
                let pickedSum: Double = picked.map { b in pts.filter { $0.bucket == b }.reduce(0) { $0 + $1.sum } } ?? 0
                Chart {
                    ForEach(pts) { p in
                        if lineChart {
                            LineMark(x: .value(String(localized: "Дата"), p.bucket, unit: unit), y: .value(String(localized: "Сумма"), p.sum))
                                .foregroundStyle(by: .value(String(localized: "Категория"), p.group))
                                .interpolationMethod(.catmullRom)
                                .symbol(.circle)
                        } else {
                            BarMark(x: .value(String(localized: "Дата"), p.bucket, unit: unit),
                                    y: .value(String(localized: "Сумма"), (bucketIndex[p.bucket] ?? 0) < grownBars ? p.sum : 0))
                                .foregroundStyle(by: .value(String(localized: "Категория"), p.group))
                                .cornerRadius(4)
                        }
                    }
                    if let picked {
                        RuleMark(x: .value(String(localized: "Дата"), picked, unit: unit))
                            .foregroundStyle(Palette.ink.opacity(0.28))
                            .lineStyle(StrokeStyle(lineWidth: 1))
                            .zIndex(-1)
                            .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ScrubCallout(title: scrubTitle(picked), value: store.hide ? "•••" : Money.format(pickedSum, d.base))
                            }
                    }
                    if !lineChart && buckets > 1 && avg > 0 {
                        RuleMark(y: .value(String(localized: "Среднее"), avg))
                            .foregroundStyle(Palette.ink.opacity(0.55))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .annotation(position: .top, alignment: .leading) {
                                Text(store.hide ? String(localized: "ср.") : String(localized: "ср. \(Money.compact(avg, d.base))"))
                                    .font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                            }
                    }
                }
                .chartForegroundStyleScale(domain: groups, range: colors)
                .chartLegend(position: .bottom, alignment: .leading, spacing: DS.s10)
                .chartXSelection(value: $scrub)
                .haptic(.selection, trigger: picked)
                .chartYAxis {
                    AxisMarks(position: .leading) { v in
                        AxisGridLine().foregroundStyle(Palette.ink.opacity(0.06))
                        AxisValueLabel { if let x = v.as(Double.self) { Text(store.hide ? "•" : Money.compact(x, d.base)) } }
                    }
                }
                .chartXAxis {
                    if unit == .month {
                        AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) }
                    } else if unit == .hour {
                        AxisMarks(values: .stride(by: .hour, count: 6)) { _ in AxisValueLabel(format: .dateTime.hour()) }
                    } else if period == .week {
                        AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) }
                    } else {
                        AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day()) }
                    }
                }
                .frame(height: DS.chart)
                .task(id: "\(buckets)-\(total)") {
                    // Столбцы вырастают по очереди, слева направо.
                    if reduceMotion { grownBars = .max; return }
                    grownBars = 0
                    for i in 1...max(1, buckets) {
                        withAnimation(.spring(duration: 0.45, bounce: 0.15)) { grownBars = i }
                        try? await Task.sleep(for: .milliseconds(40))
                    }
                    grownBars = .max
                }
                .reveal()
            }
        }
        .card(tint: Palette.orange)
    }

    // MARK: Кольцо по категориям

    private func donutCard(_ d: AppData) -> some View {
        let cats = d.byCategory(kind, in: interval)
        let shown = cats.filter { !excluded.contains($0.category.id) }
        let total = shown.reduce(0) { $0 + $1.sum }
        let prev = Dictionary(uniqueKeysWithValues: d.byCategory(kind, in: previous).map { ($0.category.id, $0.sum) })
        let selected = shown.first { $0.category.id == selectedCategory }
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack {
                Text(String(localized: "По категориям")).font(.headline)
                Spacer()
                if !excluded.isEmpty {
                    Button(String(localized: "Показать все")) { withAnimation(.snappy) { excluded = [] } }
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                }
            }
            if cats.isEmpty {
                Text(String(localized: "Пока пусто")).font(.subheadline).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ZStack {
                    Chart(shown) { c in
                        SectorMark(angle: .value(String(localized: "Сумма"), c.sum), innerRadius: .ratio(0.68), angularInset: 2)
                            .cornerRadius(5)
                            .foregroundStyle(Color(hex: c.category.colorHex))
                            .opacity(selectedCategory == nil || selectedCategory == c.category.id ? 1 : 0.3)
                    }
                    .chartAngleSelection(value: Binding<Double?>(get: { nil }, set: { v in
                        guard let v else { return }
                        var acc = 0.0
                        for c in shown { acc += c.sum; if v <= acc { withAnimation(.snappy) { selectedCategory = selectedCategory == c.category.id ? nil : c.category.id }; break } }
                    }))
                    .frame(height: 220)
                    VStack(spacing: DS.s2) {
                        Text(selected?.category.name ?? (excluded.isEmpty ? String(localized: "Всего") : String(localized: "Без скрытых"))).font(.caption).foregroundStyle(Palette.muted)
                        Text(Money.format(selected?.sum ?? total, d.base))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .contentTransition(.numericText())
                            .moneyPrivacy(store.hide)
                        if let s = selected, total > 0 {
                            Text("\(Int((s.sum / total * 100).rounded()))%").font(.caption.weight(.semibold)).foregroundStyle(Color(hex: s.category.colorHex))
                        }
                    }
                }
                VStack(spacing: DS.s12) {
                    ForEach(cats) { c in
                        let off = excluded.contains(c.category.id)
                        HStack(spacing: DS.s10) {
                            Button {
                                withAnimation(.snappy) {
                                    if off { excluded.remove(c.category.id) } else { excluded.insert(c.category.id) }
                                    if selectedCategory == c.category.id { selectedCategory = nil }
                                }
                            } label: {
                                Image(systemName: off ? "circle" : "checkmark.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(off ? Palette.faint : Color(hex: c.category.colorHex))
                                    .frame(width: 30, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(off ? String(localized: "Показать «\(c.category.name)»") : String(localized: "Скрыть «\(c.category.name)»"))
                            NavigationLink {
                                // «Питомцы» — свой экран: по питомцам, подкатегориям и месяцам.
                                if c.category.id == "pets", kind == .expense {
                                    PetsStatsView(from: interval)
                                } else {
                                    CategoryTxnsView(categoryID: c.category.id, interval: interval, kind: kind)
                                }
                            } label: {
                                VStack(spacing: DS.s6) {
                                    HStack(spacing: DS.s12) {
                                        CategoryIcon(symbol: c.category.symbol, color: Color(hex: c.category.colorHex), size: DS.iconM)
                                        Text(c.category.name).foregroundStyle(Palette.ink)
                                        Spacer()
                                        if let p = prev[c.category.id], p > 0 {
                                            let delta = (c.sum - p) / p
                                            if abs(delta) >= 0.05 {
                                                Text("\(delta > 0 ? "↑" : "↓")\(Int(abs(delta * 100).rounded()))%")
                                                    .font(.caption2.weight(.bold))
                                                    .foregroundStyle((delta > 0) == (kind == .expense) ? Palette.coral : Palette.income)
                                            }
                                        }
                                        Text(Money.format(c.sum, d.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink)
                                            .moneyPrivacy(store.hide)
                                        Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
                                    }
                                    GeometryReader { g in
                                        Capsule().fill(Palette.ink.opacity(0.06))
                                            .overlay(alignment: .leading) {
                                                Capsule().fill(Color(hex: c.category.colorHex)).frame(width: g.size.width * (total > 0 && !off ? c.sum / total : 0)).growIn()
                                            }
                                    }
                                    .frame(height: 5)
                                    .padding(.leading, DS.s48)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        .opacity(off ? 0.45 : 1)
                    }
                }
                Text(String(localized: "Снимите галочку, чтобы убрать категорию из кольца и итога. Нажмите на категорию — увидите все её операции."))
                    .font(.caption).foregroundStyle(Palette.faint)
            }
        }
        .card()
    }

    private func scrubTitle(_ date: Date) -> String {
        switch unit {
        case .month: return date.formatted(.dateTime.month(.wide))
        case .hour: return date.formatted(.dateTime.hour().minute())
        default: return DayFormat.dayMonth(date)
        }
    }

    // MARK: Этот месяц против прошлого

    private func cumulativeCard(_ d: AppData) -> some View {
        let pts = d.cumulative(month: anchor)
        let now = pts.filter { $0.series == "now" }, prev = pts.filter { $0.series == "prev" }
        let lastNow = now.last?.value ?? 0
        let samePrev = prev.first { $0.day == now.last?.day }?.value ?? 0
        let diff = samePrev > 0 ? (lastNow - samePrev) / samePrev : nil
        // Палец на графике показывает, сколько было потрачено к выбранному дню.
        let scrubNow = scrubDay.flatMap { day in now.last { $0.day <= day } ?? now.first }
        let scrubPrev = scrubNow.flatMap { n in prev.last { $0.day <= n.day } }
        return VStack(alignment: .leading, spacing: DS.s10) {
            CardHeader(symbol: "chart.line.uptrend.xyaxis", title: String(localized: "Этот месяц против прошлого"), tint: Palette.violet) {
                if let diff {
                    StatusPill(text: "\(diff > 0 ? "↑" : "↓") " + abs(diff).formatted(.percent.precision(.fractionLength(0))), tint: diff > 0 ? Palette.coral : Palette.income)
                }
            }
            BigAmount(value: scrubNow?.value ?? lastNow, currency: d.base, size: 40, roll: scrubNow == nil).moneyPrivacy(store.hide)
            HStack(spacing: DS.s14) {
                HStack(spacing: DS.s6) { Capsule().fill(Palette.violet).frame(width: 14, height: 3); Text(String(localized: "Этот месяц")) }
                HStack(spacing: DS.s6) {
                    HStack(spacing: 2) { ForEach(0..<3, id: \.self) { _ in Capsule().fill(Palette.ink.opacity(0.4)).frame(width: 4, height: 2) } }
                    Text(store.hide ? String(localized: "Прошлый месяц") : String(localized: "Прошлый месяц") + " " + Money.short(samePrev, d.base))
                }
            }
            .font(.caption).foregroundStyle(Palette.muted)
            Text(diff.map { $0 > 0 ? String(localized: "Тратите быстрее, чем месяц назад к этому же дню.") : String(localized: "Тратите медленнее, чем месяц назад к этому же дню.") } ?? String(localized: "Сравнение появится, когда будут траты за прошлый месяц."))
                .font(.caption).foregroundStyle(Palette.muted)
            Chart {
                ForEach(now) { p in
                    AreaMark(x: .value(String(localized: "День"), p.day), y: .value(String(localized: "Сумма"), p.value))
                        .foregroundStyle(LinearGradient(colors: [Palette.violet.opacity(0.32), Palette.violet.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                        .interpolationMethod(.monotone)
                }
                ForEach(prev) { p in
                    LineMark(x: .value(String(localized: "День"), p.day), y: .value(String(localized: "Сумма"), p.value), series: .value("s", "prev"))
                        .foregroundStyle(Palette.ink.opacity(0.4))
                        .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        .interpolationMethod(.monotone)
                }
                ForEach(now) { p in
                    LineMark(x: .value(String(localized: "День"), p.day), y: .value(String(localized: "Сумма"), p.value), series: .value("s", "now"))
                        .foregroundStyle(Palette.violet)
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.monotone)
                }
                if let last = scrubNow ?? now.last {
                    PointMark(x: .value(String(localized: "День"), last.day), y: .value(String(localized: "Сумма"), last.value))
                        .foregroundStyle(Palette.violet).symbolSize(70)
                }
                if let n = scrubNow {
                    RuleMark(x: .value(String(localized: "День"), n.day))
                        .foregroundStyle(Palette.ink.opacity(0.28))
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ScrubCallout(title: String(localized: "К \(n.day)-му числу"),
                                         value: store.hide ? "•••" : String(localized: "месяц назад \(Money.short(scrubPrev?.value ?? 0, d.base))"))
                        }
                }
            }
            .chartXSelection(value: $scrubDay)
            .haptic(.selection, trigger: scrubNow?.day)
            .chartYAxis {
                AxisMarks(position: .leading) { v in
                    AxisGridLine().foregroundStyle(Palette.ink.opacity(0.06))
                    AxisValueLabel { if let x = v.as(Double.self) { Text(store.hide ? "•" : Money.compact(x, d.base)) } }
                }
            }
            .frame(height: 170)
            .reveal(.leading)
        }
        .card(tint: Palette.violet)
    }

    // MARK: Инсайты

    private func insightsGrid(_ d: AppData) -> some View {
        let s = d.periodInsights(interval)
        let cols = [GridItem(.flexible(), spacing: DS.s10), GridItem(.flexible(), spacing: DS.s10)]
        return VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Инсайты"), systemImage: "sparkles").font(.headline).foregroundStyle(Palette.ink)
            LazyVGrid(columns: cols, spacing: DS.s10) {
                if let t = s.trend {
                    insight(String(localized: "Тренд трат"), String(localized: "к прошлому периоду"), "\(t > 0 ? "+" : "−")\(Int(abs(t * 100).rounded()))%", t > 0 ? Palette.coral : Palette.income)
                }
                insight(String(localized: "Средний день"), String(localized: "расходы в день"), Money.short(s.averageDay, d.base), Palette.ink)
                if let b = s.biggestExpense {
                    insight(String(localized: "Самая большая трата"), d.title(of: b), Money.short(d.baseAmount(b), d.base), Palette.amber, glow: Palette.amber)
                }
                if let b = s.biggestIncome {
                    insight(String(localized: "Самый большой доход"), d.title(of: b), Money.short(d.baseAmount(b), d.base), Palette.income, glow: Palette.income)
                }
                insight(String(localized: "Траты в выходные"), String(localized: "доля от всех расходов"), "\(Int((s.weekendShare * 100).rounded()))%", Palette.violet)
                insight(String(localized: "Операций"), String(localized: "за период"), "\(s.count)", Palette.ink)
                if let f = s.frequent {
                    insight(String(localized: "Самая частая категория"), f.name, "× \(s.frequentCount)", Color(hex: f.colorHex))
                }
            }
            ForEach(s.unusual) { u in
                HStack(spacing: DS.s12) {
                    CategoryIcon(symbol: u.category.symbol, color: Color(hex: u.category.colorHex), size: DS.iconML)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(String(localized: "Необычно много: \(u.category.name)")).font(.subheadline.weight(.semibold))
                        Text(String(localized: "\(Money.short(u.sum, d.base)) при обычных \(Money.short(u.usual, d.base))")).font(.caption).foregroundStyle(Palette.muted)
                            .moneyPrivacy(store.hide)
                    }
                    Spacer()
                    Text("×\(String(format: "%.1f", u.ratio).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator))")
                        .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.coral)
                }
                .padding(DS.s14)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.coral.opacity(0.1)))
            }
        }
    }

    private func insight(_ title: String, _ sub: String, _ value: String, _ tint: Color, glow: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: DS.s6) {
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(2)
            Text(sub).font(.caption).foregroundStyle(Palette.muted).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 6)
            HStack {
                Spacer()
                Text(value).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(tint)
                    .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            }
        }
        .padding(DS.s14)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface)
                .overlay(alignment: .bottom) {
                    if let glow { Ellipse().fill(glow.opacity(0.35)).frame(height: 40).blur(radius: 24).offset(y: 18) }
                }
                .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        )
    }

    // MARK: Прогноз

    private func forecastCard(_ d: AppData) -> some View {
        let f = d.forecast
        let budget = d.budget
        let over = budget.map { f.total > $0 } ?? false
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Image(systemName: "sparkles").foregroundStyle(Palette.violet)
                Text(String(localized: "Прогноз на конец месяца")).font(.headline)
            }
            Text(Money.format(f.total, d.base))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(over ? Palette.coral : Palette.ink)
                .moneyPrivacy(store.hide)
            VStack(alignment: .leading, spacing: DS.s6) {
                if let u = f.usual {
                    let diff = f.total - u
                    line(String(localized: "Обычно в месяц"), Money.format(u, d.base))
                    line(diff > 0 ? String(localized: "Больше обычного на") : String(localized: "Меньше обычного на"), Money.format(abs(diff), d.base), tint: diff > 0 ? Palette.coral : Palette.income)
                }
                if f.upcoming > 0 { line(String(localized: "Включая будущие платежи"), Money.format(f.upcoming, d.base)) }
                if let b = budget { line(over ? String(localized: "Выше бюджета на") : String(localized: "Запас до бюджета"), Money.format(abs(b - f.total), d.base), tint: over ? Palette.coral : Palette.income) }
            }
            Text(String(localized: "Это оценка, а не обещание: уже потраченное + средний темп последних 7 дней на оставшиеся дни + запланированные платежи. Разовые крупные покупки её искажают."))
                .font(.caption).foregroundStyle(Palette.faint)
            yearAhead(d, usual: f.usual ?? f.total)
        }
        .card()
    }

    /// Прогноз на 12 месяцев: обычные траты + регулярные платежи каждого месяца; и на сколько хватит денег на счетах.
    private func yearAhead(_ d: AppData, usual: Double) -> some View {
        let cal = Cal.current
        let regularMonthly = d.recurring.filter { $0.isActive && $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) * $1.perMonthRate }
        let variable = max(0, usual - regularMonthly)
        let months: [(Date, Double)] = (1...12).compactMap { i in
            guard let m = cal.date(byAdding: .month, value: i, to: Date()), let iv = cal.dateInterval(of: .month, for: m) else { return nil }
            let planned = d.upcomingPayments(until: iv.end).filter { $0.kind == .expense && iv.contains($0.nextDate) }
                .reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
            return (iv.start, variable + planned)
        }
        let total = months.reduce(0) { $0 + $1.1 }
        let mx = max(1, months.map(\.1).max() ?? 1)
        let runway = usual > 0 ? d.netWorth / usual : 0
        return VStack(alignment: .leading, spacing: DS.s8) {
            Divider().opacity(0.3)
            HStack {
                Text(String(localized: "Следующие 12 месяцев")).font(.subheadline.weight(.semibold))
                Spacer()
                Text("≈ " + Money.short(total, d.base)).font(.subheadline.weight(.bold)).moneyPrivacy(store.hide)
            }
            HStack(alignment: .bottom, spacing: DS.s6) {
                ForEach(months, id: \.0) { m in
                    VStack(spacing: DS.s4) {
                        Capsule().fill(Palette.violet.opacity(0.8)).frame(height: max(4, CGFloat(m.1 / mx) * 56))
                        Text(m.0.formatted(.dateTime.month(.narrow))).font(.system(size: DS.fixed(9))).foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 72, alignment: .bottom)
            if runway > 0 {
                line(String(localized: "Денег на счетах хватит на"), String(localized: "\(String(format: "%.1f", runway)) мес."), tint: runway >= 3 ? Palette.income : Palette.amber)
            }
        }
    }

    private func line(_ title: String, _ value: String, tint: Color = Palette.ink) -> some View {
        HStack {
            Text(title).foregroundStyle(Palette.muted)
            Spacer()
            Text(value).foregroundStyle(tint).moneyPrivacy(store.hide)
        }
        .font(.subheadline)
    }

    // MARK: Оценка

    private func scoreCard(_ d: AppData) -> some View {
        let s = d.score
        let tint = s.value >= 7 ? Palette.income : s.value >= 4 ? Palette.amber : Palette.coral
        return HStack(spacing: DS.s16) {
            ZStack {
                ProgressRing(progress: Double(s.value) / 10, lineWidth: 8, tint: tint)
                Text("\(s.value)").font(.system(.title, design: .rounded).weight(.bold))
            }
            .frame(width: 70, height: 70)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(String(localized: "Финансовое здоровье: \(s.title.lowercased())")).font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(s.tip).font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .card()
    }

    // MARK: Где тратите чаще всего

    private func topMerchants(_ d: AppData) -> some View {
        let top = Array(d.merchants(in: interval).prefix(5))
        return Group {
            if !top.isEmpty {
                VStack(alignment: .leading, spacing: DS.s12) {
                    HStack {
                        Text(String(localized: "Где тратите больше всего")).font(.headline)
                        Spacer()
                        NavigationLink(value: HubPage.merchants) {
                            Text(String(localized: "Все")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        }
                    }
                    ForEach(top) { m in
                        NavigationLink { MerchantDetailView(name: m.name) } label: {
                            HStack {
                                Image(systemName: "storefront.circle.fill").foregroundStyle(Palette.blue)
                                Text(m.name).foregroundStyle(Palette.ink)
                                Text("× \(m.count)").font(.caption).foregroundStyle(Palette.muted)
                                Spacer()
                                Text(Money.format(m.total, d.base)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .card()
            }
        }
    }

    // MARK: Потоки денег

    @ViewBuilder
    private func flowCard(_ d: AppData) -> some View {
        let f = d.moneyFlow(in: interval)
        if f.totalIn > 0 || f.totalOut > 0 {
            VStack(alignment: .leading, spacing: DS.s10) {
                Text(String(localized: "Потоки денег")).font(.headline)
                Text(f.saved >= 0
                     ? String(localized: "Из \(Money.short(f.totalIn, d.base)) дохода сбережено \(Money.short(f.saved, d.base)).")
                     : String(localized: "Расходы больше доходов на \(Money.short(-f.saved, d.base)) — разница из накоплений."))
                    .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                SankeyView(flow: f, currency: d.base, hidden: store.hide).frame(height: 260)
            }
            .card()
        }
    }
}

/// Все операции категории за период — из аналитики.
struct CategoryTxnsView: View {
    @Environment(SpendStore.self) private var store
    let categoryID: String
    let interval: DateInterval
    let kind: TxKind

    var body: some View {
        let d = store.data
        let list = d.items(in: interval, kind: kind).filter { $0.categoryID == categoryID || d.topCategory($0.categoryID)?.id == categoryID }
            .sorted { $0.date > $1.date }
        let total = list.reduce(0) { $0 + d.baseAmount($1) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                if let c = d.category(categoryID) {
                    HStack(spacing: DS.s14) {
                        CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconXL)
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(c.name).font(.title3.weight(.bold))
                            Text("\(list.count) · \(Money.format(total, d.base))").font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        }
                    }
                }
                ForEach(DayGroup.make(list)) { g in
                    VStack(alignment: .leading, spacing: DS.s12) {
                        Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                        ForEach(g.items) { t in TxnLink(id: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.blue)
        .navigationTitle(d.category(categoryID)?.name ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}

extension AnalyticsView {

    // MARK: Рекорды периода

    private func extremesCard(_ d: AppData) -> some View {
        let cal = Cal.current
        let daily = d.dailyExpenses(in: interval)
        let topDay = daily.max { $0.value < $1.value }
        var weekly: [Date: Double] = [:]
        for (day, sum) in daily { weekly[cal.dateInterval(of: .weekOfYear, for: day)?.start ?? day, default: 0] += sum }
        let topWeek = weekly.count > 1 ? weekly.max { $0.value < $1.value } : nil
        let end = min(Date(), interval.end)
        let totalDays = max(0, cal.dateComponents([.day], from: cal.startOfDay(for: interval.start), to: end).day ?? 0) + (end < interval.end ? 1 : 0)
        let quiet = max(0, totalDays - daily.filter { $0.value > 0 }.count)
        return Group {
            if kind == .expense, topDay != nil {
                VStack(alignment: .leading, spacing: DS.s10) {
                    Label(String(localized: "Рекорды"), systemImage: "trophy.fill").font(.headline)
                    if let t = topDay {
                        recordRow("flame.fill", Palette.coral, String(localized: "Самый дорогой день"), DayFormat.chip(t.key), Money.short(t.value, d.base))
                    }
                    if let w = topWeek {
                        recordRow("calendar", Palette.amber, String(localized: "Самая дорогая неделя"),
                                  "\(DayFormat.dayMonth(w.key)) – \(DayFormat.dayMonth(cal.date(byAdding: .day, value: 6, to: w.key) ?? w.key))", Money.short(w.value, d.base))
                    }
                    if totalDays > 1 {
                        recordRow("leaf.fill", Palette.income, String(localized: "Тихие дни"), String(localized: "без единой траты"), "\(quiet)")
                    }
                }
                .card()
            }
        }
    }

    private func recordRow(_ symbol: String, _ tint: Color, _ title: String, _ sub: String, _ value: String) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: symbol).foregroundStyle(tint).frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: tint))
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(sub).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(value).font(.system(.headline, design: .rounded)).moneyPrivacy(store.hide)
        }
    }

    /// Текст отчёта для «Поделиться».
    private func report(_ d: AppData) -> String {
        let label = period == .custom ? "\(DayFormat.dayMonth(interval.start)) – \(DayFormat.dayMonth(interval.end.addingTimeInterval(-1)))" : period.label(anchor)
        var lines = ["Embera · \(label)",
                     String(localized: "Расходы") + ": " + Money.format(d.spent(in: interval), d.base),
                     String(localized: "Доходы") + ": " + Money.format(d.earned(in: interval), d.base)]
        for c in d.byCategory(.expense, in: interval).prefix(6) { lines.append("• \(c.category.name): \(Money.format(c.sum, d.base))") }
        return lines.joined(separator: "\n")
    }
}
