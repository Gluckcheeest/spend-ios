import Charts
import MapKit
import CoreImage
import SwiftUI
import UIKit

// MARK: - Своё фото на фоне главной

enum BackgroundPhoto {
    static var url: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroup)?.appendingPathComponent("home-bg.jpg")
    }
    static var exists: Bool { url.map { FileManager.default.fileExists(atPath: $0.path) } ?? false }
    static var image: UIImage? { url.flatMap { UIImage(contentsOfFile: $0.path) } }

    /// Уменьшаем до ширины экрана, чтобы не держать в памяти 12 Мп.
    static func save(_ data: Data) -> Bool {
        guard let url, let img = UIImage(data: data) else { return false }
        let maxSide: CGFloat = 1400
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let out = UIGraphicsImageRenderer(size: size).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpg = out.jpegData(compressionQuality: 0.82) else { return false }
        return (try? jpg.write(to: url, options: .atomic)) != nil
    }
}

/// Мягкий градиент поверх фона главной.
struct BackgroundGradient: View {
    var style: Int

    var body: some View {
        let colors: [UInt32] = switch style {
        case 1: [0xD6A36A, 0x8B5E34]
        case 2: [0x22D3EE, 0x1E3A8A]
        case 3: [0x4ADE80, 0x14532D]
        case 4: [0xFB7185, 0x7C2D12]
        default: []
        }
        if colors.isEmpty {
            Color.clear
        } else {
            LinearGradient(colors: [Color(hex: colors[0]).opacity(0.34), Color(hex: colors[1]).opacity(0.18), .clear],
                           startPoint: .top, endPoint: .center)
        }
    }
}

/// Свечение за главной суммой.
struct HeroGlow: View {
    var style: Int
    var tint: Color
    /// Пульсирует при перерасходе.
    var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if pulse && !reduceMotion {
            glow.phaseAnimator([0.55, 1.0]) { v, o in v.opacity(o).scaleEffect(0.94 + o * 0.08) } animation: { _ in .easeInOut(duration: 1.1) }
        } else {
            glow
        }
    }

    @ViewBuilder private var glow: some View {
        switch style {
        case 1:
            LinearGradient(colors: [tint.opacity(0.45), .clear, tint.opacity(0.2)], startPoint: .topLeading, endPoint: .bottomTrailing)
                .blur(radius: 50)
                .frame(width: 300, height: 260)
        case 2:
            RadialGradient(colors: [tint.opacity(0.42), tint.opacity(0.08), .clear], center: .center, startRadius: 10, endRadius: 170)
                .frame(width: 340, height: 300)
        default:
            Circle().fill(tint.opacity(0.18)).frame(width: 220, height: 220).blur(radius: 60)
        }
    }
}

// MARK: - Доступный баланс

extension AppData {
    /// Деньги на счетах капитала минус отложенное.
    var availableBalance: Double {
        accounts.filter { !$0.excludeFromNetWorth && $0.kind != .credit }.reduce(0) { sum, a in
            sum + convert(balance(of: a) - (a.reserved ?? 0), from: a.currency, to: base)
        }
    }
}

// MARK: - Балл 0–100

struct ScoreArea: Identifiable {
    var id: String
    var title: String
    var symbol: String
    var value: String?
    var text: String
    var hint: String?
    var progress: Double?
}

struct ScoreDetail {
    var value: Int
    var title: String
    var next: String
    var areas: [ScoreArea]
    /// Область, которая сейчас сильнее всего тянет балл вниз (или ещё не настроена).
    var leverID: String? = nil
}

extension AppData {
    var scoreDetail: ScoreDetail {
        // Сбережения и бюджет — по трём завершённым месяцам: сегодняшние траты на них не влияют.
        let months: [DateInterval] = (1...3).map { Period.month.interval(containing: Period.month.shift(Date(), by: -$0)) }
        let inc = months.reduce(0) { $0 + earned(in: $1) }
        let out = months.reduce(0) { $0 + spent(in: $1) }
        var areas: [ScoreArea] = []
        var scores: [(String, Double)] = []

        if inc > 0 {
            let rate = max(0, (inc - out) / inc)
            let sc = min(1, rate / 0.2)
            let pct = "\(Int((rate * 100).rounded()))%"
            scores.append(("savings", sc))
            areas.append(ScoreArea(id: "savings", title: String(localized: "Остаётся"), symbol: "arrow.down.circle.fill", value: pct,
                                   text: String(localized: "За 3 месяца у вас осталось \(pct) от поступлений."),
                                   hint: String(localized: "Ориентир — пятая часть дохода."), progress: sc))
        } else {
            areas.append(ScoreArea(id: "savings", title: String(localized: "Остаётся"), symbol: "arrow.down.circle.fill",
                                   text: String(localized: "Нет доходов — не с чем сравнить траты."), progress: nil))
        }

        if let b = settings.monthlyBudget, b > 0 {
            let used = months.filter { spent(in: $0) > 0 }
            let ok = used.filter { spent(in: $0) <= b }.count
            if used.isEmpty {
                areas.append(ScoreArea(id: "budget", title: String(localized: "Бюджет"), symbol: "chart.pie.fill",
                                       text: String(localized: "Ждём первый полный месяц."), progress: nil))
            } else {
                let sc = Double(ok) / Double(used.count)
                scores.append(("budget", sc))
                areas.append(ScoreArea(id: "budget", title: String(localized: "Бюджет"), symbol: "chart.pie.fill", value: "\(ok)/\(used.count)",
                                       text: String(localized: "Без перерасхода: \(ok) мес. из \(used.count)."), hint: nil, progress: sc))
            }
        } else {
            areas.append(ScoreArea(id: "budget", title: String(localized: "Бюджет"), symbol: "chart.pie.fill",
                                   text: String(localized: "Бюджет на месяц не задан."), progress: nil))
        }

        let open = goals.filter { $0.target > 0 }
        if open.isEmpty {
            areas.append(ScoreArea(id: "goals", title: String(localized: "Цели"), symbol: "target",
                                   text: String(localized: "Целей пока нет."), progress: nil))
        } else {
            let sc = open.reduce(0) { $0 + $1.progress } / Double(open.count)
            scores.append(("goals", sc))
            areas.append(ScoreArea(id: "goals", title: String(localized: "Цели"), symbol: "target", value: "\(Int((sc * 100).rounded()))%",
                                   text: String(localized: "Цели собраны в среднем на \(DebtHero.pct(sc))."), hint: nil, progress: sc))
        }

        let usual = out / 3
        if usual > 0 {
            let m = max(0, netWorth) / usual
            let sc = min(1, m / 3)
            scores.append(("reserve", sc))
            let mText = String(format: "%.1f", m)
            areas.append(ScoreArea(id: "reserve", title: String(localized: "Запас"), symbol: "shield.lefthalf.filled", value: String(localized: "\(mText) мес."),
                                   text: String(localized: "Деньги на счетах — это \(mText) мес. привычной жизни."),
                                   hint: String(localized: "Ориентир — 3 месяца, спокойно — 6."), progress: sc))
        } else {
            areas.append(ScoreArea(id: "reserve", title: String(localized: "Запас"), symbol: "shield.lefthalf.filled",
                                   text: String(localized: "Посчитаем после месяца с тратами."), progress: nil))
        }

        let value = scores.isEmpty ? 0 : Int((scores.reduce(0) { $0 + $1.1 } / Double(scores.count) * 100).rounded())
        let title = scores.isEmpty ? String(localized: "Нужно больше данных") : value >= 80 ? String(localized: "Крепко") : value >= 60 ? String(localized: "Уверенно") : value >= 40 ? String(localized: "Средне") : String(localized: "Шатко")
        // Рычаг: сначала ненастроенная область, иначе самая слабая. Похвала — только когда все четыре на максимуме.
        let unscored = areas.first { $0.progress == nil }?.id
        let weakest = scores.filter { $0.1 < 0.999 }.min { $0.1 < $1.1 }?.0
        let lever = unscored ?? weakest
        let next: String
        switch (lever, unscored != nil) {
        case ("budget", true): next = String(localized: "Задайте бюджет на месяц — появится ещё одна опора.")
        case ("goals", true): next = String(localized: "Заведите цель, даже небольшую.")
        case ("savings", true): next = String(localized: "Добавьте доходы, чтобы видеть, сколько остаётся.")
        case ("reserve", true): next = String(localized: "Записывайте траты месяц — и посчитаем запас.")
        case ("budget", _): next = String(localized: "Закройте этот месяц без перерасхода.")
        case ("goals", _): next = String(localized: "Пополните цель, которая ближе всех к финишу.")
        case ("savings", _): next = String(localized: "Оставляйте хотя бы пятую часть каждого поступления.")
        case ("reserve", _): next = String(localized: "Растите запас до трёх месяцев расходов.")
        default: next = String(localized: "Все четыре опоры на максимуме.")
        }
        return ScoreDetail(value: value, title: title, next: next, areas: areas, leverID: lever)
    }
}

/// Кольцо из точек: заполненная часть — балл.
struct DotRing: View {
    var progress: Double
    var tint: Color
    var count = 36

    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2 - 8
            ZStack {
                ForEach(0..<count, id: \.self) { i in
                    let a = Double(i) / Double(count) * 2 * .pi - .pi / 2
                    let on = Double(i) < progress * Double(count)
                    Circle().fill(on ? tint : Palette.ink.opacity(0.12))
                        .frame(width: on ? 10 : 7, height: on ? 10 : 7)
                        .position(x: g.size.width / 2 + r * cos(a), y: g.size.height / 2 + r * sin(a))
                }
            }
        }
    }
}

struct ScoreView: View {
    @Environment(SpendStore.self) private var store
    @State private var shown = false
    @State private var howOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func page(_ id: String) -> HubPage { id == "budget" ? .budgets : id == "reserve" ? .accounts : .goals }
    private func tint(_ v: Int) -> Color { v >= 60 ? Palette.accent : v >= 40 ? Palette.amber : Palette.coral }

    var body: some View {
        let s = store.data.scoreDetail
        let t = tint(s.value)
        ScrollView {
            VStack(spacing: DS.s16) {
                hero(s, t)
                lever(s, t)
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(s.areas) { a in
                        NavigationLink(value: page(a.id)) { tile(a, isLever: a.id == s.leverID) }.buttonStyle(PressStyle())
                    }
                }
                how
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(t)
        .navigationTitle(String(localized: "Финансовый пульс"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { shown = true }
    }

    /// Шапка: число слева, справа — четыре «опоры», высота каждой — оценка области.
    private func hero(_ s: ScoreDetail, _ t: Color) -> some View {
        HStack(alignment: .bottom, spacing: DS.s16) {
            VStack(alignment: .leading, spacing: DS.s8) {
                Eyebrow(String(localized: "Сейчас"), tint: t)
                HStack(alignment: .firstTextBaseline, spacing: DS.s4) {
                    Text("\(shown || reduceMotion ? s.value : 0)")
                        .font(.system(size: DS.fixed(72), weight: .bold, design: .rounded))
                        .contentTransition(.numericText(value: Double(s.value)))
                        .foregroundStyle(Palette.ink)
                    Text("/100").font(.title3.weight(.medium)).foregroundStyle(Palette.faint)
                }
                .monospacedDigit()
                StatusPill(text: s.title, tint: t)
            }
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: DS.s8) {
                ForEach(Array(s.areas.enumerated()), id: \.element.id) { i, a in
                    VStack(spacing: DS.s6) {
                        ZStack(alignment: .bottom) {
                            Capsule().fill(Palette.ink.opacity(0.07))
                            if let p = a.progress {
                                Capsule().fill(LinearGradient(colors: [t.opacity(0.55), t], startPoint: .bottom, endPoint: .top))
                                    .frame(height: max(10, 110 * (shown || reduceMotion ? p : 0)))
                            } else {
                                Capsule().strokeBorder(Palette.faint, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            }
                        }
                        .frame(width: 20, height: 110)
                        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.25).delay(0.08 * Double(i)), value: shown)
                        Image(systemName: a.symbol).font(.caption2.weight(.medium)).foregroundStyle(a.progress == nil ? Palette.faint : t)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(a.title)
                    .accessibilityValue(a.value ?? a.text)
                }
            }
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.8), value: shown)
        .card(tint: t)
    }

    /// Главный рычаг: одно действие, которое сильнее всего поднимет балл.
    private func lever(_ s: ScoreDetail, _ t: Color) -> some View {
        let boost = store.data.scoreBoost
        let body = VStack(alignment: .leading, spacing: DS.s10) {
            HStack(spacing: DS.s10) {
                Image(systemName: s.leverID == nil ? "checkmark.seal.fill" : "arrow.up.forward.circle.fill")
                    .font(.title2).foregroundStyle(t).symbolRenderingMode(.hierarchical)
                Eyebrow(s.leverID == nil ? String(localized: "Итог") : String(localized: "Что поднимет пульс"))
                Spacer()
                if s.leverID != nil { Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint) }
            }
            Text(s.next).font(.system(.title3, design: .rounded, weight: .semibold)).foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if let boost { StatusPill(text: boost, tint: t) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        return Group {
            if let id = s.leverID { NavigationLink(value: page(id)) { body }.buttonStyle(PressStyle()) } else { body }
        }
    }

    private func tile(_ a: ScoreArea, isLever: Bool) -> some View {
        let c = a.progress == nil ? Palette.muted : tint(Int(((a.progress ?? 0) * 100).rounded()))
        return VStack(alignment: .leading, spacing: DS.s8) {
            HStack {
                Image(systemName: a.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(c)
                    .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: c))
                Spacer()
                if isLever { Image(systemName: "bolt.fill").font(.caption).foregroundStyle(Palette.amber).accessibilityLabel(String(localized: "Главный рычаг")) }
            }
            Text(a.title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
            Text(a.value ?? "—").font(.system(.title2, design: .rounded, weight: .semibold)).foregroundStyle(a.progress == nil ? Palette.faint : Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.6).monospacedDigit()
            Text(a.text).font(.caption).foregroundStyle(Palette.muted).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if let p = a.progress { RulerBar(fraction: p).tint(c) }
            if let h = a.hint { Text(h).font(.caption2).foregroundStyle(Palette.faint).lineLimit(2) }
        }
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .card(padding: DS.s14)
    }

    private var how: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Button { withAnimation(.smooth(duration: 0.3)) { howOpen.toggle() } } label: {
                HStack {
                    Label(String(localized: "Откуда это число"), systemImage: "function").font(.headline).foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: "chevron.down").rotationEffect(.degrees(howOpen ? 180 : 0)).foregroundStyle(Palette.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if howOpen {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Четыре опоры весят одинаково. Пульс — их среднее; опора без данных в расчёт не входит, пока вы её не настроите."))
                    Text(String(localized: "«Остаётся» и «Бюджет» смотрят на три прошлых полных месяца, поэтому траты сегодняшнего дня их не двигают — они пересчитываются в начале месяца."))
                    Text(String(localized: "«Цели» и «Запас» меняются сразу, как только меняются цели и остатки на счетах."))
                    Text(String(localized: "Ориентир для себя, а не кредитный рейтинг и не финансовый совет.")).font(.caption).foregroundStyle(Palette.faint)
                }
                .font(.subheadline).foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity.animation(.easeOut(duration: 0.15)))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Прогноз

struct ForecastView: View {
    @Environment(SpendStore.self) private var store
    @State private var mode = 0
    /// Вид графика: линия, заливка или столбики по дням.
    @AppStorage("forecastChartStyle") private var chartStyle = 1

    @State private var scrubDay: Int?

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(spacing: DS.s16) {
                Segments(selection: $mode, items: [(0, String(localized: "Месяц")), (1, String(localized: "Год")), (2, String(localized: "Вперёд"))])
                switch mode {
                case 1: yearForecast(d)
                case 2: forward(d)
                default: monthForecast(d)
                }
                Text(String(localized: "Прогноз добавляет предстоящие платежи к вашему темпу за последние 7 дней. Категории показывают только уже потраченное. «Обычно» — среднее за 3 прошлых периода."))
                    .font(.caption).foregroundStyle(Palette.faint).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "Прогноз"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker(String(localized: "Вид графика"), selection: $chartStyle.animation(.snappy)) {
                        Label(String(localized: "Линия"), systemImage: "chart.xyaxis.line").tag(0)
                        Label(String(localized: "Заливка"), systemImage: "chart.line.uptrend.xyaxis").tag(1)
                        Label(String(localized: "Столбики"), systemImage: "chart.bar.fill").tag(2)
                    }
                } label: {
                    Image(systemName: ["chart.xyaxis.line", "chart.line.uptrend.xyaxis", "chart.bar.fill"][min(max(chartStyle, 0), 2)])
                        .accessibilityLabel(String(localized: "Вид графика"))
                }
            }
        }
    }

    private func headline(_ title: String, _ total: Double, _ usual: Double?, _ d: AppData) -> some View {
        VStack(spacing: DS.s8) {
            Text(title).font(.subheadline).foregroundStyle(Palette.muted)
            BigAmount(value: total, currency: d.base, size: 44).moneyPrivacy(store.hide)
            if let u = usual, u > 0 {
                let diff = total - u
                Text(diff > 0 ? String(localized: "На \(Money.format(diff, d.base)) больше обычного") : String(localized: "На \(Money.format(-diff, d.base)) меньше обычного"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(diff > 0 ? Palette.coral : Palette.income)
                    .padding(.horizontal, DS.s12).padding(.vertical, DS.s6)
                    .background(Capsule().fill((diff > 0 ? Palette.coral : Palette.income).opacity(0.14)))
                    .moneyPrivacy(store.hide)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func monthForecast(_ d: AppData) -> some View {
        let f = d.forecast
        let pts = d.cumulative(month: Date()).filter { $0.series == "now" }
        let count = Cal.current.range(of: .day, in: .month, for: Date())?.count ?? 30
        let lastDay = pts.last?.day ?? 1
        let lastVal = pts.last?.value ?? 0
        let endDay = DayFormat.chip(Cal.current.date(byAdding: .day, value: count - Cal.current.component(.day, from: Date()), to: Date()) ?? Date())
        // Палец на графике: сколько было потрачено к выбранному дню или сколько выйдет по прогнозу.
        let pickedDay: Int? = scrubDay.map { min(max($0, 1), count) }
        let pickedValue: Double? = pickedDay.map { day in
            day <= lastDay ? (pts.last { $0.day <= day }?.value ?? 0)
                : lastVal + (f.total - lastVal) * Double(day - lastDay) / Double(max(1, count - lastDay))
        }
        return VStack(spacing: DS.s16) {
            headline(String(localized: "Итог на \(endDay)"), f.total, f.usual, d)
            let tint = Palette.isMono ? Color(hex: 0x818CF8) : Palette.accent
            Chart {
                if let pickedDay, let pickedValue {
                    RuleMark(x: .value("d", pickedDay)).foregroundStyle(Palette.ink.opacity(0.28)).lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ScrubCallout(title: pickedDay <= lastDay ? String(localized: "К \(pickedDay)-му числу") : String(localized: "Прогноз на \(pickedDay)-е"),
                                         value: Money.format(pickedValue, d.base))
                        }
                    PointMark(x: .value("d", pickedDay), y: .value("s", pickedValue)).foregroundStyle(tint).symbolSize(70)
                }
                if chartStyle == 2 {
                    // Столбики: сколько ушло в каждый день, будущие дни — прозрачные по прогнозу.
                    ForEach(Array(pts.enumerated()), id: \.offset) { i, p in
                        BarMark(x: .value("d", p.day), y: .value("s", max(0, p.value - (i > 0 ? pts[i - 1].value : 0))))
                            .foregroundStyle(tint.gradient).cornerRadius(3)
                    }
                    if count > lastDay {
                        let perDay = (f.total - lastVal) / Double(max(1, count - lastDay))
                        ForEach((lastDay + 1)...count, id: \.self) { day in
                            BarMark(x: .value("d", day), y: .value("s", max(0, perDay)))
                                .foregroundStyle(tint.opacity(0.28)).cornerRadius(3)
                        }
                    }
                } else {
                    ForEach(pts) { p in
                        if chartStyle == 1 {
                            AreaMark(x: .value("d", p.day), y: .value("s", p.value), series: .value("k", "now"))
                                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.35), tint.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                                .interpolationMethod(.monotone)
                        }
                        LineMark(x: .value("d", p.day), y: .value("s", p.value), series: .value("k", "now"))
                            .foregroundStyle(tint).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                            .interpolationMethod(chartStyle == 1 ? .monotone : .linear)
                    }
                    if chartStyle == 1 {
                        // Заливка и у прогноза: иначе в начале месяца «Линия» и «Заливка» выглядели одинаково.
                        AreaMark(x: .value("d", lastDay), y: .value("s", lastVal), series: .value("k", "projArea"))
                            .foregroundStyle(LinearGradient(colors: [tint.opacity(0.18), tint.opacity(0.01)], startPoint: .top, endPoint: .bottom))
                        AreaMark(x: .value("d", count), y: .value("s", f.total), series: .value("k", "projArea"))
                            .foregroundStyle(LinearGradient(colors: [tint.opacity(0.18), tint.opacity(0.01)], startPoint: .top, endPoint: .bottom))
                    }
                    LineMark(x: .value("d", lastDay), y: .value("s", lastVal), series: .value("k", "proj"))
                        .foregroundStyle(tint.opacity(0.6))
                    LineMark(x: .value("d", count), y: .value("s", f.total), series: .value("k", "proj"))
                        .foregroundStyle(tint.opacity(0.6)).lineStyle(StrokeStyle(lineWidth: 2, dash: [5, 4]))
                    PointMark(x: .value("d", count), y: .value("s", f.total))
                        .foregroundStyle(tint).symbolSize(40)
                }
                if let u = f.usual {
                    RuleMark(y: .value("u", u)).foregroundStyle(Palette.muted).lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                        .annotation(position: .top, alignment: .trailing) {
                            Text(String(localized: "обычно \(Money.short(u, d.base))")).font(.caption2).foregroundStyle(Palette.muted)
                        }
                }
            }
            .chartXScale(domain: 1...count)
            .chartYAxis(.hidden)
            .frame(height: 180)
            .chartXSelection(value: $scrubDay)
            .haptic(.selection, trigger: pickedDay)
            .reveal(.leading)
            .moneyPrivacy(store.hide)
            .card(tint: Color(hex: 0x818CF8))
            categories(d, interval: d.thisMonth, prev: { d.previousInterval($0) })
        }
    }

    private func yearForecast(_ d: AppData) -> some View {
        let cal = Cal.current
        let year = cal.dateInterval(of: .year, for: Date()) ?? d.thisMonth
        let spentSoFar = d.spent(in: DateInterval(start: year.start, end: Date()))
        let usualMonth = d.forecast.usual ?? d.forecast.total
        let monthsLeft = Double(12 - cal.component(.month, from: Date()))
        let total = spentSoFar + max(0, d.forecast.total - d.spent(in: d.thisMonth)) + usualMonth * monthsLeft
        let lastYear = cal.dateInterval(of: .year, for: cal.date(byAdding: .year, value: -1, to: Date()) ?? Date())
        let prevTotal = lastYear.map { d.spent(in: $0) } ?? 0
        let nowMonth = cal.component(.month, from: Date())
        let bars: [(Date, Double, Bool)] = (1...12).compactMap { m in
            guard let start = cal.date(byAdding: .month, value: m - 1, to: year.start), let iv = cal.dateInterval(of: .month, for: start) else { return nil }
            if m < nowMonth { return (iv.start, d.spent(in: iv), false) }
            if m == nowMonth { return (iv.start, max(d.spent(in: iv), d.forecast.total), true) }
            return (iv.start, usualMonth, true)
        }
        return VStack(spacing: DS.s16) {
            headline(String(localized: "Итог года"), total, prevTotal > 0 ? prevTotal : nil, d)
            // Год по месяцам: прошедшие — сплошные, текущий и будущие — по прогнозу.
            Chart(bars, id: \.0) { b in
                if chartStyle == 2 {
                    BarMark(x: .value("m", b.0, unit: .month), y: .value("s", b.1))
                        .foregroundStyle(b.2 ? AnyShapeStyle(Palette.violet.opacity(0.35)) : AnyShapeStyle(Palette.violet.gradient)).cornerRadius(5)
                } else {
                    if chartStyle == 1 {
                        AreaMark(x: .value("m", b.0, unit: .month), y: .value("s", b.1))
                            .foregroundStyle(LinearGradient(colors: [Palette.violet.opacity(0.35), Palette.violet.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.monotone)
                    }
                    LineMark(x: .value("m", b.0, unit: .month), y: .value("s", b.1))
                        .foregroundStyle(Palette.violet).lineStyle(StrokeStyle(lineWidth: 3, lineCap: .round))
                        .interpolationMethod(chartStyle == 1 ? .monotone : .linear)
                    PointMark(x: .value("m", b.0, unit: .month), y: .value("s", b.1))
                        .foregroundStyle(b.2 ? Palette.violet.opacity(0.4) : Palette.violet).symbolSize(30)
                }
            }
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) } }
            .chartYAxis(.hidden)
            .frame(height: 170)
            .moneyPrivacy(store.hide)
            .card()
            categories(d, interval: year, prev: { d.previousInterval($0) })
        }
    }

    private func forward(_ d: AppData) -> some View {
        let cal = Cal.current
        let usual = d.forecast.usual ?? d.forecast.total
        let regular = d.recurring.filter { $0.isActive && $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) * $1.perMonthRate }
        let variable = max(0, usual - regular)
        let months: [(Date, Double)] = (1...12).compactMap { i in
            guard let m = cal.date(byAdding: .month, value: i, to: Date()), let iv = cal.dateInterval(of: .month, for: m) else { return nil }
            let planned = d.upcomingPayments(until: iv.end).filter { $0.kind == .expense && iv.contains($0.nextDate) }
                .reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
            return (iv.start, variable + planned)
        }
        let total = months.reduce(0) { $0 + $1.1 }
        return VStack(spacing: DS.s16) {
            headline(String(localized: "Следующие 12 месяцев"), total, nil, d)
            Chart(months, id: \.0) { m in
                BarMark(x: .value("m", m.0, unit: .month), y: .value("s", m.1)).foregroundStyle(Palette.violet.gradient).cornerRadius(5)
            }
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) } }
            .chartYAxis(.hidden)
            .frame(height: 170)
            .reveal()
            .moneyPrivacy(store.hide)
            .card()
            if usual > 0 {
                let runway = d.netWorth / usual
                Text(String(localized: "Денег на счетах хватит примерно на \(String(format: "%.1f", runway)) мес. обычных трат."))
                    .font(.subheadline).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func categories(_ d: AppData, interval: DateInterval, prev: (DateInterval) -> DateInterval) -> some View {
        let now = d.byCategory(.expense, in: interval)
        var windows: [DateInterval] = []
        var w = interval
        for _ in 0..<3 { w = prev(w); windows.insert(w, at: 0) }
        let past = windows.map { iv in Dictionary(uniqueKeysWithValues: d.byCategory(.expense, in: iv).map { ($0.category.id, $0.sum) }) }
        let ids = Set(now.map(\.category.id)).union(past.flatMap(\.keys))
        let rows: [(SpendCategory, Double, Double, [Double])] = ids.compactMap { id in
            guard let c = d.category(id) else { return nil }
            let cur = now.first { $0.category.id == id }?.sum ?? 0
            let hist = past.map { $0[id] ?? 0 }
            return (c, cur, hist.reduce(0, +) / 3, hist + [cur])
        }
        .sorted { max($0.1, $0.2) > max($1.1, $1.2) }
        return VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(String(localized: "Категории")).font(.headline)
                Spacer()
                Text(String(localized: "Потрачено")).font(.caption).foregroundStyle(Palette.muted)
            }
            .padding(.bottom, DS.s8)
            if rows.isEmpty {
                Text(String(localized: "Трат пока нет.")).font(.subheadline).foregroundStyle(Palette.muted)
            }
            ForEach(rows.prefix(15), id: \.0.id) { r in
                let pct = r.2 > 0 ? Int(((r.1 / r.2) - 1) * 100) : nil
                let mx = max(r.3.max() ?? 1, 0.01)
                HStack(spacing: DS.s10) {
                    CategoryIcon(symbol: r.0.symbol, color: Color(hex: r.0.colorHex), size: DS.iconS)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(r.0.name).font(.subheadline.weight(.medium)).lineLimit(1)
                        if let pct {
                            let p = (pct > 0 ? "+" : "") + "\(pct)%"
                            Text(String(localized: "\(p) к обычному"))
                                .font(.caption).foregroundStyle(pct > 0 ? Palette.coral : Palette.income)
                        }
                    }
                    Spacer()
                    HStack(alignment: .bottom, spacing: DS.s2) {
                        ForEach(Array(r.3.enumerated()), id: \.offset) { i, v in
                            RoundedRectangle(cornerRadius: 1.5).fill(i == r.3.count - 1 ? Palette.coral : Palette.ink.opacity(0.3))
                                .frame(width: 5, height: max(2, 22 * v / mx))
                        }
                    }
                    .frame(height: 22)
                    VStack(alignment: .trailing, spacing: DS.s2) {
                        Text(Money.format(r.1, d.base)).font(.subheadline.weight(.semibold))
                        if r.2 > 0 { Text(String(localized: "обычно \(Money.short(r.2, d.base))")).font(.caption2).foregroundStyle(Palette.muted) }
                    }
                    .moneyPrivacy(store.hide)
                }
                .padding(.vertical, DS.s8)
            }
        }
        .card()
    }
}

// MARK: - Обзор бюджета (по нажатию на пузырь)

struct BudgetOverviewSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let d = store.data
        let span = d.budgetSpan
        let inc = d.earned(in: span), out = d.spent(in: span)
        let share = inc > 0 ? out / inc : 0
        let saved = inc - out
        NavigationStack {
            VStack(spacing: DS.s20) {
                ZStack {
                    ProgressRing(progress: min(share, 1), lineWidth: 14, tint: share > 1 ? Palette.coral : Palette.accent)
                    Image(systemName: "chart.pie.fill").font(.system(.largeTitle)).foregroundStyle(share > 1 ? Palette.coral : Palette.accent)
                }
                .frame(width: 110, height: 110)
                Text("\(Int((share * 100).rounded()))%").font(.system(size: DS.fixed(44), weight: .bold, design: .rounded))
                Text(String(localized: "Сколько дохода вы потратили за этот период.")).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                VStack(spacing: 0) {
                    row(String(localized: "Доход"), Money.format(inc, d.base), Palette.income)
                    Divider().opacity(0.3)
                    row(String(localized: "Всего потрачено"), Money.format(out, d.base), Palette.ink)
                    Divider().opacity(0.3)
                    row(String(localized: "Сбережено"), Money.format(saved, d.base) + (inc > 0 ? " (\(Int((saved / inc * 100).rounded()))%)" : ""), saved >= 0 ? Palette.income : Palette.coral)
                }
                .card(padding: 14, radius: 20)
                Spacer()
            }
            .padding(DS.s20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .backdrop(Palette.income)
            .navigationTitle(String(localized: "Обзор бюджета"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Закрыть")) { dismiss() } } }
        }
    }

    private func row(_ t: String, _ v: String, _ c: Color) -> some View {
        HStack {
            Text(t).foregroundStyle(Palette.muted)
            Spacer()
            Text(v).font(.subheadline.weight(.semibold)).foregroundStyle(c).moneyPrivacy(store.hide)
        }
        .padding(.vertical, DS.s12)
    }
}

// MARK: - Справочник

struct HelpView: View {
    private let items: [(String, String)] = [
        (String(localized: "Как записать трату быстрее всего?"), String(localized: "Нажмите «+» и наберите сумму — категорию можно выбрать потом. Ещё быстрее: долгое нажатие на «+», виджет, Siri («Добавить расход в Embera»), кнопка «Действие» или касание сзади.")),
        (String(localized: "Как включить автоимпорт Apple Pay?"), String(localized: "Разделы → Автоимпорт → Apple Pay. Там пошаговая инструкция: в «Командах» создаётся автоматизация «Когда я касаюсь любой карты» с действием Wallet Import.")),
        (String(localized: "Что такое корректировка?"), String(localized: "Если вы меняете остаток счёта вручную, Embera записывает разницу операцией «Корректировка». По умолчанию она не входит в статистику; это можно изменить в Настройки → Общие.")),
        (String(localized: "Почему сумма в бюджете не совпадает с потраченным?"), String(localized: "В бюджет не входят исключённые категории, переводы и операции с пометкой «Исключить». Валюты пересчитываются по текущему курсу.")),
        (String(localized: "Как разделить трату с друзьями?"), String(localized: "На экране ввода нажмите «Разделить». Можно записать весь счёт или только свою долю; доли других попадут в «Долги».")),
        (String(localized: "Как работает семья?"), String(localized: "Разделы → Семья. Пригласите до 5 человек; общие операции синхронизируются через iCloud. На главной можно смотреть «Вместе», «Оплатил я» или «Моя доля».")),
        (String(localized: "Где мои данные?"), String(localized: "Только на вашем iPhone и в вашем iCloud. Embera не отправляет данные на свои серверы. Резервная копия — Настройки → Данные.")),
        (String(localized: "Как перенести данные из другого приложения?"), String(localized: "Экспортируйте CSV и загрузите через Настройки → Импорт. Нужны столбцы Date и Amount; остальные — по желанию. Образец CSV есть в Настройки → Общие.")),
        (String(localized: "Что такое балл?"), String(localized: "Оценка от 0 до 100 по четырём областям: сбережения, соблюдение бюджета, прогресс целей и резервный фонд. Нажмите на карточку балла, чтобы увидеть подробности.")),
        (String(localized: "Как скрыть суммы?"), String(localized: "Нажмите на глаз в шапке или подержите палец на главной сумме. Суммы размоются везде, пока вы не включите их снова.")),
    ]

    private static let marks: [(String, Color)] = [
        ("bolt.fill", Palette.amber), ("wave.3.right", Palette.ink), ("slider.horizontal.3", Palette.sky), ("chart.pie.fill", Palette.accent),
        ("person.2.fill", Palette.violet), ("house.fill", Palette.income), ("lock.shield.fill", Palette.blue), ("square.and.arrow.down.fill", Palette.cyan),
        ("heart.fill", Palette.coral), ("eye.slash.fill", Palette.slate),
    ]
    @State private var open: String?
    @State private var query = ""

    var body: some View {
        let q = query.trimmingCharacters(in: .whitespaces)
        let shown = Array(items.enumerated()).filter { q.isEmpty || $0.element.0.localizedCaseInsensitiveContains(q) || $0.element.1.localizedCaseInsensitiveContains(q) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack(spacing: DS.s8) {
                    Image(systemName: "magnifyingglass").foregroundStyle(Palette.muted)
                    TextField(String(localized: "Поиск по справочнику"), text: $query).submitLabel(.search)
                    if !query.isEmpty {
                        Button { query = "" } label: { Image(systemName: "xmark.circle.fill").accessibilityLabel(String(localized: "Очистить")).foregroundStyle(Palette.faint) }
                            .accessibilityLabel(Text(String(localized: "Очистить")))
                    }
                }
                .padding(.horizontal, DS.s14).frame(minHeight: 46)
                .background(Capsule().fill(Palette.ink.opacity(0.07)))
                .padding(.bottom, DS.s4)

                if shown.isEmpty {
                    EmptyState(symbol: "questionmark.circle", title: String(localized: "Ничего не нашлось"), subtitle: String(localized: "Попробуйте другое слово."))
                }
                ForEach(shown, id: \.element.0) { i, item in
                    let mark = Self.marks[i % Self.marks.count]
                    let isOpen = open == item.0 || (!q.isEmpty && shown.count == 1)
                    Button {
                        withAnimation(.spring(duration: 0.35, bounce: 0.12)) { open = isOpen ? nil : item.0 }
                    } label: {
                        VStack(alignment: .leading, spacing: DS.s10) {
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: mark.0, color: mark.1, size: DS.iconM)
                                Text(item.0).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                                Image(systemName: "chevron.down").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                            }
                            if isOpen {
                                Text(item.1).font(.subheadline).foregroundStyle(Palette.muted)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                    .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .card(padding: DS.s14, radius: DS.rXL, tint: isOpen ? mark.1 : nil)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityHint(Text(isOpen ? String(localized: "Свернуть") : String(localized: "Показать ответ")))
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .scrollDismissesKeyboard(.interactively)
        .backdrop(Palette.blue)
        .navigationTitle(String(localized: "Справочник"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Ссылки и касание сзади

struct DeeplinksView: View {
    @Environment(SpendStore.self) private var store
    @State private var copied: String?

    private struct Link: Identifiable {
        let url: String, title: String, symbol: String, tint: Color
        var id: String { url }
    }

    private let quick: [Link] = [
        Link(url: "spend://add", title: String(localized: "Новая трата"), symbol: "minus.circle.fill", tint: Palette.coral),
        Link(url: "spend://add?kind=income", title: String(localized: "Новый доход"), symbol: "plus.circle.fill", tint: Palette.income),
        Link(url: "spend://add?kind=transfer", title: String(localized: "Перевод"), symbol: "arrow.left.arrow.right.circle.fill", tint: Palette.sky),
        Link(url: "spend://scan", title: String(localized: "Сканировать чек"), symbol: "doc.text.viewfinder", tint: Palette.amber),
        Link(url: "spend://voice", title: String(localized: "Сказать голосом"), symbol: "waveform", tint: Palette.magenta),
        Link(url: "spend://phrase", title: String(localized: "Ввести фразой"), symbol: "text.bubble.fill", tint: Palette.violet),
    ]
    private let sections: [Link] = [
        Link(url: "spend://hub/analytics", title: String(localized: "Аналитика"), symbol: "chart.pie.fill", tint: Palette.blue),
        Link(url: "spend://hub/budgets", title: String(localized: "Бюджеты"), symbol: "gauge.with.dots.needle.50percent", tint: Palette.lime),
        Link(url: "spend://hub/shopping", title: String(localized: "Поход в магазин"), symbol: "cart.fill", tint: Palette.orange),
        Link(url: "spend://hub/forecast", title: String(localized: "Прогноз"), symbol: "chart.line.uptrend.xyaxis", tint: Palette.cyan),
        Link(url: "spend://category/pets", title: String(localized: "Траты на питомцев"), symbol: "pawprint.fill", tint: Palette.amber),
        Link(url: "spend://category/pets?pet=Имя", title: String(localized: "Траты на одного питомца"), symbol: "dog.fill", tint: Palette.indigo),
    ]

    var body: some View {
        GlassList {
            ListIntro(symbol: "link", title: String(localized: "Embera из любой точки"), text: String(localized: "Ссылки открывают нужный экран из Команд и ярлыков."), tint: Palette.violet)
            gridSection(String(localized: "Быстрый ввод"), quick)
            gridSection(String(localized: "Разделы"), sections, footer: String(localized: "Коснитесь плитки — ссылка скопируется. В «Командах» добавьте действие «Открыть URL» с этой ссылкой. Для траты в категории добавьте ?category=cafe."))

            Section {
                setupCard(symbol: "hand.tap.fill", tint: Palette.violet, title: String(localized: "Касание сзади"),
                          steps: [String(localized: "Настройки → Универсальный доступ → Касание → Касание сзади."),
                                  String(localized: "Выберите «Двойное касание» или «Тройное касание»."),
                                  String(localized: "Пролистайте до раздела «Быстрые команды» и выберите «Добавить расход» (Embera).")],
                          note: String(localized: "Теперь достаточно дважды постучать по задней крышке iPhone, чтобы записать трату."))
                setupCard(symbol: "button.horizontal.top.press.fill", tint: Palette.orange, title: String(localized: "Кнопка «Действие»"),
                          steps: [String(localized: "Настройки → Кнопка «Действие» → Команда."),
                                  String(localized: "Выберите «Добавить расход» (Embera).")],
                          note: String(localized: "Нужен iPhone 15 Pro или новее."))
                Button {
                    if let u = URL(string: "shortcuts://") { UIApplication.shared.open(u) }
                } label: {
                    Label(String(localized: "Открыть «Команды»"), systemImage: "square.2.layers.3d.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(.white)
                        .primaryFill(Palette.violet)
                }
                .buttonStyle(PressStyle())
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: DS.s6, leading: DS.s16, bottom: DS.s6, trailing: DS.s16))
            .listRowSeparator(.hidden)
        }
        .scrollContentBackground(.hidden).backdrop(Palette.violet)
        .navigationTitle(String(localized: "Ссылки и касание сзади"))
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: copied)
    }

    private func gridSection(_ title: String, _ items: [Link], footer: String? = nil) -> some View {
        Section {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s10), GridItem(.flexible(), spacing: DS.s10)], spacing: DS.s10) {
                ForEach(items) { tile($0) }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: DS.s4, leading: DS.s16, bottom: DS.s4, trailing: DS.s16))
        } header: { Text(title) } footer: {
            if let footer { Text(footer) }
        }
    }

    private func tile(_ l: Link) -> some View {
        let done = copied == l.url
        return Button {
            UIPasteboard.general.string = l.url
            withAnimation(.snappy) { copied = l.url }
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                if copied == l.url { withAnimation(.snappy) { copied = nil } }
            }
        } label: {
            VStack(alignment: .leading, spacing: DS.s8) {
                HStack {
                    Image(systemName: l.symbol)
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(l.tint)
                        .frame(width: 36, height: 36)
                        .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(l.tint.opacity(0.16)))
                    Spacer(minLength: 0)
                    Image(systemName: done ? "checkmark.circle.fill" : "doc.on.doc")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(done ? Palette.income : Palette.muted)
                        .contentTransition(.symbolEffect(.replace))
                }
                Text(l.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(done ? String(localized: "Скопировано") : l.url.replacingOccurrences(of: "spend://", with: ""))
                    .font(.caption2.monospaced()).foregroundStyle(done ? Palette.income : Palette.muted)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .padding(DS.s12)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
            .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(done ? Palette.income.opacity(0.5) : l.tint.opacity(0.14)))
            .contentShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .contextMenu {
            Button { UIPasteboard.general.string = l.url } label: { Label(String(localized: "Копировать"), systemImage: "doc.on.doc") }
            Button { if let u = URL(string: l.url) { UIApplication.shared.open(u) } } label: { Label(String(localized: "Открыть"), systemImage: "arrow.up.forward.app") }
        }
        .accessibilityLabel(l.title)
        .accessibilityHint(String(localized: "Копировать"))
    }

    private func setupCard(symbol: String, tint: Color, title: String, steps: [String], note: String) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(spacing: DS.s10) {
                Image(systemName: symbol).font(.body.weight(.semibold)).foregroundStyle(tint)
                    .frame(width: 34, height: 34)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint.opacity(0.16)))
                Text(title).font(.headline)
            }
            VStack(alignment: .leading, spacing: DS.s10) {
                ForEach(steps.indices, id: \.self) { i in
                    HStack(alignment: .firstTextBaseline, spacing: DS.s10) {
                        Text("\(i + 1)").font(.caption.weight(.bold)).monospacedDigit()
                            .foregroundStyle(tint)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(tint.opacity(0.18)))
                        Text(steps[i]).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            Label(note, systemImage: "sparkles").font(.caption).foregroundStyle(Palette.muted)
        }
        .padding(DS.s14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
    }
}

// MARK: - Авто-план бюджета

extension AppData {
    /// Делит бюджет по категориям пропорционально средним тратам за 3 прошлых месяца.
    func autoPlan() -> [String: Double] {
        guard let b = settings.monthlyBudget, b > 0 else { return [:] }
        var avg: [String: Double] = [:]
        for i in 1...3 {
            let iv = Period.month.interval(containing: Period.month.shift(Date(), by: -i))
            for c in byCategory(.expense, in: iv) where !settings.budgetExcluded.contains(c.category.id) {
                avg[c.category.id, default: 0] += c.sum / 3
            }
        }
        let total = avg.values.reduce(0, +)
        guard total > 0 else { return [:] }
        var out: [String: Double] = [:]
        for (id, v) in avg where v / total >= 0.02 {
            out[id] = (b * v / total / 5).rounded() * 5
        }
        return out
    }

    var limitsTotal: Double { settings.categoryLimits.values.reduce(0, +) }
}

// MARK: - Карточки главной: тенденции и бюджеты категорий

struct TrendsHomeCard: View {
    @Environment(SpendStore.self) private var store
    var onTap: () -> Void

    var body: some View {
        let d = store.data
        let months: [(Date, Double)] = (0..<7).reversed().map { i in
            let m = Period.month.shift(Date(), by: -i)
            return (Period.month.interval(containing: m).start, d.spent(in: Period.month.interval(containing: m)))
        }
        let mx = max(months.map(\.1).max() ?? 1, 0.01)
        let prev = months.dropLast().last?.1 ?? 0
        let now = months.last?.1 ?? 0
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Тенденции"), systemImage: "chart.line.uptrend.xyaxis").font(.footnote.weight(.semibold)).foregroundStyle(Palette.violet)
            Text(String(localized: "Этот месяц")).font(.caption).foregroundStyle(Palette.muted)
            Text(Money.format(now, d.base)).font(.system(.title3, design: .rounded).weight(.bold)).moneyPrivacy(store.hide)
            if prev > 0 {
                let diff = Int(((now / prev) - 1) * 100)
                let p = (diff > 0 ? "+" : "") + "\(diff)%"
                Text(String(localized: "\(p) к прошлому месяцу"))
                    .font(.caption.weight(.semibold)).foregroundStyle(diff > 0 ? Palette.coral : Palette.income)
            }
            HStack(alignment: .bottom, spacing: DS.s6) {
                ForEach(months, id: \.0) { m in
                    VStack(spacing: DS.s4) {
                        Capsule().fill(m.0 == months.last?.0 ? Palette.coral : Palette.ink.opacity(0.25))
                            .frame(width: 6, height: max(4, 46 * m.1 / mx))
                        Text(m.0.formatted(.dateTime.month(.narrow))).font(.system(size: DS.fixed(9))).foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 62, alignment: .bottom)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16, radius: 22)
        .onTapGesture(perform: onTap)
    }
}

struct CategoryBudgetsHomeCard: View {
    @Environment(SpendStore.self) private var store
    var onTap: () -> Void

    var body: some View {
        let d = store.data
        let span = d.budgetSpan
        let rows = d.settings.categoryLimits.compactMap { id, lim -> (SpendCategory, Double, Double)? in
            guard let c = d.category(id), lim > 0 else { return nil }
            return (c, d.limitSpent(id, in: span), lim)
        }
        .sorted { $0.1 / $0.2 > $1.1 / $1.2 }
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Label(String(localized: "Бюджеты категорий"), systemImage: "chart.pie.fill").font(.headline)
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.medium)).foregroundStyle(Palette.faint)
            }
            if rows.isEmpty {
                VStack(spacing: DS.s8) {
                    Image(systemName: "chart.pie").font(.title).foregroundStyle(Palette.muted)
                    Text(String(localized: "Установите бюджеты для своих категорий, чтобы отслеживать расходы"))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, DS.s10)
            }
            ForEach(rows.prefix(4), id: \.0.id) { r in
                VStack(spacing: DS.s6) {
                    HStack(spacing: DS.s10) {
                        CategoryIcon(symbol: r.0.symbol, color: Color(hex: r.0.colorHex), size: DS.iconS)
                        Text(r.0.name).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text("\(Money.short(r.1, d.base)) / \(Money.short(r.2, d.base))").font(.caption.weight(.semibold))
                            .foregroundStyle(r.1 > r.2 ? Palette.coral : Palette.muted).moneyPrivacy(store.hide)
                    }
                    RulerBar(fraction: (min(r.1, r.2)) / max(r.2, 0.0001)).tint(r.1 > r.2 ? Palette.coral : r.1 / r.2 > 0.85 ? Palette.amber : Palette.accent)
                }
            }
        }
        .card()
        .onTapGesture(perform: onTap)
    }
}

// MARK: - Недавние категории над клавиатурой

extension AppData {
    /// Последние разные категории операций этого вида.
    func recentCategories(_ kind: TxKind, limit: Int = 8) -> [SpendCategory] {
        var seen = Set<String>()
        var out: [SpendCategory] = []
        for t in txns.sorted(by: { $0.createdAt > $1.createdAt }) where t.kind == kind {
            guard let id = t.categoryID, !seen.contains(id), let c = category(id) else { continue }
            seen.insert(id)
            out.append(c)
            if out.count >= limit { break }
        }
        // Новичку — самые частые категории по умолчанию, чтобы было из чего выбрать с первого раза.
        if out.count < limit {
            let pool = categories.filter { $0.kind == kind && !seen.contains($0.id) && !(children(of: $0.id).isEmpty == false) }
                .sorted { $0.order < $1.order }
            out += pool.prefix(limit - out.count)
        }
        return out
    }
}

// MARK: - Вид главной (в редакторе карточек)

struct HomeLookSection: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let s = store.settings
        let d = store.data
        Section {
            Picker(String(localized: "Показатели"), selection: Binding(get: { s.metricsStyle }, set: { v in store.updateSettings { $0.metricsStyle = v } })) {
                Text(String(localized: "Пузыри")).tag(0)
                Text(String(localized: "Классический")).tag(1)
            }
            Picker(String(localized: "Цвет значков"), selection: Binding(get: { s.metricIcons }, set: { v in store.updateSettings { $0.metricIcons = v } })) {
                Text(String(localized: "Автоматически")).tag(0)
                Text(String(localized: "Всегда цветные")).tag(1)
                Text(String(localized: "Всегда нейтральные")).tag(2)
            }
            Toggle(String(localized: "Быстрые действия вместо показателей"), isOn: Binding(get: { s.quickActions }, set: { v in store.updateSettings { $0.quickActions = v } }))
            Picker(String(localized: "Недавние операции"), selection: Binding(get: { s.recentStyle }, set: { v in store.updateSettings { $0.recentStyle = v } })) {
                Text(String(localized: "Список")).tag(0)
                Text(String(localized: "Компактно")).tag(1)
            }
        } header: { Text(String(localized: "Вид")) } footer: {
            Text(String(localized: "Нажмите на показатель на главной — откроется обзор бюджета. Быстрые действия: Добавить, Сканировать, Перевести и Аналитика."))
        }
        .listRowBackground(Rectangle().fill(.surface))
        Section {
            Picker(String(localized: "Макет"), selection: Binding(get: { s.accountsLayout }, set: { v in store.updateSettings { $0.accountsLayout = v } })) {
                Text(String(localized: "Кошелёк")).tag(0)
                Text(String(localized: "Карусель")).tag(2)
                Text(String(localized: "Стопка")).tag(1)
            }
            Picker(String(localized: "Стиль"), selection: Binding(get: { s.accountsStyle }, set: { v in store.updateSettings { $0.accountsStyle = v } })) {
                Text(String(localized: "Цветной")).tag(0)
                Text(String(localized: "Нейтральный")).tag(1)
            }
            ForEach(d.visibleAccounts) { a in
                Toggle(isOn: Binding(get: { !s.accountsHidden.contains(a.id) }, set: { on in
                    store.updateSettings { st in
                        st.accountsHidden.removeAll { $0 == a.id }
                        if !on { st.accountsHidden.append(a.id) }
                    }
                })) {
                    Label(a.name, systemImage: a.kind.symbol)
                }
            }
        } header: { Text(String(localized: "Денежные счета")) }
        .listRowBackground(Rectangle().fill(.surface))
        Section {
            Toggle(String(localized: "Кнопка «Сканировать»"), isOn: Binding(get: { s.homeScanButton }, set: { v in store.updateSettings { $0.homeScanButton = v } }))
            Toggle(String(localized: "Кнопка «Голосом»"), isOn: Binding(get: { s.homeVoiceButton }, set: { v in store.updateSettings { $0.homeVoiceButton = v } }))
        } header: { Text(String(localized: "Нижняя панель")) } footer: {
            Text(String(localized: "Кнопки появятся рядом с «+» внизу главного экрана."))
        }
        .listRowBackground(Rectangle().fill(.surface))
    }
}

// MARK: - Ручная метка на карте


struct MapPinSheet: View {
    var title: String
    var initial: CLLocationCoordinate2D?
    var onSave: (CLLocationCoordinate2D) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var position: MapCameraPosition = .userLocation(fallback: .automatic)
    @State private var pin: CLLocationCoordinate2D?

    var body: some View {
        NavigationStack {
            MapReader { proxy in
                Map(position: $position) {
                    if let pin { Marker(title, systemImage: "mappin", coordinate: pin).tint(Palette.coral) }
                    UserAnnotation()
                }
                .mapControls { MapUserLocationButton() }
                .onTapGesture { p in
                    if let c = proxy.convert(p, from: .local) { withAnimation(.snappy) { pin = c } }
                }
            }
            .ignoresSafeArea(edges: .bottom)
            .overlay(alignment: .bottom) {
                Text(pin == nil ? String(localized: "Нажмите на карту, чтобы поставить метку") : String(localized: "Можно нажать в другом месте, чтобы передвинуть"))
                    .font(.footnote.weight(.semibold)).padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                    .background(.ultraThinMaterial, in: Capsule()).padding(.bottom, DS.s32)
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { if let pin { onSave(pin) }; dismiss() }.disabled(pin == nil)
                }
            }
            .onAppear {
                if let initial {
                    pin = initial
                    position = .region(MKCoordinateRegion(center: initial, latitudinalMeters: 800, longitudinalMeters: 800))
                }
            }
        }
    }
}

struct PinTarget: Identifiable {
    var id: String { title }
    var title: String
    var initial: CLLocationCoordinate2D?
}

// MARK: - Счета | Цели

struct AccountsGoalsView: View {
    @State var tab: Int

    var body: some View {
        // Переключатель висит над контентом: список уходит под него за стекло, а не обрезается резко.
        Group {
            if tab == 0 { AccountsView() } else { GoalsView() }
        }
        // Переход к цели регистрируется здесь, вне условного содержимого: внутри переключаемой ветки ссылка не срабатывала.
        .navigationDestination(for: GoalRoute.self) { r in GoalDetailView(id: r.id) }
        .safeAreaInset(edge: .top, spacing: 0) {
            Segments(selection: $tab, items: [(0, String(localized: "Счета")), (1, String(localized: "Цели"))])
                .padding(.horizontal, DS.s16).padding(.vertical, DS.s8)
        }
    }
}
