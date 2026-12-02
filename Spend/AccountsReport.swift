import SwiftUI
import Charts

/// Аналитика: траты по счетам с мини-графиком за 6 месяцев и доля кредитных денег.
struct AccountsSpendCard: View {
    @Environment(SpendStore.self) private var store
    var interval: DateInterval

    var body: some View {
        let d = store.data
        let cal = Cal.current
        let months: [DateInterval] = (0..<6).reversed().map { i in
            Period.month.interval(containing: cal.date(byAdding: .month, value: -i, to: interval.end.addingTimeInterval(-1)) ?? Date())
        }
        let rows: [(a: Account, sum: Double, count: Int, trend: [Double])] = d.visibleAccounts.map { a in
            let mine = d.txns.filter { $0.kind == .expense && $0.accountID == a.id }
            let inPeriod = mine.filter { interval.contains($0.date) }
            return (a, inPeriod.reduce(0) { $0 + d.baseAmount($1) }, inPeriod.count,
                    months.map { m in mine.filter { m.contains($0.date) }.reduce(0) { $0 + d.baseAmount($1) } })
        }
        .filter { $0.sum > 0 || $0.trend.contains { $0 > 0 } }
        .sorted { $0.sum > $1.sum }
        let credit = rows.filter { $0.a.kind == .credit }.reduce(0) { $0 + $1.sum }
        let all = rows.reduce(0) { $0 + $1.sum }

        if !rows.isEmpty {
            VStack(alignment: .leading, spacing: DS.s14) {
                Text(String(localized: "Траты по счетам")).font(.headline)
                ForEach(rows, id: \.a.id) { r in
                    HStack(spacing: DS.s12) {
                        Image(systemName: r.a.kind.symbol).font(.subheadline)
                            .foregroundStyle(Color(hex: r.a.colorHex))
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Color(hex: r.a.colorHex).opacity(0.16)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.a.name).lineLimit(1)
                            Text(String(localized: "Операций: \(r.count)")).font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer(minLength: DS.s8)
                        Chart(Array(r.trend.enumerated()), id: \.offset) { p in
                            LineMark(x: .value("m", p.offset), y: .value("s", p.element))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(Color(hex: r.a.colorHex))
                            AreaMark(x: .value("m", p.offset), y: .value("s", p.element))
                                .interpolationMethod(.monotone)
                                .foregroundStyle(LinearGradient(colors: [Color(hex: r.a.colorHex).opacity(0.25), .clear], startPoint: .top, endPoint: .bottom))
                        }
                        .chartXAxis(.hidden).chartYAxis(.hidden)
                        .frame(width: 64, height: 28)
                        .accessibilityHidden(true)
                        Text(Money.format(r.sum, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .frame(minWidth: 70, alignment: .trailing)
                            .moneyPrivacy(store.hide)
                    }
                }
                Text(String(localized: "Линия — траты за последние 6 месяцев")).font(.caption2).foregroundStyle(Palette.faint)
                if credit > 0, all > 0 {
                    Divider().opacity(0.3)
                    // Сколько потрачено не своими деньгами.
                    let share = credit / all
                    VStack(alignment: .leading, spacing: DS.s8) {
                        GeometryReader { g in
                            HStack(spacing: 4) {
                                Capsule().fill(Palette.coral).frame(width: max(6, (g.size.width - 4) * share))
                                Capsule().fill(Palette.income.opacity(0.6))
                            }
                        }
                        .frame(height: 10)
                        HStack {
                            legend(Palette.coral, String(localized: "Кредитные · \(share.formatted(.percent.precision(.fractionLength(0))))"), Money.format(credit, d.base))
                            Spacer()
                            legend(Palette.income.opacity(0.6), String(localized: "Свои · \((1 - share).formatted(.percent.precision(.fractionLength(0))))"), Money.format(all - credit, d.base))
                        }
                    }
                }
            }
            .card(tint: Palette.blue)
        }
    }

    private func legend(_ c: Color, _ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: DS.s6) { Circle().fill(c).frame(width: 8, height: 8); Text(title).font(.caption).foregroundStyle(Palette.muted) }
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
        }
    }
}
