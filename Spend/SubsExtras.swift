import SwiftUI
import Charts

// MARK: - Тип подписки: пробная / разовая / годовая

extension RecurringPayment {
    /// Короткая пометка вида оплаты для строки списка; nil — обычная помесячная.
    var typeBadge: (String, Color)? {
        if let t = trialEnds, t > Date() { return (String(localized: "Пробная"), Palette.amber) }
        if oneTime == true { return (String(localized: "Разовая"), Palette.sky) }
        if (everyUnit == "year" && (everyN ?? 0) > 0) || (everyN == nil && interval == .yearly) { return (String(localized: "Годовая"), Palette.violet) }
        return nil
    }
}

extension AppData {
    /// С какого дня идёт подписка: дата начала или первая записанная оплата.
    func subscriptionSince(_ r: RecurringPayment) -> Date? {
        if let s = r.startDate, s < Date() { return s }
        return txns.filter { $0.source == .recurring && $0.note == r.name }.map(\.date).min()
    }

    /// Списания по месяцам года в основной валюте (12 значений).
    func subscriptionMonths(year: Int, list: String?) -> [(Date, Double)] {
        let cal = Cal.current
        return (1...12).compactMap { m in
            guard let s = cal.date(from: DateComponents(year: year, month: m, day: 1)),
                  let e = cal.date(byAdding: .month, value: 1, to: s) else { return nil }
            return (s, subscriptionTotal(in: DateInterval(start: s, end: e), list: list))
        }
    }
}

/// «Платите уже 1 год 3 мес.»
func subsDuration(since: Date) -> String {
    let c = Cal.current.dateComponents([.year, .month], from: since, to: Date())
    let y = c.year ?? 0, m = c.month ?? 0
    var parts: [String] = []
    if y > 0 { parts.append(String(localized: "\(y) г.")) }
    if m > 0 || y == 0 { parts.append(String(localized: "\(max(m, y == 0 ? 1 : 0)) мес.")) }
    return parts.joined(separator: " ")
}

struct SubTypeBadge: View {
    var text: String
    var tint: Color
    var body: some View {
        Text(text).font(.caption2.weight(.semibold)).foregroundStyle(tint)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(tint.opacity(0.14)))
            .lineLimit(1).fixedSize()
    }
}

// MARK: - Пузыри: подписка — круг размером с цену в месяц

struct SubsBubbles: View {
    @Environment(SpendStore.self) private var store
    var items: [RecurringPayment]
    var onTap: (RecurringPayment) -> Void
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Bubble: Identifiable {
        var id: UUID { r.id }
        var r: RecurringPayment
        var value: Double
        var radius: CGFloat
        var center: CGPoint
    }

    var body: some View {
        let d = store.data
        let values = items.map { ($0, d.convert($0.perMonth, from: $0.currency, to: d.base)) }.filter { $0.1 > 0 }
            .sorted { $0.1 > $1.1 }
        let total = values.reduce(0) { $0 + $1.1 }
        GeometryReader { g in
            let bubbles = pack(values, in: g.size)
            ZStack {
                ForEach(Array(bubbles.enumerated()), id: \.element.id) { i, b in
                    Button { onTap(b.r) } label: { bubble(b, share: b.value / max(total, 1), base: d.base) }
                        .buttonStyle(PressStyle())
                        .position(b.center)
                        .scaleEffect(shown || reduceMotion ? 1 : 0.2)
                        .opacity(shown || reduceMotion ? 1 : 0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.35).delay(Double(i) * 0.04), value: shown)
                }
            }
        }
        .frame(height: 360)
        .onAppear { shown = true }
        .accessibilityElement(children: .contain)
    }

    private func bubble(_ b: Bubble, share: Double, base: String) -> some View {
        let tint = Color(hex: b.r.colorHex)
        return ZStack {
            Circle().fill(tint.opacity(0.18))
            Circle().strokeBorder(tint.opacity(0.45), lineWidth: 1)
            VStack(spacing: 2) {
                if b.radius > 26 { SubIcon(b.r, size: min(44, b.radius * 0.7)) }
                if b.radius > 44 {
                    Text(Money.short(b.value, base)).font(.system(.caption, design: .rounded).weight(.bold)).monospacedDigit()
                        .foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                }
                if b.radius > 58 {
                    Text("\(Int((share * 100).rounded()))%").font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                }
            }
            if b.radius <= 26 { SubIcon(b.r, size: b.radius * 1.3) }
        }
        .frame(width: b.radius * 2, height: b.radius * 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(b.r.name), \(Money.format(b.value, base))"))
    }

    /// Плотная укладка: самый дорогой в центре, остальные — по спирали в ближайшее свободное место.
    private func pack(_ values: [(RecurringPayment, Double)], in size: CGSize) -> [Bubble] {
        guard let maxV = values.first?.1, maxV > 0, size.width > 0 else { return [] }
        let area = size.width * size.height * 0.55
        let sum = values.reduce(0) { $0 + $1.1 }
        // Площадь круга пропорциональна цене; общий масштаб — чтобы все влезли.
        let k = sqrt(area / (.pi * sum))
        var placed: [Bubble] = []
        let mid = CGPoint(x: size.width / 2, y: size.height / 2)
        for (r, v) in values {
            let rad = max(16, min(size.width * 0.3, k * sqrt(v)))
            var best = mid
            if !placed.isEmpty {
                var a = 0.0, dist = 0.0
                search: while dist < max(size.width, size.height) {
                    let p = CGPoint(x: mid.x + cos(a) * dist, y: mid.y + sin(a) * dist * 0.85)
                    let inside = p.x - rad >= 0 && p.x + rad <= size.width && p.y - rad >= 0 && p.y + rad <= size.height
                    if inside && placed.allSatisfy({ hypot($0.center.x - p.x, $0.center.y - p.y) >= $0.radius + rad + 4 }) {
                        best = p; break search
                    }
                    a += 0.35; dist += 0.9
                }
            }
            placed.append(Bubble(r: r, value: v, radius: rad, center: best))
        }
        return placed
    }
}

// MARK: - По месяцам года: где пик

struct SubsMonthsChart: View {
    @Environment(SpendStore.self) private var store
    var year: Int
    @State private var sel: Date?

    var body: some View {
        let d = store.data
        let months = d.subscriptionMonths(year: year, list: nil)
        let peaks = Set(months.filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }.prefix(2).map(\.0))
        let cal = Cal.current
        let picked = sel.flatMap { s in months.first { cal.isDate($0.0, equalTo: s, toGranularity: .month) } }
        VStack(alignment: .leading, spacing: DS.s10) {
            CardHeader(symbol: "chart.bar.fill", title: String(localized: "По месяцам"), tint: Palette.indigo) { EmptyView() }
            Chart {
                ForEach(months, id: \.0) { m in
                    BarMark(x: .value("m", m.0, unit: .month), y: .value("v", m.1))
                        .cornerRadius(4)
                        .foregroundStyle(peaks.contains(m.0) ? Palette.coral : Palette.ink.opacity(0.25))
                }
                if let picked {
                    RuleMark(x: .value("m", picked.0, unit: .month)).foregroundStyle(Palette.muted.opacity(0.5)).lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, overflowResolution: .init(x: .fit, y: .disabled)) {
                            ScrubCallout(title: picked.0.formatted(.dateTime.month(.wide)), value: Money.format(picked.1, d.base))
                        }
                }
            }
            .chartXSelection(value: $sel)
            .chartYAxis(.hidden)
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) } }
            .frame(height: 140)
            .moneyPrivacy(store.hide)
            .sensoryFeedback(.selection, trigger: picked?.0)
            if !peaks.isEmpty {
                let names = months.filter { peaks.contains($0.0) }.map { $0.0.formatted(.dateTime.month(.wide)) }.joined(separator: ", ")
                Text(String(localized: "Дороже всего: \(names). В эти месяцы приходят годовые и редкие платежи."))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
        }
        .card(padding: 16, radius: 24)
    }
}

// MARK: - PDF по списку подписок (например, «Работа» — для бухгалтера)

enum SubsReport {
    static func pdf(_ d: AppData, list: String?, year: Int) -> URL? {
        let cal = Cal.current
        guard let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = cal.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return nil }
        let range = DateInterval(start: start, end: end)
        let items = d.subscriptionItems(list: list)
            .map { r in (r, Double(d.occurrences(r, in: range).count) * d.convert(r.amount, from: r.currency, to: d.base)) }
            .filter { $0.1 > 0 }.sorted { $0.1 > $1.1 }
        let name = (list ?? String(localized: "Все подписки")) + " \(year)"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-") + ".pdf")
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let title: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 22, weight: .bold)]
        let small: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 11), .foregroundColor: UIColor.gray]
        let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12)]
        let bold: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 12, weight: .semibold)]
        do {
            try UIGraphicsPDFRenderer(bounds: page).writePDF(to: url) { ctx in
                ctx.beginPage()
                var y: CGFloat = 40
                (name as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: title); y += 32
                (String(localized: "Подписки и регулярные платежи · в \(d.base)") as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: small); y += 28
                func right(_ s: String, _ a: [NSAttributedString.Key: Any]) {
                    let w = (s as NSString).size(withAttributes: a).width
                    (s as NSString).draw(at: CGPoint(x: page.width - 40 - w, y: y), withAttributes: a)
                }
                for (r, v) in items {
                    if y > page.height - 70 { ctx.beginPage(); y = 40 }
                    (String(r.name.prefix(40)) as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: bold)
                    ((r.oneTime == true ? String(localized: "Один раз") : r.scheduleTitle) + " · " + Money.format(r.amount, r.currency) as NSString)
                        .draw(at: CGPoint(x: 260, y: y), withAttributes: small)
                    right(Money.format(v, d.base), body)
                    y += 20
                }
                y += 10
                if y > page.height - 260 { ctx.beginPage(); y = 40 }
                let total = items.reduce(0) { $0 + $1.1 }
                (String(localized: "Итого за год") as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: bold)
                right(Money.format(total, d.base), bold); y += 30
                (String(localized: "По месяцам") as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: bold); y += 20
                for (m, v) in d.subscriptionMonths(year: year, list: list) {
                    if y > page.height - 50 { ctx.beginPage(); y = 40 }
                    (m.formatted(.dateTime.month(.wide)) as NSString).draw(at: CGPoint(x: 40, y: y), withAttributes: body)
                    right(Money.format(v, d.base), body); y += 17
                }
            }
            return url
        } catch { return nil }
    }
}

// MARK: - Поделиться хотелками: открытка со стикерами и текст со ссылками

enum WishShare {
    @MainActor static func items(_ wishes: [Wish], title: String, data d: AppData) -> [Any] {
        var text = title + "\n"
        for w in wishes {
            text += "\n• " + w.name + " — " + Money.format(w.price, w.currency)
            if !w.link.isEmpty { text += "\n  " + w.link }
        }
        let card = WishShareCard(wishes: Array(wishes.prefix(6)), title: title, more: max(0, wishes.count - 6))
        let r = ImageRenderer(content: card)
        r.scale = 3
        var out: [Any] = []
        if let img = r.uiImage { out.append(img) }
        out.append(text)
        return out
    }
}

private struct WishShareCard: View {
    var wishes: [Wish]
    var title: String
    var more: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title).font(.system(size: 24, weight: .bold, design: .rounded)).foregroundStyle(.white)
            LazyVGrid(columns: [GridItem(.fixed(150), spacing: 12), GridItem(.fixed(150), spacing: 12)], spacing: 12) {
                ForEach(wishes) { w in
                    VStack(alignment: .leading, spacing: 6) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.white.opacity(0.06))
                            if let img = WishImages.image(w.image) {
                                Image(uiImage: img).resizable().scaledToFit().padding(10)
                                    .rotationEffect(.degrees(WishImages.tilt(w.id)))
                            } else {
                                Image(systemName: "gift.fill").font(.system(size: 34)).foregroundStyle(Color(hex: 0xF472B6))
                            }
                        }
                        .frame(height: 120)
                        Text(w.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(.white).lineLimit(2)
                        Text(Money.format(w.price, w.currency)).font(.system(size: 14, weight: .bold, design: .rounded)).foregroundStyle(.white.opacity(0.7))
                    }
                }
            }
            if more > 0 { Text(String(localized: "и ещё \(more)")).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.6)) }
            Text("Embera").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.4))
        }
        .padding(22)
        .frame(width: 356, alignment: .leading)
        .background(
            ZStack {
                Color(hex: 0x111114)
                RadialGradient(colors: [Color(hex: 0xF472B6).opacity(0.35), .clear], center: .bottom, startRadius: 10, endRadius: 320)
            }
        )
    }
}
