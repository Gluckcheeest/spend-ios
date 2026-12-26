import SwiftUI
import Charts

// MARK: - Долги: весы

/// Кто кому должен — одной полосой: тяжёлая сторона опускается.
struct DebtScale: View {
    @Environment(SpendStore.self) private var store
    var owedToMe: Double
    var iOwe: Double
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Итог долгов: на сколько вы в плюсе или минусе и ровная полоса долей — без «весов», которые читались как сломанная линия.
    var body: some View {
        let sum = owedToMe + iOwe
        if sum > 0 {
            let share = owedToMe / sum
            let net = owedToMe - iOwe
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack(alignment: .firstTextBaseline) {
                    Text(net >= 0 ? String(localized: "В плюсе") : String(localized: "В минусе"))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                    Spacer()
                    Text((net >= 0 ? "+" : "−") + Money.format(abs(net), store.data.base))
                        .font(.system(.headline, design: .rounded).weight(.bold)).monospacedDigit()
                        .foregroundStyle(net >= 0 ? Palette.income : Palette.coral)
                        .moneyPrivacy(store.hide)
                }
                GeometryReader { g in
                    HStack(spacing: 3) {
                        Capsule().fill(Palette.income).frame(width: max(8, (g.size.width - 3) * (shown ? share : 0.5)))
                        Capsule().fill(Palette.coral)
                    }
                }
                .frame(height: 8)
                HStack {
                    Text(verbatim: "\(Int((share * 100).rounded()))%").foregroundStyle(Palette.income)
                    Spacer()
                    Text(verbatim: "\(100 - Int((share * 100).rounded()))%").foregroundStyle(Palette.coral)
                }
                .font(.caption.weight(.semibold)).monospacedDigit()
            }
            .card(padding: 14, radius: 22)
            .onAppear {
                if reduceMotion { shown = true } else { withAnimation(.spring(duration: 0.7, bounce: 0.2).delay(0.15)) { shown = true } }
            }
        }
    }
}

// MARK: - Цели: путь

/// Как шли к цели и куда надо прийти: сплошная линия — накоплено, пунктир — путь до срока.
struct GoalPathCard: View {
    var goal: Goal

    private var points: [(Date, Double)] {
        var sum = 0.0
        var out: [(Date, Double)] = [(goal.createdAt, 0)]
        for c in goal.contributions.sorted(by: { $0.date < $1.date }) {
            sum += c.amount
            out.append((c.date, sum))
        }
        out.append((Date(), sum))
        return out
    }

    @State private var scrub: Date?

    var body: some View {
        if goal.contributions.count >= 2 || goal.deadline != nil {
            let tint = Color(hex: goal.colorHex)
            VStack(alignment: .leading, spacing: DS.s12) {
                Text(String(localized: "Путь к цели")).font(.headline)
                Chart {
                    ForEach(Array(points.enumerated()), id: \.offset) { _, p in
                        AreaMark(x: .value("d", p.0), y: .value("v", p.1))
                            .foregroundStyle(LinearGradient(colors: [tint.opacity(0.3), tint.opacity(0)], startPoint: .top, endPoint: .bottom))
                            .interpolationMethod(.stepEnd)
                        LineMark(x: .value("d", p.0), y: .value("v", p.1), series: .value("s", "saved"))
                            .foregroundStyle(tint).lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                            .interpolationMethod(.stepEnd)
                    }
                    if let dl = goal.deadline, dl > Date(), !goal.isReached {
                        LineMark(x: .value("d", Date()), y: .value("v", goal.saved), series: .value("s", "plan"))
                            .foregroundStyle(Palette.muted).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        LineMark(x: .value("d", dl), y: .value("v", goal.target), series: .value("s", "plan"))
                            .foregroundStyle(Palette.muted).lineStyle(StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                        PointMark(x: .value("d", dl), y: .value("v", goal.target))
                            .foregroundStyle(tint).symbolSize(80)
                    }
                    RuleMark(y: .value("v", goal.target))
                        .foregroundStyle(Palette.ink.opacity(0.15)).lineStyle(StrokeStyle(lineWidth: 1, dash: [2, 4]))
                    if let at = scrub, let hit = points.last(where: { $0.0 <= at }) ?? points.first {
                        RuleMark(x: .value("d", hit.0)).foregroundStyle(Palette.ink.opacity(0.28)).lineStyle(StrokeStyle(lineWidth: 1))
                            .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ScrubCallout(title: DayFormat.dayMonth(hit.0), value: Money.format(hit.1, goal.currency))
                            }
                        PointMark(x: .value("d", hit.0), y: .value("v", hit.1)).foregroundStyle(tint).symbolSize(70)
                    }
                }
                .chartXSelection(value: $scrub)
                .haptic(.selection, trigger: scrub.flatMap { at in points.lastIndex { $0.0 <= at } })
                .chartYAxis(.hidden)
                .chartXAxis { AxisMarks(values: .automatic(desiredCount: 3)) { AxisValueLabel(format: .dateTime.month(.abbreviated)).foregroundStyle(Palette.muted) } }
                .frame(height: DS.chartS)
                .reveal()
            }
            .card()
        }
    }
}

// MARK: - Новая трата «загорается» в списке

struct NewRowFlash: View {
    var id: UUID
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
            .fill(Palette.accent.opacity(on ? 0.22 : 0))
            .padding(-DS.s8)
            .allowsHitTesting(false)
            .onAppear { if Pulse.lastID == id, Date().timeIntervalSince(Pulse.at) < 2 { flash() } }
            .onReceive(NotificationCenter.default.publisher(for: Pulse.notification)) { _ in if Pulse.lastID == id { flash() } }
    }

    private func flash() {
        guard !reduceMotion else { return }
        on = true
        withAnimation(.easeOut(duration: 1.4).delay(0.25)) { on = false }
    }
}

// MARK: - Бюджет: доля и порог 80 %

extension AppData {
    var budgetShare: Double? {
        guard let b = budget, b > 0 else { return nil }
        return familySpent(mode: settings.familyHomeMode) / b
    }
}

// MARK: - Празднование «месяц в бюджете»

struct ConfettiBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    private let colors: [Color] = [Palette.accent, Palette.accent3, Palette.accent2, Palette.ink]

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                guard !reduceMotion, t < 1.3 else { return }
                let fade = max(0, 1 - t / 1.3)
                for i in 0..<80 {
                    let a = Double(i) * 2.399963
                    let speed = 150 + Double((i * 37) % 190)
                    let x = size.width / 2 + cos(a) * speed * t
                    let y = size.height * 0.3 + sin(a) * speed * t + 300 * t * t
                    let r = 3 + Double(i % 4)
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * 1.7)), with: .color(colors[i % colors.count].opacity(fade)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Раз в месяц, в первые дни: если прошлый месяц закрыт в бюджете — короткий праздник и итог.
struct MonthWin: ViewModifier {
    @Environment(SpendStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("monthWinShown") private var shownKey = ""
    @State private var saved: Double?
    @State private var burst = false

    func body(content: Content) -> some View {
        content
            .onAppear(perform: check)
            .sheet(item: Binding(get: { saved.map(WinAmount.init) }, set: { if $0 == nil { saved = nil } })) { w in
                ZStack {
                    VStack(spacing: DS.s16) {
                        ZStack {
                            ProgressRing(progress: burst ? 1 : 0.7, lineWidth: 16, tint: Palette.accent, tint2: Palette.accent3)
                            Image(systemName: "checkmark").font(.system(.largeTitle, weight: .bold)).foregroundStyle(Palette.ink)
                                .symbolEffect(.bounce, value: burst)
                        }
                        .frame(width: 120, height: 120)
                        .padding(.top, DS.s24)
                        Text(String(localized: "Месяц в бюджете")).font(.system(.title2, design: .rounded, weight: .bold))
                        BigAmount(value: w.value, currency: store.data.base, size: 48, color: Palette.income)
                        Text(String(localized: "Столько осталось от бюджета прошлого месяца"))
                            .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                        Spacer(minLength: 0)
                        PrimaryButton(title: String(localized: "Отлично")) { saved = nil }
                        ShareLink(item: String(localized: "Закрыл месяц в бюджете: осталось \(Money.format(w.value, store.data.base)). Считаю траты в Embera.")) {
                            Label(String(localized: "Поделиться"), systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        }
                    }
                    .padding(DS.s24)
                    if burst && !reduceMotion { ConfettiBurst() }
                }
                .presentationDetents([.medium])
                
                .themedSheet(Palette.indigo)
                .onAppear {
                    withAnimation(.spring(duration: 0.8, bounce: 0.35).delay(0.3)) { burst = true }
                }
                .haptic(.success, trigger: burst)
            }
    }

    private struct WinAmount: Identifiable { let value: Double; var id: Double { value } }

    private func check() {
        let d = store.data
        let cal = Cal.current, now = Date()
        let forced = DebugFlags.args.contains("-win")
        guard forced || cal.component(.day, from: now) <= 7,
              let b = d.budget, b > 0,
              let prev = cal.date(byAdding: .month, value: -1, to: now),
              let interval = cal.dateInterval(of: .month, for: prev) else { return }
        let key = "\(cal.component(.year, from: prev))-\(cal.component(.month, from: prev))"
        guard forced || shownKey != key else { return }
        let spent = d.spent(in: interval)
        if forced { shownKey = key; saved = max(b - spent, b * 0.18); return }
        guard spent > 0, spent <= b else { return }
        shownKey = key
        saved = b - spent
    }
}
