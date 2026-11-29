import SwiftUI

// MARK: - Карточка

/// Контент лежит на сплошной поверхности: стекло оставлено слою управления.
struct CardStyle: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = 28
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        // Кромка светлее сверху: карточка читается как приподнятая плоскость, без тени и стекла.
        let rim = LinearGradient(colors: [Palette.ink.opacity(scheme == .dark ? 0.12 : 0.06), Palette.ink.opacity(0.03)], startPoint: .top, endPoint: .bottom)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(Palette.card).overlay(shape.strokeBorder(rim, lineWidth: 1))
                .shadow(color: .black.opacity(scheme == .dark ? 0 : 0.05), radius: 14, y: 6))
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 28) -> some View { modifier(CardStyle(padding: padding, radius: radius)) }

    /// Скрывает суммы размытием (долгое нажатие на главной).
    func moneyPrivacy(_ hidden: Bool) -> some View {
        self.contentTransition(.numericText()).blur(radius: hidden ? 9 : 0).animation(.easeInOut(duration: 0.25), value: hidden)
    }
}

// MARK: - Иконки

struct CategoryIcon: View {
    var symbol: String
    var color: Color
    var size: CGFloat = 44
    var badge: String? = nil
    @Environment(\.iconStyle) private var style
    @Environment(\.squareIcons) private var square

    private var shape: AnyShape { square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)) : AnyShape(Circle()) }

    var body: some View {
        ZStack {
            switch style {
            case 1:
                shape.fill(color)
                Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(.white)
            case 2:
                shape.fill(.ultraThinMaterial)
                shape.fill(LinearGradient(colors: [color.opacity(0.45), color.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing))
                shape.stroke(Color.white.opacity(0.25), lineWidth: 1).padding(0.5)
                Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold)).foregroundStyle(.white)
            case 3:
                shape.stroke(color, lineWidth: max(1.5, size * 0.04)).padding(max(0.75, size * 0.02))
                Image(systemName: symbol).font(.system(size: size * 0.4, weight: .regular)).foregroundStyle(color)
            case 4:
                shape.fill(LinearGradient(colors: [color, color.opacity(0.55)], startPoint: .top, endPoint: .bottom))
                    .shadow(color: color.opacity(0.5), radius: size * 0.15)
                Image(systemName: symbol).font(.system(size: size * 0.44, weight: .bold)).foregroundStyle(.white)
            default:
                // Тёплая нейтральная плитка с лёгким оттенком категории: цвет узнаётся, но не кричит.
                shape.fill(Palette.cardHi.mix(with: color, by: 0.2))
                shape.stroke(Palette.ink.opacity(0.06), lineWidth: 1)
                Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold))
                    .symbolRenderingMode(.hierarchical).foregroundStyle(color.mix(with: Palette.ink, by: 0.12))
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottomTrailing) {
            if let badge {
                Image(systemName: badge)
                    .font(.system(size: size * 0.2, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: size * 0.4, height: size * 0.4)
                    .background(Circle().fill(Palette.cardHi))
                    .overlay(Circle().strokeBorder(Palette.bg, lineWidth: 2))
                    .offset(x: 3, y: 3)
            }
        }
    }
}

struct GlassButton: View {
    var symbol: String
    var size: CGFloat = 44
    var tint: Color = Palette.ink
    /// Что услышит VoiceOver; для типовых значков подставляется само.
    var label: String? = nil
    var action: () -> Void

    private var spoken: String {
        if let label { return label }
        switch symbol {
        case "xmark": return String(localized: "Закрыть")
        case "plus": return String(localized: "Добавить")
        case "chevron.left": return String(localized: "Назад")
        case "gearshape.fill": return String(localized: "Настройки")
        case "eye", "eye.fill", "eye.slash", "eye.slash.fill": return String(localized: "Скрыть суммы")
        case "ellipsis": return String(localized: "Ещё")
        default: return symbol
        }
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size * 0.38, weight: .semibold))
                .foregroundStyle(tint)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: size, height: size)
                .glass(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(spoken)
    }
}

/// Нажатие: кнопка упруго проседает и возвращается с лёгким отскоком.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(configuration.isPressed ? DS.Motion.press : DS.Motion.release, value: configuration.isPressed)
    }
}

/// Основная кнопка: по умолчанию монохромная (цвет текста на фоне), цвет — только там, где он что-то значит.
struct PrimaryButton: View {
    var title: String
    var tint: Color? = nil
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(tint == nil ? Palette.onInk : Color.black)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Capsule().fill(tint ?? Palette.ink))
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Крупная сумма с серыми копейками

struct BigAmount: View {
    var value: Double
    var currency: String
    var size: CGFloat = 52
    var color: Color = Palette.ink
    /// Цифры «докручиваются» до нового значения; при первом показе крупная сумма набегает с нуля.
    var roll = true
    /// Крупная сумма растёт вместе с системным размером текста.
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1
    @State private var appeared = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let rolling = roll && !reduceMotion
        let countUp = rolling && size >= 36
        RollingAmount(value: countUp && !appeared ? 0 : value, currency: currency, size: size * min(scale, 1.35), color: color)
            .animation(rolling ? .spring(duration: 0.55, bounce: 0) : nil, value: value)
            .onAppear {
                guard !appeared else { return }
                if countUp { withAnimation(.easeOut(duration: 0.9).delay(0.12)) { appeared = true } } else { appeared = true }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Money.format(value, currency))
    }
}

/// Сумма, которая умеет плавно пересчитываться: SwiftUI подставляет промежуточные значения.
private struct RollingAmount: View, Animatable {
    var value: Double
    var currency: String
    var size: CGFloat
    var color: Color

    var animatableData: Double {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        let p = Money.parts(value)
        let first = Money.symbolFirst(currency)
        HStack(alignment: .firstTextBaseline, spacing: DS.s2) {
            if first {
                Text(Money.symbol(currency))
                    .font(.system(size: size * 0.6, weight: .bold, design: Prefs.fontDesign))
                    .foregroundStyle(color.opacity(0.42))
            }
            Text(p.whole)
                .font(.system(size: size, weight: .bold, design: Prefs.fontDesign))
                .monospacedDigit()
                .foregroundStyle(color)
            Text(p.cents)
                .font(.system(size: size * 0.5, weight: .bold, design: Prefs.fontDesign))
                .monospacedDigit()
                .foregroundStyle(color.opacity(0.42))
            if !first {
                Text(" " + Money.symbol(currency))
                    .font(.system(size: size * 0.5, weight: .bold, design: Prefs.fontDesign))
                    .foregroundStyle(color.opacity(0.42))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
    }
}

// MARK: - Кольцо прогресса

struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 16
    var tint: Color = Palette.accent
    /// Второй тон в начале дуги; без него — тот же цвет, но прозрачнее.
    var tint2: Color? = nil
    var track: Color = Palette.ink.opacity(0.07)
    @State private var drawn = false
    /// Блик, который один раз пробегает по дуге: после отрисовки и после каждой записанной траты.
    @State private var sheen: CGFloat = 0
    @State private var sheenOn = false
    @State private var kick = false
    @State private var wiggle = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var big: Bool { lineWidth >= 14 }

    var body: some View {
        let p = drawn ? max(0.001, min(progress, 1)) : 0.001
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: p)
                .stroke(AngularGradient(colors: [tint2 ?? tint.opacity(0.6), tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.01, p))),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // Свечение только у большого кольца — фирменная деталь главной.
                .shadow(color: tint.opacity(big ? 0.45 : 0), radius: kick ? 22 : 12)
            if big {
                Circle()
                    .trim(from: max(0, sheen - 0.09), to: max(0.001, sheen))
                    .stroke(Color.white.opacity(sheenOn ? 0.6 : 0), style: StrokeStyle(lineWidth: lineWidth * 0.42, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .blur(radius: 2.5)
                    .blendMode(.plusLighter)
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(kick ? 1.035 : 1)
        .keyframeAnimator(initialValue: 0.0, trigger: wiggle) { v, angle in
            v.rotationEffect(.degrees(angle))
        } keyframes: { _ in
            KeyframeTrack {
                SpringKeyframe(-4, duration: 0.08)
                SpringKeyframe(4, duration: 0.1)
                SpringKeyframe(-2.5, duration: 0.1)
                SpringKeyframe(0, duration: 0.2)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Pulse.overNotification)) { _ in
            if big, !reduceMotion { wiggle += 1 }
        }
        .animation(.spring(duration: 0.9), value: progress)
        .onAppear {
            guard !drawn else { return }
            if reduceMotion { drawn = true } else {
                withAnimation(.spring(duration: 1.0).delay(0.1)) { drawn = true }
                runSheen(after: 0.95)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: Pulse.notification)) { _ in
            guard big, !reduceMotion else { return }
            withAnimation(.spring(duration: 0.22)) { kick = true }
            withAnimation(.spring(duration: 0.7, bounce: 0.5).delay(0.22)) { kick = false }
            runSheen(after: 0.3)
        }
    }

    private func runSheen(after delay: Double) {
        guard big else { return }
        let end = CGFloat(max(0.05, min(progress, 1)))
        sheen = 0
        sheenOn = false
        withAnimation(.easeIn(duration: 0.15).delay(delay)) { sheenOn = true }
        withAnimation(.easeInOut(duration: 0.85).delay(delay)) { sheen = end }
        withAnimation(.easeOut(duration: 0.35).delay(delay + 0.75)) { sheenOn = false }
    }
}

// MARK: - Пустое состояние

struct EmptyState: View {
    var symbol: String
    var title: String
    var subtitle: String
    var tint: Color = Palette.accent
    var button: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: DS.s14) {
            if Variant.of("empty") == "B" {
                GhostRows(symbol: symbol, tint: tint).padding(.bottom, DS.s8)
            } else {
            ZStack {
                Circle().fill(RadialGradient(colors: [tint.opacity(0.22), .clear], center: .center, startRadius: 6, endRadius: 78)).frame(width: 156, height: 156)
                    .phaseAnimator([0.75, 1.0]) { v, o in v.opacity(o).scaleEffect(0.92 + o * 0.08) } animation: { _ in .easeInOut(duration: 2.4) }
                RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(Palette.cardHi.mix(with: tint, by: 0.2)).frame(width: 84, height: 84)
                    .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(Palette.ink.opacity(0.08)))
                Image(systemName: symbol).font(.system(.largeTitle, weight: .semibold)).foregroundStyle(tint).bounceOnAppear()
            }
            .padding(.bottom, DS.s6)
            }
            Text(title).font(.system(.title3, design: .rounded).weight(.bold))
            Text(subtitle).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
            if let button, let action {
                Button(action: action) {
                    Text(button)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .padding(.horizontal, DS.s24).padding(.vertical, DS.s12)
                        .background(Capsule().fill(Palette.ink))
                        .foregroundStyle(Palette.onInk)
                }
                .buttonStyle(PressStyle())
                .padding(.top, DS.s4)
            }
        }
        .padding(DS.s32)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Чип

struct Chip: View {
    var title: String
    var symbol: String? = nil
    var active = false
    var tint: Color = Palette.accent

    var body: some View {
        HStack(spacing: DS.s6) {
            if let symbol { Image(systemName: symbol).font(.system(.footnote, weight: .semibold)) }
            Text(title).font(.system(.subheadline, design: .rounded).weight(.medium)).lineLimit(1)
        }
        .padding(.horizontal, DS.s14)
        .frame(height: 38)
        // Активный чип — монохромный: цвет остаётся за значками категорий и цифрами.
        .foregroundStyle(active ? Palette.onInk : Palette.ink.opacity(0.85))
        .background(Capsule().fill(active ? Palette.ink : Palette.ink.opacity(0.08)))
        .animation(.spring(duration: 0.3, bounce: 0.3), value: active)
    }
}

// MARK: - Строка операции

struct TxnRow: View {
    @Environment(SpendStore.self) private var store
    var txn: Txn
    var showDate = false
    @Environment(\.zoomNS) private var zoomNS

    var body: some View { core.background(NewRowFlash(id: txn.id)) }

    @ViewBuilder private var core: some View {
        let d = store.data
        HStack(spacing: DS.s14) {
            CategoryIcon(symbol: d.symbol(of: txn), color: Color(hex: d.color(of: txn)), size: 46,
                         badge: txn.source.isAutomatic ? txn.source.symbol : nil)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(d.title(of: txn)).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1)
                Text(subtitle(d)).font(.footnote).foregroundStyle(Palette.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: DS.s4) {
                Text(Money.signed(txn.amount, txn.currency, kind: txn.kind))
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(txn.kind == .income ? Palette.income : Palette.ink)
                    .moneyPrivacy(store.hide)
                if txn.currency != d.base {
                    Text("≈ " + Money.format(d.baseAmount(txn), d.base))
                        .font(.caption).foregroundStyle(Palette.muted)
                        .moneyPrivacy(store.hide)
                }
            }
        }
        .contentShape(Rectangle())
        .zoomSource(txn.id, in: zoomNS)
        .accessibilityElement(children: .combine)
    }

    private func subtitle(_ d: AppData) -> String {
        var parts: [String] = []
        if txn.kind != .transfer {
            if !txn.merchant.isEmpty, let c = d.category(txn.categoryID) { parts.append(c.name) }
            if !txn.note.isEmpty && d.title(of: txn) != txn.note { parts.append(txn.note) }
        }
        if showDate { parts.append(DayFormat.chip(txn.date)) } else { parts.append(DayFormat.time(txn.date)) }
        if parts.count == 1, txn.kind != .transfer, let a = d.account(txn.accountID) { parts.insert(a.name, at: 0) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Свайп для подтверждения

struct SwipeToConfirm: View {
    var title: String
    var tint: Color = Palette.control
    var enabled: Bool = true
    var onConfirm: () -> Void

    @State private var offset: CGFloat = 0
    @State private var done = false
    @State private var shimmer = false

    var body: some View {
        GeometryReader { geo in
            let knob: CGFloat = 60
            let maxX = geo.size.width - knob - 8
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.ink.opacity(0.07))
                Capsule().fill(Palette.ink.opacity(0.12)).frame(width: offset + knob + 8)
                HStack {
                    Spacer()
                    Text(done ? String(localized: "Готово") : title)
                        .font(.system(.headline, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .foregroundStyle(Palette.ink.opacity(enabled ? 0.85 : 0.35))
                    Image(systemName: "chevron.right.2")
                        .font(.system(.subheadline, weight: .bold))
                        .foregroundStyle(Palette.ink.opacity(enabled ? (shimmer ? 0.9 : 0.3) : 0.15))
                    Spacer()
                }
                .padding(.leading, knob + 8)
                .padding(.trailing, DS.s12)
                .opacity(1 - Double(offset / max(maxX, 1)) * 0.8)
                Circle()
                    .fill(enabled ? tint : Palette.ink.opacity(0.2))
                    .frame(width: knob, height: knob)
                    .overlay(Image(systemName: done ? "checkmark" : "arrow.right").font(.system(.title2, weight: .bold)).foregroundStyle(Palette.onControl))
                    .shadow(color: .black.opacity(enabled ? 0.25 : 0), radius: 8, y: 3)
                    .padding(DS.s4)
                    .offset(x: offset)
                    .gesture(
                        DragGesture()
                            .onChanged { v in
                                guard enabled, !done else { return }
                                offset = min(max(0, v.translation.width), maxX)
                            }
                            .onEnded { _ in
                                guard enabled, !done else { return }
                                if offset > maxX * 0.82 {
                                    withAnimation(.spring(duration: 0.3)) { offset = maxX; done = true }
                                    onConfirm()
                                } else {
                                    withAnimation(.spring(duration: 0.4)) { offset = 0 }
                                }
                            }
                    )
            }
        }
        .frame(height: 68)
        .haptic(.success, trigger: done)
        .onAppear {
            withAnimation(.easeInOut(duration: 1.1).repeatForever()) { shimmer = true }
        }
    }
}

// MARK: - Тост

struct ToastView: View {
    var toast: SpendStore.Toast

    var body: some View {
        HStack(spacing: DS.s10) {
            Image(systemName: toast.symbol).foregroundStyle(Color(hex: toast.tint)).bounceOnAppear()
            Text(toast.text).font(.system(.subheadline, design: .rounded).weight(.semibold))
            if let title = toast.actionTitle, let action = toast.action {
                Button(title, action: action)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Palette.control)
                    .padding(.leading, DS.s6)
            }
        }
        .padding(.horizontal, DS.s20)
        .padding(.vertical, DS.s12)
        .glass(Capsule())
    }
}

// MARK: - Заголовок секции

struct SectionTitle: View {
    var title: String
    var trailing: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack {
            Text(title).font(.system(.title3, design: .rounded).weight(.bold))
            Spacer()
            if let trailing {
                if let action {
                    Button(action: action) {
                        HStack(spacing: DS.s4) {
                            Text(trailing)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Palette.muted)
                    }
                } else {
                    Text(trailing).font(.subheadline).foregroundStyle(Palette.muted)
                }
            }
        }
    }
}

/// Поле суммы для форм (с запятой или точкой).
struct AmountField: View {
    var placeholder: String
    @Binding var value: Double?
    var currency: String

    @State private var text = ""

    var body: some View {
        HStack {
            TextField(placeholder, text: $text)
                .keyboardType(.decimalPad)
                .onChange(of: text) { _, new in value = AmountParser.parse(new) }
            Text(Money.symbol(currency)).foregroundStyle(Palette.muted)
        }
        .onAppear {
            if let v = value, text.isEmpty { text = v == v.rounded() ? String(Int(v)) : String(format: "%.2f", v).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator) }
        }
    }
}
