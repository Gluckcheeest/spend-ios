import SwiftUI

// MARK: - Карточка

/// Контент лежит на сплошной поверхности: стекло оставлено слою управления.
struct CardStyle: ViewModifier {
    var padding: CGFloat = 18
    var radius: CGFloat = 26
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(Palette.card).overlay(shape.strokeBorder(Palette.stroke)))
    }
}

extension View {
    func card(padding: CGFloat = 18, radius: CGFloat = 26) -> some View { modifier(CardStyle(padding: padding, radius: radius)) }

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

    private var shape: AnyShape { square ? AnyShape(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)) : AnyShape(Circle()) }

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
                shape.fill(color.opacity(0.16))
                Image(systemName: symbol).font(.system(size: size * 0.42, weight: .semibold))
                    .symbolRenderingMode(.hierarchical).foregroundStyle(color)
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

/// Лёгкое сжатие при нажатии.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    var title: String
    var tint: Color = Palette.accent
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(Capsule().fill(tint))
                .shadow(color: tint.opacity(0.4), radius: 16, y: 6)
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
    /// Крупная сумма растёт вместе с системным размером текста.
    @ScaledMetric(relativeTo: .largeTitle) private var scale: CGFloat = 1

    var body: some View {
        let p = Money.parts(value)
        let first = Money.symbolFirst(currency)
        let size = self.size * min(scale, 1.35)
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if first {
                Text(Money.symbol(currency))
                    .font(.system(size: size * 0.6, weight: .bold, design: Prefs.fontDesign))
                    .foregroundStyle(color.opacity(0.45))
            }
            Text(p.whole)
                .font(.system(size: size, weight: .bold, design: Prefs.fontDesign))
                .monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText(value: value))
            Text(p.cents)
                .font(.system(size: size * 0.5, weight: .bold, design: Prefs.fontDesign))
                .monospacedDigit()
                .foregroundStyle(color.opacity(0.45))
                .contentTransition(.numericText(value: value))
            if !first {
                Text(" " + Money.symbol(currency))
                    .font(.system(size: size * 0.5, weight: .bold, design: Prefs.fontDesign))
                    .foregroundStyle(color.opacity(0.45))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .animation(.snappy(duration: 0.35), value: value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Money.format(value, currency))
    }
}

// MARK: - Кольцо прогресса

struct ProgressRing: View {
    var progress: Double
    var lineWidth: CGFloat = 16
    var tint: Color = Palette.accent
    var track: Color = Palette.ink.opacity(0.07)
    @State private var drawn = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = drawn ? max(0.001, min(progress, 1)) : 0.001
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: p)
                .stroke(AngularGradient(colors: [tint.opacity(0.6), tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.01, p))),
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                // Свечение только у большого кольца — фирменная деталь главной.
                .shadow(color: tint.opacity(lineWidth >= 14 ? 0.5 : 0), radius: 12)
        }
        .animation(.spring(duration: 0.9), value: progress)
        .onAppear {
            guard !drawn else { return }
            if reduceMotion { drawn = true } else { withAnimation(.spring(duration: 1.0).delay(0.1)) { drawn = true } }
        }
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
        VStack(spacing: 14) {
            ZStack {
                Circle().fill(tint.opacity(0.08)).frame(width: 120, height: 120)
                Circle().fill(tint.opacity(0.14)).frame(width: 84, height: 84)
                Image(systemName: symbol).font(.system(size: 34, weight: .semibold)).foregroundStyle(tint).bounceOnAppear()
            }
            .padding(.bottom, 6)
            Text(title).font(.system(.title3, design: .rounded).weight(.bold))
            Text(subtitle).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
            if let button, let action {
                Button(action: action) {
                    Text(button)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .padding(.horizontal, 22).padding(.vertical, 12)
                        .background(Capsule().fill(tint.opacity(0.18)))
                        .foregroundStyle(tint)
                }
                .buttonStyle(PressStyle())
                .padding(.top, 4)
            }
        }
        .padding(32)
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
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .semibold)) }
            Text(title).font(.system(.subheadline, design: .rounded).weight(.medium)).lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(height: 38)
        .foregroundStyle(active ? Color.black : Palette.ink.opacity(0.85))
        .background(Capsule().fill(active ? tint : Palette.ink.opacity(0.08)))
    }
}

// MARK: - Строка операции

struct TxnRow: View {
    @Environment(SpendStore.self) private var store
    var txn: Txn
    var showDate = false
    @Environment(\.zoomNS) private var zoomNS

    var body: some View {
        let d = store.data
        HStack(spacing: 14) {
            CategoryIcon(symbol: d.symbol(of: txn), color: Color(hex: d.color(of: txn)), size: 46,
                         badge: txn.source.isAutomatic ? txn.source.symbol : nil)
            VStack(alignment: .leading, spacing: 3) {
                Text(d.title(of: txn)).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1)
                Text(subtitle(d)).font(.footnote).foregroundStyle(Palette.muted).lineLimit(1)
            }
            Spacer(minLength: 8)
            VStack(alignment: .trailing, spacing: 3) {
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
    var tint: Color = Palette.accent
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
                Capsule().fill(tint.opacity(0.25)).frame(width: offset + knob + 8)
                HStack {
                    Spacer()
                    Text(done ? String(localized: "Готово") : title)
                        .font(.system(.headline, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .foregroundStyle(.white.opacity(enabled ? 0.85 : 0.35))
                    Image(systemName: "chevron.right.2")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white.opacity(enabled ? (shimmer ? 0.9 : 0.3) : 0.15))
                    Spacer()
                }
                .padding(.leading, knob + 8)
                .padding(.trailing, 12)
                .opacity(1 - Double(offset / max(maxX, 1)) * 0.8)
                Circle()
                    .fill(enabled ? tint : Palette.ink.opacity(0.2))
                    .frame(width: knob, height: knob)
                    .overlay(Image(systemName: done ? "checkmark" : "arrow.right").font(.system(size: 22, weight: .bold)).foregroundStyle(.black))
                    .shadow(color: tint.opacity(enabled ? 0.5 : 0), radius: 12)
                    .padding(4)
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
        HStack(spacing: 10) {
            Image(systemName: toast.symbol).foregroundStyle(Color(hex: toast.tint)).bounceOnAppear()
            Text(toast.text).font(.system(.subheadline, design: .rounded).weight(.semibold))
            if let title = toast.actionTitle, let action = toast.action {
                Button(title, action: action)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Palette.accent)
                    .padding(.leading, 6)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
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
                        HStack(spacing: 4) {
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
