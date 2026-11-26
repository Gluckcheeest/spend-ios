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
    @Environment(SpendStore.self) private var store
    @State private var period: Period = .month
    @State private var anchor = Date()
    @State private var kind: TxKind = .expense
    @State private var selectedCategory: String?

    private var interval: DateInterval { period.interval(containing: anchor) }
    private var previous: DateInterval { period.interval(containing: period.shift(anchor, by: -1)) }
    private var isCurrent: Bool { interval.contains(Date()) }

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                periodBar
                trio(d)
                chartCard(d)
                donutCard(d)
                if period == .month && isCurrent { forecastCard(d) }
                scoreCard(d)
                topMerchants(d)
            }
            .padding(.horizontal, 16).padding(.bottom, 30)
            .animation(.snappy, value: period)
            .animation(.snappy, value: anchor)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .navigationTitle(String(localized: "Аналитика"))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.selection, trigger: anchor)
    }

    // MARK: Период

    private var periodBar: some View {
        VStack(spacing: 12) {
            Picker(String(localized: "Период"), selection: $period) {
                ForEach(Period.allCases) { p in Text(p.title).tag(p) }
            }
            .pickerStyle(.segmented)
            .onChange(of: period) { _, _ in anchor = Date(); selectedCategory = nil }
            HStack {
                GlassButton(symbol: "chevron.left", size: 38) { anchor = period.shift(anchor, by: -1); selectedCategory = nil }
                Spacer()
                Text(period.label(anchor)).font(.system(.headline, design: .rounded))
                Spacer()
                GlassButton(symbol: "chevron.right", size: 38) { anchor = period.shift(anchor, by: 1); selectedCategory = nil }
                    .opacity(isCurrent ? 0.3 : 1)
                    .disabled(isCurrent)
            }
        }
    }

    // MARK: Расходы · Доходы · Сбережения

    private func trio(_ d: AppData) -> some View {
        let spent = d.spent(in: interval), earned = d.earned(in: interval)
        let pSpent = d.spent(in: previous), pEarned = d.earned(in: previous)
        let saved = earned - spent, pSaved = pEarned - pSpent
        return HStack(spacing: 10) {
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
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 5) {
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
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(active ? tint.opacity(0.7) : .clear, lineWidth: 1.5))
        }
        .buttonStyle(PressStyle())
        .disabled(action == nil)
    }

    // MARK: Столбики по категориям

    private func points(_ d: AppData) -> [BarPoint] {
        let cal = Calendar.current
        let unit: Calendar.Component = period == .year ? .month : .day
        let top = d.byCategory(kind, in: interval).prefix(4).map(\.category.id)
        var dict: [String: BarPoint] = [:]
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
        let unit: Calendar.Component = period == .year ? .month : .day
        let total = pts.reduce(0) { $0 + $1.sum }
        let buckets = max(1, Set(pts.map(\.bucket)).count)
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(kind == .expense ? String(localized: "Расходы") : String(localized: "Доходы")).font(.headline)
                Spacer()
                if total > 0 {
                    Text(String(localized: "в среднем \(Money.short(total / Double(period == .year ? 12 : max(buckets, 1)), d.base)) / \(period == .year ? String(localized: "мес") : String(localized: "день"))"))
                        .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
            }
            if pts.isEmpty {
                Text(String(localized: "Нет данных за этот период")).font(.subheadline).foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, minHeight: 160)
            } else {
                Chart(pts) { p in
                    BarMark(x: .value(String(localized: "Дата"), p.bucket, unit: unit), y: .value(String(localized: "Сумма"), p.sum))
                        .foregroundStyle(by: .value(String(localized: "Категория"), p.group))
                        .cornerRadius(4)
                }
                .chartForegroundStyleScale(domain: groups, range: colors)
                .chartLegend(position: .bottom, alignment: .leading, spacing: 10)
                .chartYAxis {
                    AxisMarks(position: .leading) { v in
                        AxisGridLine().foregroundStyle(Color.white.opacity(0.06))
                        AxisValueLabel { if let x = v.as(Double.self) { Text(store.hide ? "•" : Money.compact(x, d.base)) } }
                    }
                }
                .chartXAxis {
                    if period == .year {
                        AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) }
                    } else if period == .week {
                        AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) }
                    } else {
                        AxisMarks(values: .stride(by: .day, count: 7)) { _ in AxisValueLabel(format: .dateTime.day()) }
                    }
                }
                .frame(height: 200)
            }
        }
        .card()
    }

    // MARK: Кольцо по категориям

    private func donutCard(_ d: AppData) -> some View {
        let cats = d.byCategory(kind, in: interval)
        let total = cats.reduce(0) { $0 + $1.sum }
        let prev = Dictionary(uniqueKeysWithValues: d.byCategory(kind, in: previous).map { ($0.category.id, $0.sum) })
        let selected = cats.first { $0.category.id == selectedCategory }
        return VStack(alignment: .leading, spacing: 14) {
            Text(String(localized: "По категориям")).font(.headline)
            if cats.isEmpty {
                Text(String(localized: "Пока пусто")).font(.subheadline).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, minHeight: 80)
            } else {
                ZStack {
                    Chart(cats) { c in
                        SectorMark(angle: .value(String(localized: "Сумма"), c.sum), innerRadius: .ratio(0.68), angularInset: 2)
                            .cornerRadius(5)
                            .foregroundStyle(Color(hex: c.category.colorHex))
                            .opacity(selectedCategory == nil || selectedCategory == c.category.id ? 1 : 0.3)
                    }
                    .frame(height: 220)
                    VStack(spacing: 2) {
                        Text(selected?.category.name ?? String(localized: "Всего")).font(.caption).foregroundStyle(Palette.muted)
                        Text(Money.format(selected?.sum ?? total, d.base))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .contentTransition(.numericText())
                            .moneyPrivacy(store.hide)
                        if let s = selected, total > 0 {
                            Text("\(Int((s.sum / total * 100).rounded()))%").font(.caption.weight(.semibold)).foregroundStyle(Color(hex: s.category.colorHex))
                        }
                    }
                }
                VStack(spacing: 12) {
                    ForEach(cats) { c in
                        Button {
                            withAnimation(.snappy) { selectedCategory = selectedCategory == c.category.id ? nil : c.category.id }
                        } label: {
                            VStack(spacing: 6) {
                                HStack(spacing: 12) {
                                    CategoryIcon(symbol: c.category.symbol, color: Color(hex: c.category.colorHex), size: 36)
                                    Text(c.category.name).foregroundStyle(.white)
                                    Spacer()
                                    if let p = prev[c.category.id], p > 0 {
                                        let delta = (c.sum - p) / p
                                        if abs(delta) >= 0.05 {
                                            Text("\(delta > 0 ? "↑" : "↓")\(Int(abs(delta * 100).rounded()))%")
                                                .font(.caption2.weight(.bold))
                                                .foregroundStyle((delta > 0) == (kind == .expense) ? Palette.coral : Palette.income)
                                        }
                                    }
                                    Text(Money.format(c.sum, d.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(.white)
                                        .moneyPrivacy(store.hide)
                                }
                                GeometryReader { g in
                                    Capsule().fill(Color.white.opacity(0.06))
                                        .overlay(alignment: .leading) {
                                            Capsule().fill(Color(hex: c.category.colorHex)).frame(width: g.size.width * (total > 0 ? c.sum / total : 0))
                                        }
                                }
                                .frame(height: 5)
                                .padding(.leading, 48)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .card()
    }

    // MARK: Прогноз

    private func forecastCard(_ d: AppData) -> some View {
        let f = d.forecast
        let budget = d.budget
        let over = budget.map { f.total > $0 } ?? false
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "sparkles").foregroundStyle(Palette.violet)
                Text(String(localized: "Прогноз на конец месяца")).font(.headline)
            }
            Text(Money.format(f.total, d.base))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(over ? Palette.coral : .white)
                .moneyPrivacy(store.hide)
            VStack(alignment: .leading, spacing: 6) {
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
        }
        .card()
    }

    private func line(_ title: String, _ value: String, tint: Color = .white) -> some View {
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
        return HStack(spacing: 16) {
            ZStack {
                ProgressRing(progress: Double(s.value) / 10, lineWidth: 8, tint: tint)
                Text("\(s.value)").font(.system(.title, design: .rounded).weight(.bold))
            }
            .frame(width: 70, height: 70)
            VStack(alignment: .leading, spacing: 4) {
                Text(String(localized: "Финансовое здоровье: \(s.title.lowercased())")).font(.headline)
                Text(s.tip).font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .card()
    }

    // MARK: Где тратите чаще всего

    private func topMerchants(_ d: AppData) -> some View {
        let list = d.items(in: interval, kind: .expense).filter { !$0.merchant.isEmpty }
        let grouped = Dictionary(grouping: list) { $0.merchant.lowercased() }
            .map { MerchantSum(name: $0.value.first?.merchant ?? $0.key, count: $0.value.count, sum: $0.value.reduce(0) { $0 + d.baseAmount($1) }) }
            .sorted { $0.sum > $1.sum }
            .prefix(5)
        return Group {
            if !grouped.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text(String(localized: "Где тратите больше всего")).font(.headline)
                    ForEach(Array(grouped)) { m in
                        HStack {
                            Image(systemName: "mappin.circle.fill").foregroundStyle(Palette.blue)
                            Text(m.name)
                            Text("× \(m.count)").font(.caption).foregroundStyle(Palette.muted)
                            Spacer()
                            Text(Money.format(m.sum, d.base)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                        }
                    }
                }
                .card()
            }
        }
    }
}

struct MerchantSum: Identifiable {
    var name: String
    var count: Int
    var sum: Double
    var id: String { name }
}
