import SwiftUI
import Charts

// MARK: - Данные: товар и его цены по магазинам

struct PriceItem: Identifiable {
    var id: String { key }
    let key: String
    let name: String
    /// Все цены в основной валюте, от старых к новым.
    let points: [(date: Date, price: Double, merchant: String)]

    var last: Double { points.last?.price ?? 0 }
    var lastMerchant: String { points.last?.merchant ?? "" }

    /// Изменение за 3 месяца: последняя цена против первой в окне (или самой первой).
    var change: Double? {
        let from = Cal.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
        let window = points.filter { $0.date >= from }
        let base = (window.count >= 2 ? window.first : points.count >= 2 ? points.first : nil)?.price
        guard let b = base, b > 0, points.count >= 2 else { return nil }
        return (last - b) / b
    }

    /// Последняя цена в каждом магазине — дешёвые первыми.
    var byMerchant: [(merchant: String, price: Double, date: Date)] {
        var seen: [String: (Double, Date)] = [:]
        for p in points { seen[p.merchant.isEmpty ? "—" : p.merchant] = (p.price, p.date) }
        return seen.map { ($0.key, $0.value.0, $0.value.1) }.sorted { $0.price < $1.price }
    }
}

extension AppData {
    var priceItems: [PriceItem] {
        Dictionary(grouping: prices, by: \.key).map { key, list in
            let sorted = list.sorted { $0.date < $1.date }
            return PriceItem(key: key, name: sorted.last?.name ?? key,
                             points: sorted.map { ($0.date, convert($0.price, from: $0.currency, to: base), $0.merchant) })
        }
        .sorted { ($0.points.last?.date ?? .distantPast) > ($1.points.last?.date ?? .distantPast) }
    }

    /// Личная инфляция: среднее изменение цен товаров, которые вы покупаете повторно.
    var personalInflation: Double? {
        let ch = priceItems.compactMap(\.change)
        return ch.count >= 3 ? ch.reduce(0, +) / Double(ch.count) : nil
    }
}

// MARK: - Раздел

struct PricesView: View {
    @Environment(SpendStore.self) private var store
    @State private var query = ""
    @State private var filter = 0
    @State private var open: PriceItem?

    var body: some View {
        let d = store.data
        let all = d.priceItems
        let shown = all.filter { i in
            (query.isEmpty || i.name.localizedCaseInsensitiveContains(query)) &&
            (filter == 0 || (filter == 1 ? (i.change ?? 0) > 0.005 : (i.change ?? 0) < -0.005))
        }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if all.isEmpty {
                    EmptyState(symbol: "tag", title: String(localized: "Цены товаров"),
                               subtitle: String(localized: "Сканируйте чеки — Embera запомнит цену каждой позиции, покажет, что дорожает, и где то же самое дешевле."))
                } else {
                    hero(d, all)
                    Segments(selection: $filter.animation(.snappy), items: [(0, String(localized: "Все")), (1, String(localized: "Дорожает")), (2, String(localized: "Дешевеет"))])
                    LazyVStack(spacing: 0) {
                        ForEach(shown) { i in
                            Button { open = i } label: { PriceRow(item: i, currency: d.base) }
                                .buttonStyle(.plain)
                            if i.id != shown.last?.id { Divider().opacity(0.3).padding(.leading, DS.s4) }
                        }
                    }
                    .card(padding: 16, radius: 24)
                    if shown.isEmpty {
                        Text(String(localized: "Ничего не нашли")).font(.subheadline).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s24)
        }
        .searchable(text: $query, prompt: Text(String(localized: "Найти товар")))
        .backdrop(Palette.amber)
        .navigationTitle(String(localized: "Цены товаров"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $open) { i in PriceDetailSheet(item: i, currency: d.base) }
        .task {
            #if DEBUG
            if DebugFlags.args.contains("-prices-detail") {
                try? await Task.sleep(for: .milliseconds(700))
                open = all.max { abs($0.change ?? 0) < abs($1.change ?? 0) }
            }
            #endif
        }
    }

    private func hero(_ d: AppData, _ all: [PriceItem]) -> some View {
        let up = all.filter { ($0.change ?? 0) > 0.005 }.max { ($0.change ?? 0) < ($1.change ?? 0) }
        let down = all.filter { ($0.change ?? 0) < -0.005 }.min { ($0.change ?? 0) < ($1.change ?? 0) }
        return VStack(alignment: .leading, spacing: DS.s12) {
            if let inf = d.personalInflation {
                Text(String(localized: "Ваша корзина за 3 месяца")).font(.subheadline).foregroundStyle(Palette.muted)
                Text(pct(inf))
                    .font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(inf > 0 ? Palette.coral : Palette.income)
                Text(String(localized: "Личная инфляция: насколько изменились цены именно того, что вы покупаете."))
                    .font(.caption).foregroundStyle(Palette.muted)
            } else {
                Text(String(localized: "Товаров: \(all.count)")).font(.title2.weight(.bold))
                Text(String(localized: "Личная инфляция появится, когда одни и те же товары встретятся в нескольких чеках."))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            HStack(spacing: DS.s12) {
                if let up { mover(String(localized: "Сильнее всего подорожало"), up, Palette.coral) }
                if let down { mover(String(localized: "Подешевело"), down, Palette.income) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: Palette.coral)
    }

    private func mover(_ title: String, _ i: PriceItem, _ tint: Color) -> some View {
        Button { open = i } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
                Text(i.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(pct(i.change ?? 0)).font(.subheadline.weight(.bold)).monospacedDigit().foregroundStyle(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.s12)
            .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(tint.opacity(0.1)))
        }
        .buttonStyle(PressStyle())
    }
}

func pct(_ v: Double) -> String {
    (v > 0 ? "+" : "") + v.formatted(.percent.precision(.fractionLength(0...1)))
}

struct PriceRow: View {
    var item: PriceItem
    var currency: String

    var body: some View {
        HStack(spacing: DS.s12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).font(.body.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                Text([item.lastMerchant, DayFormat.dayMonth(item.points.last?.date ?? Date())].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
            }
            Spacer(minLength: DS.s8)
            if item.points.count >= 2 {
                Chart(Array(item.points.enumerated()), id: \.offset) { p in
                    LineMark(x: .value("i", p.offset), y: .value("p", p.element.price))
                        .interpolationMethod(.monotone)
                        .foregroundStyle((item.change ?? 0) > 0 ? Palette.coral : Palette.income)
                }
                .chartXAxis(.hidden).chartYAxis(.hidden)
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(width: 54, height: 24)
                .accessibilityHidden(true)
            }
            VStack(alignment: .trailing, spacing: 2) {
                Text(Money.format(item.last, currency)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink)
                if let c = item.change, abs(c) > 0.005 {
                    Text(pct(c)).font(.caption.weight(.semibold)).monospacedDigit()
                        .foregroundStyle(c > 0 ? Palette.coral : Palette.income)
                }
            }
        }
        .padding(.vertical, DS.s10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Товар подробно

struct PriceDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    var item: PriceItem
    var currency: String
    @State private var scrub: Date?

    var body: some View {
        let shops = item.byMerchant
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    VStack(alignment: .leading, spacing: DS.s4) {
                        BigAmount(value: item.last, currency: currency, size: 44)
                        HStack(spacing: DS.s8) {
                            Text(item.lastMerchant).foregroundStyle(Palette.muted)
                            if let c = item.change, abs(c) > 0.005 {
                                Text(String(localized: "\(pct(c)) за 3 месяца")).font(.subheadline.weight(.semibold))
                                    .foregroundStyle(c > 0 ? Palette.coral : Palette.income)
                            }
                        }
                    }
                    if item.points.count >= 2 {
                        let hit = scrub.flatMap { at in item.points.min { abs($0.date.timeIntervalSince(at)) < abs($1.date.timeIntervalSince(at)) } }
                        Chart {
                            ForEach(Array(item.points.enumerated()), id: \.offset) { p in
                                LineMark(x: .value(String(localized: "Дата"), p.element.date), y: .value(String(localized: "Цена"), p.element.price))
                                    .foregroundStyle(by: .value(String(localized: "Магазин"), p.element.merchant))
                                    .interpolationMethod(.monotone)
                                PointMark(x: .value(String(localized: "Дата"), p.element.date), y: .value(String(localized: "Цена"), p.element.price))
                                    .foregroundStyle(by: .value(String(localized: "Магазин"), p.element.merchant))
                                    .symbolSize(30)
                            }
                            if let hit {
                                RuleMark(x: .value(String(localized: "Дата"), hit.date)).foregroundStyle(Palette.ink.opacity(0.28)).lineStyle(StrokeStyle(lineWidth: 1))
                                    .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                        ScrubCallout(title: [hit.merchant, DayFormat.dayMonth(hit.date)].filter { !$0.isEmpty }.joined(separator: " · "), value: Money.format(hit.price, currency))
                                    }
                            }
                        }
                        .chartXSelection(value: $scrub)
                        .haptic(.selection, trigger: hit?.date)
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 200)
                        .card()
                    }
                    if shops.count >= 2, let cheap = shops.first, let dear = shops.last, dear.price > cheap.price {
                        // Главное, ради чего этот экран: где брать.
                        HStack(alignment: .top, spacing: DS.s12) {
                            Image(systemName: "lightbulb.fill").foregroundStyle(Palette.amber)
                            Text(String(localized: "В «\(cheap.merchant)» дешевле на \(Money.format(dear.price - cheap.price, currency)), чем в «\(dear.merchant)»."))
                                .font(.subheadline)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card()
                    }
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(String(localized: "Где дешевле")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                        ForEach(Array(shops.enumerated()), id: \.offset) { n, s in
                            HStack {
                                Text("\(n + 1)").font(.caption.weight(.bold)).foregroundStyle(Palette.muted).frame(width: 18)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(s.merchant)
                                    Text(DayFormat.dayMonth(s.date)).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(Money.format(s.price, currency)).monospacedDigit()
                                    .foregroundStyle(n == 0 && shops.count > 1 ? Palette.income : Palette.ink)
                            }
                        }
                    }
                    .card()
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(String(localized: "Все цены")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                        ForEach(Array(item.points.reversed().enumerated()), id: \.offset) { _, p in
                            HStack {
                                Text(DayFormat.dayMonth(p.date)).foregroundStyle(Palette.muted)
                                Text(p.merchant).lineLimit(1)
                                Spacer()
                                Text(Money.format(p.price, currency)).monospacedDigit()
                            }
                            .font(.subheadline)
                        }
                    }
                    .card()
                }
                .padding(DS.s16)
            }
            .backdrop(Palette.coral)
            .navigationTitle(item.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text(String(localized: "Закрыть"))) }
                }
            }
        }
    }
}
