import SwiftUI

// Живые сцены онбординга: каждая показывает, как работает приложение, а не просто значок.
// Обе темы: в светлой свет мягче, карточки белые с тенью. reduceMotion — без движения, сразу итог.

// MARK: - Фон: два медленных пятна света цвета слайда

struct OnboardingBackdrop: View {
    var tint: Color
    var tint2: Color
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        let light = scheme == .light
        ZStack {
            Palette.bg
            if reduceTransparency || Prefs.solid {
                LinearGradient(colors: [tint.opacity(light ? 0.18 : 0.32), .clear], startPoint: .top, endPoint: .center)
            } else {
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { ctx in
                    let t = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate
                    GeometryReader { geo in
                        let w = geo.size.width
                        ZStack {
                            Circle()
                                .fill(tint.opacity(light ? 0.30 : 0.55))
                                .frame(width: w * 1.15)
                                .offset(x: sin(t * 0.31) * w * 0.14, y: -geo.size.height * 0.32 + cos(t * 0.27) * 24)
                            Circle()
                                .fill(tint2.opacity(light ? 0.20 : 0.32))
                                .frame(width: w * 0.8)
                                .offset(x: w * 0.3 + cos(t * 0.23) * w * 0.12, y: -geo.size.height * 0.18 + sin(t * 0.35) * 30)
                        }
                        .frame(width: w, height: geo.size.height)
                        .blur(radius: 90)
                    }
                }
                // Низ спокойный: текст и кнопка на ровном фоне.
                LinearGradient(stops: [.init(color: .clear, location: 0.35), .init(color: Palette.bg, location: 0.72)],
                               startPoint: .top, endPoint: .bottom)
            }
        }
        .animation(.easeInOut(duration: 0.7), value: tint)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

// MARK: - Появление текста при каждом показе страницы

private struct Reveal: ViewModifier {
    var active: Bool
    var order: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 18)
            .blur(radius: shown ? 0 : 8)
            .onAppear { if active { show() } }
            .onChange(of: active) { _, on in
                if on { shown = false; show() }
            }
    }

    private func show() {
        if reduceMotion { shown = true; return }
        withAnimation(.spring(duration: 0.6, bounce: 0.18).delay(0.12 + Double(order) * 0.08)) { shown = true }
    }
}

extension View {
    /// Текст слайда въезжает снизу из размытия — каждый раз, когда страницу показывают.
    func onboardingReveal(_ active: Bool, _ order: Int) -> some View { modifier(Reveal(active: active, order: order)) }
}

// MARK: - Сцена по номеру слайда

struct OnboardingStage: View {
    var index: Int
    var tint: Color
    var tint2: Color
    var currency: String
    var active: Bool

    var body: some View {
        Group {
            switch index {
            case 0: LogScene(tint: tint, currency: currency, active: active)
            case 1: BudgetScene(tint: tint, tint2: tint2, currency: currency, active: active)
            default: PrivacyScene(tint: tint, tint2: tint2, active: active)
            }
        }
        .frame(width: 300, height: 290)
        .accessibilityHidden(true)
    }
}

/// Карточка сцены: белая с тенью в светлой теме, приподнятая в тёмной.
private struct SceneCard: ViewModifier {
    var radius: CGFloat
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(Palette.card)
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Palette.ink.opacity(scheme == .light ? 0.05 : 0.08), lineWidth: 1))
                .shadow(color: .black.opacity(scheme == .light ? 0.10 : 0.35), radius: scheme == .light ? 14 : 18, y: 6)
        )
    }
}

private extension View {
    func sceneCard(_ radius: CGFloat = DS.rL) -> some View { modifier(SceneCard(radius: radius)) }
}

/// Значок на орбите: светится, когда «работает».
private struct OrbitBadge: View {
    var symbol: String
    var tint: Color
    var on: Bool
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(on ? Palette.onInk : Palette.ink.opacity(0.7))
            .frame(width: 36, height: 36)
            .background(Circle().fill(on ? Palette.ink : Palette.card))
            .overlay(Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 1))
            .shadow(color: tint.opacity(on ? 0.6 : 0), radius: 12)
            .scaleEffect(on ? 1.12 : 1)
            .animation(.spring(duration: 0.45, bounce: 0.4), value: on)
    }
}

// MARK: 1. Записывай за секунду

private struct LogScene: View {
    var tint: Color
    var currency: String
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Entry: Identifiable, Equatable {
        let id = UUID()
        var symbol: String
        var color: Color
        var name: String
        var amount: Double
    }

    /// Способ записи · что набирается · какая трата получается.
    private var steps: [(method: String, phrase: String, entry: Entry)] {
        [
            ("plus.forwardslash.minus", String(localized: "кофе 4,50"), Entry(symbol: "cup.and.saucer.fill", color: Palette.amber, name: String(localized: "Кофе"), amount: 4.5)),
            ("mic.fill", String(localized: "такси 25"), Entry(symbol: "car.fill", color: Palette.sky, name: String(localized: "Такси"), amount: 25)),
            ("doc.text.viewfinder", String(localized: "продукты 82"), Entry(symbol: "cart.fill", color: Palette.income, name: String(localized: "Продукты"), amount: 82)),
            ("wave.3.right", "", Entry(symbol: "cup.and.saucer.fill", color: Palette.amber, name: String(localized: "Кофе"), amount: 3.2)),
        ]
    }
    private let methods = ["plus.forwardslash.minus", "mic.fill", "doc.text.viewfinder", "wave.3.right"]

    @State private var step = 0
    @State private var typed = 0
    @State private var rows: [Entry] = []
    @State private var flash = false

    var body: some View {
        ZStack {
            // Орбита способов записи.
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !active)) { ctx in
                let spin = reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate * 0.12
                ZStack {
                    Circle()
                        .stroke(Palette.ink.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [3, 7]))
                        .frame(width: 272, height: 272)
                        .rotationEffect(.radians(spin))
                    ForEach(methods.indices, id: \.self) { i in
                        let a = spin + Double(i) * .pi / 2 - .pi / 4
                        OrbitBadge(symbol: methods[i], tint: tint, on: active && i == step)
                            .offset(x: cos(a) * 136, y: sin(a) * 136)
                    }
                }
            }

            VStack(spacing: DS.s10) {
                field
                VStack(spacing: DS.s6) {
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, e in
                        row(e, newest: i == 0)
                            .scaleEffect(1 - CGFloat(i) * 0.05)
                            .opacity(1 - Double(i) * 0.28)
                            .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.9)),
                                                    removal: .opacity.combined(with: .scale(scale: 0.8))))
                    }
                }
                .frame(height: 140, alignment: .top)
            }
            .frame(width: 210)
            .offset(y: 24)
        }
        .task(id: active) { await run() }
    }

    private var field: some View {
        let s = steps[step]
        return HStack(spacing: DS.s6) {
            Image(systemName: s.method)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 22)
            if s.phrase.isEmpty {
                // Оплата телефоном: вместо текста — карта и волны.
                Image(systemName: "creditcard.fill").font(.system(size: 18, weight: .semibold)).foregroundStyle(Palette.ink)
                Image(systemName: "wave.3.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(tint)
                    .symbolEffect(.variableColor.iterative, options: .repeat(.continuous), isActive: active && !reduceMotion)
                Spacer(minLength: 0)
            } else {
                Text(String(s.phrase.prefix(typed)))
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Rectangle().fill(tint).frame(width: 2, height: 20)
                    .opacity(typed < s.phrase.count ? 1 : 0)
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, DS.s14)
        .frame(height: 50)
        .sceneCard(DS.rL)
        .overlay(
            RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                .stroke(tint.opacity(flash ? 0.9 : 0), lineWidth: 2)
        )
    }

    private func row(_ e: Entry, newest: Bool) -> some View {
        HStack(spacing: DS.s10) {
            CategoryIcon(symbol: e.symbol, color: e.color, size: 30)
            Text(e.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
            Spacer(minLength: DS.s4)
            Text("−" + Money.format(e.amount * rate, currency))
                .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.7)
            if newest {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.income)
                    .symbolEffect(.bounce, value: flash)
            }
        }
        .padding(.horizontal, DS.s10)
        .frame(height: 44)
        .sceneCard(DS.rM)
    }

    /// Суммы примера в масштабе выбранной валюты.
    private var rate: Double {
        let r = FXRates.fallback[currency] ?? 1
        return r < 3 ? 1 : OnboardingView.round2(r)
    }

    private func run() async {
        guard active else { return }
        if reduceMotion {
            step = 0; typed = steps[0].phrase.count
            rows = [steps[2].entry, steps[1].entry, steps[0].entry]
            return
        }
        rows = []; step = 0; typed = 0
        try? await Task.sleep(nanoseconds: 350_000_000)
        var i = 0
        while !Task.isCancelled {
            let s = steps[i % steps.count]
            withAnimation(.snappy) { step = i % steps.count; typed = 0 }
            if s.phrase.isEmpty {
                try? await Task.sleep(nanoseconds: 1_100_000_000)
            } else {
                for k in 1...s.phrase.count {
                    try? await Task.sleep(nanoseconds: 85_000_000)
                    if Task.isCancelled { return }
                    typed = k
                }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            if Task.isCancelled { return }
            withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
                rows.insert(s.entry, at: 0)
                if rows.count > 3 { rows.removeLast() }
                flash.toggle()
            }
            try? await Task.sleep(nanoseconds: 1_300_000_000)
            i += 1
        }
    }
}

// MARK: 2. Видно, сколько можно тратить

private struct BudgetScene: View {
    var tint: Color
    var tint2: Color
    var currency: String
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var fill = 0.0
    @State private var perDay = 0.0
    @State private var bars = false
    @State private var chip = false

    private let days: [Double] = [0.45, 0.8, 0.35, 1.0, 0.55, 0.3, 0.65]
    private let pace = 0.72

    private var target: Double {
        let r = FXRates.fallback[currency] ?? 1
        return r < 3 ? 12 : OnboardingView.round2(12 * r)
    }

    var body: some View {
        VStack(spacing: DS.s16) {
            ZStack {
                Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 16)
                Circle().trim(from: 0, to: fill)
                    .stroke(AngularGradient(colors: [tint2, tint, tint2], center: .center),
                            style: StrokeStyle(lineWidth: 16, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.45), radius: 12)
                // Блик бежит по заполненной части.
                TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !active || fill == 0)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.4) / 2.4
                    let head = max(0.05, fill * t)
                    Circle().trim(from: max(0, head - 0.05), to: head)
                        .stroke(Color.white.opacity(reduceMotion ? 0 : 0.7), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .blur(radius: 1.5)
                }
                // Засечка темпа: где стоило бы быть сегодня.
                Capsule().fill(Palette.ink).frame(width: 3, height: 24)
                    .offset(y: -80)
                    .rotationEffect(.degrees(pace * 360))
                    .opacity(fill > 0 ? 1 : 0)
                VStack(spacing: 2) {
                    Text(String(localized: "В день можно")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                    Text(Money.format(perDay, currency))
                        .font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText(value: perDay))
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
                .frame(width: 112)
            }
            .frame(width: 160, height: 160)
            .overlay(alignment: .topTrailing) {
                Text(verbatim: "−18%")
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(Palette.onInk)
                    .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
                    .background(Capsule().fill(Palette.ink))
                    .shadow(color: .black.opacity(0.2), radius: 8, y: 3)
                    .offset(x: 34, y: -6)
                    .scaleEffect(chip ? 1 : 0.3, anchor: .bottomLeading)
                    .opacity(chip ? 1 : 0)
            }

            // Неделя: столбики растут по очереди, пунктир — обычный день.
            HStack(alignment: .bottom, spacing: DS.s8) {
                ForEach(days.indices, id: \.self) { i in
                    let over = days[i] > 0.9
                    Capsule()
                        .fill(over ? Palette.coral : (i == days.count - 1 ? tint : Palette.ink.opacity(0.22)))
                        .frame(width: 16, height: bars ? 54 * days[i] : 4)
                        .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.35).delay(Double(i) * 0.06), value: bars)
                }
            }
            .frame(height: 56, alignment: .bottom)
            .overlay(alignment: .bottom) {
                Rectangle()
                    .stroke(Palette.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                    .frame(height: 1)
                    .offset(y: -54 * 0.62)
                    .opacity(bars ? 1 : 0)
            }
            .padding(.horizontal, DS.s16).padding(.vertical, DS.s10)
            .sceneCard(DS.rL)
        }
        .task(id: active) { await run() }
    }

    private func run() async {
        guard active else { return }
        if reduceMotion { fill = 0.68; perDay = target; bars = true; chip = true; return }
        fill = 0; perDay = 0; bars = false; chip = false
        try? await Task.sleep(nanoseconds: 250_000_000)
        withAnimation(.easeOut(duration: 1.2)) { fill = 0.68 }
        bars = true
        for k in 1...12 {
            try? await Task.sleep(nanoseconds: 70_000_000)
            if Task.isCancelled { return }
            withAnimation(.snappy) { perDay = (target * Double(k) / 12).rounded() }
        }
        try? await Task.sleep(nanoseconds: 200_000_000)
        withAnimation(.spring(duration: 0.5, bounce: 0.45)) { chip = true }
    }
}

// MARK: 3. Всё остаётся на iPhone

/// Уголки Face ID вокруг значка.
private struct ScanCorners: Shape {
    var length: CGFloat = 22
    func path(in r: CGRect) -> Path {
        var p = Path()
        let l = length
        p.move(to: CGPoint(x: r.minX, y: r.minY + l)); p.addLine(to: CGPoint(x: r.minX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX + l, y: r.minY))
        p.move(to: CGPoint(x: r.maxX - l, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + l))
        p.move(to: CGPoint(x: r.maxX, y: r.maxY - l)); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: r.maxX - l, y: r.maxY))
        p.move(to: CGPoint(x: r.minX + l, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY - l))
        return p
    }
}

private struct PrivacyScene: View {
    var tint: Color
    var tint2: Color
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var scan = 0.0
    @State private var scanning = false
    @State private var unlocked = false

    private let badges = ["icloud.fill", "faceid", "tablecells.fill"]

    /// Волны защиты и бейджи на орбите — отдельно, чтобы компилятор быстро разбирал выражение.
    private func orbit(_ t: Double) -> some View {
        ZStack {
            wave(t, 0)
            wave(t, 1)
            Circle()
                .stroke(Palette.ink.opacity(0.10), style: StrokeStyle(lineWidth: 1, dash: [3, 7]))
                .frame(width: 250, height: 250)
            ForEach(badges.indices, id: \.self) { i in
                badge(t, i)
            }
        }
    }

    private func wave(_ t: Double, _ k: Int) -> some View {
        let ph: Double = (t / 3.2 + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
        let size: CGFloat = 150 + 140 * CGFloat(ph)
        let alpha: Double = reduceMotion ? 0 : 0.35 * (1 - ph)
        return Circle().stroke(tint.opacity(alpha), lineWidth: 2).frame(width: size, height: size)
    }

    private func badge(_ t: Double, _ i: Int) -> some View {
        let a: Double = t * 0.18 + Double(i) * 2 * .pi / 3 - .pi / 2
        let x: CGFloat = CGFloat(cos(a) * 125)
        let y: CGFloat = CGFloat(sin(a) * 125)
        return OrbitBadge(symbol: badges[i], tint: tint, on: unlocked && i == 1).offset(x: x, y: y)
    }

    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !active)) { ctx in
                orbit(reduceMotion ? 0 : ctx.date.timeIntervalSinceReferenceDate)
            }

            ZStack {
                Circle().fill(tint.opacity(0.16)).frame(width: 128, height: 128)
                Circle().fill(Palette.card).frame(width: 104, height: 104)
                    .shadow(color: tint.opacity(0.35), radius: 18)
                Image(systemName: unlocked ? "checkmark.shield.fill" : "lock.shield.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(unlocked ? AnyShapeStyle(Palette.income) : AnyShapeStyle(LinearGradient(colors: [tint, tint2], startPoint: .top, endPoint: .bottom)))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: unlocked)
                ScanCorners()
                    .stroke(unlocked ? Palette.income : Palette.ink.opacity(0.7), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    .frame(width: 164, height: 164)
                    .scaleEffect(scanning ? 0.94 : 1)
                // Луч скана.
                Capsule()
                    .fill(LinearGradient(colors: [.clear, tint, .clear], startPoint: .leading, endPoint: .trailing))
                    .frame(width: 140, height: 3)
                    .shadow(color: tint, radius: 6)
                    .offset(y: -66 + 132 * scan)
                    .opacity(scanning ? 1 : 0)
            }
        }
        .task(id: active) { await run() }
    }

    private func run() async {
        guard active else { return }
        if reduceMotion { unlocked = true; return }
        while !Task.isCancelled {
            unlocked = false; scan = 0
            withAnimation(.easeInOut(duration: 0.3)) { scanning = true }
            try? await Task.sleep(nanoseconds: 300_000_000)
            withAnimation(.easeInOut(duration: 0.8).repeatCount(2, autoreverses: true)) { scan = 1 }
            try? await Task.sleep(nanoseconds: 1_650_000_000)
            if Task.isCancelled { return }
            withAnimation(.easeOut(duration: 0.25)) { scanning = false }
            withAnimation(.spring(duration: 0.5, bounce: 0.4)) { unlocked = true }
            try? await Task.sleep(nanoseconds: 2_600_000_000)
        }
    }
}
