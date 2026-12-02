import SwiftUI

// MARK: - Полоса с линейкой

/// Все линейные `ProgressView` в приложении: пройденное — сплошная линия с отметкой, остаток — деления.
struct RulerProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        if let f = configuration.fractionCompleted {
            RulerBar(fraction: f)
        } else {
            ProgressView().progressViewStyle(.circular)
        }
    }
}

struct RulerBar: View {
    var fraction: Double
    var height: CGFloat = 6
    /// Отметка цели на той же шкале (0…1), например «должно быть потрачено к сегодня».
    var mark: Double? = nil
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let f = max(0, min(1, fraction))
        GeometryReader { g in
            let w: CGFloat = g.size.width
            let fc = CGFloat(f)
            let floor: CGFloat = fc > 0 ? height : 0
            let fill: CGFloat = shown ? max(floor, w * fc) : 0
            ZStack(alignment: .leading) {
                Canvas { ctx, size in Self.ticks(&ctx, size) }
                Capsule().fill(.tint).frame(width: fill, height: height)
                if f > 0.03, f < 0.995 {
                    Capsule().fill(Palette.ink).frame(width: 2.5, height: height + 6).offset(x: fill - 1)
                }
                if let m = mark, m > 0, m < 1 {
                    Capsule().fill(Palette.ink.opacity(0.55)).frame(width: 1.5, height: height + 8).offset(x: w * CGFloat(m))
                }
            }
            .frame(height: g.size.height)
        }
        .frame(height: height + 8)
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.15), value: shown)
        .animation(reduceMotion ? nil : .snappy, value: fraction)
        .onAppear { shown = true }
        .accessibilityElement()
        .accessibilityValue(Text(f.formatted(.percent.precision(.fractionLength(0)))))
    }

    private static func ticks(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let color: Color = Palette.ink.opacity(0.16)
        var x: CGFloat = 1
        while x < size.width {
            let r = CGRect(x: x, y: size.height * 0.2, width: 1.5, height: size.height * 0.6)
            ctx.fill(Path(roundedRect: r, cornerRadius: 0.75), with: .color(color))
            x += 5
        }
    }
}

// MARK: - Кольцо из делений

/// Шкала по кругу: горят деления до значения. Для итогов, целей и оценок.
struct TickRing: View {
    var progress: Double
    var ticks = 56
    var tint: Color = Palette.accent
    var length: CGFloat = 12
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TickDial(progress: shown ? max(0, min(1, progress)) : 0, ticks: ticks, tint: tint, length: length)
            .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.2), value: shown)
            .animation(reduceMotion ? nil : .snappy, value: progress)
            .onAppear { shown = true }
            .accessibilityElement()
            .accessibilityValue(Text(max(0, min(1, progress)).formatted(.percent.precision(.fractionLength(0)))))
    }
}

private struct TickDial: View, Animatable {
    var progress: Double
    var ticks: Int
    var tint: Color
    var length: CGFloat
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size) }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let r: CGFloat = min(size.width, size.height) / 2
        let cx: CGFloat = size.width / 2
        let cy: CGFloat = size.height / 2
        let lit: Double = Double(ticks) * progress
        let width: CGFloat = max(1.6, r / 22)
        let off: Color = Palette.ink.opacity(0.14)
        for i in 0..<ticks {
            let a: Double = Double(i) / Double(ticks) * 2 * Double.pi - Double.pi / 2
            let on: Bool = Double(i) < lit
            // Последнее горящее деление длиннее — это «стрелка».
            let head: Bool = on && Double(i + 1) >= lit
            let len: CGFloat = head ? length * 1.35 : (on ? length : length * 0.62)
            let dx: CGFloat = CGFloat(cos(a))
            let dy: CGFloat = CGFloat(sin(a))
            var p = Path()
            p.move(to: CGPoint(x: cx + dx * (r - len), y: cy + dy * (r - len)))
            p.addLine(to: CGPoint(x: cx + dx * r, y: cy + dy * r))
            let fade: Double = lit > 0 ? 0.45 + 0.55 * Double(i) / lit : 1
            let color: Color = on ? tint.opacity(head ? 1 : fade) : off
            ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }
}

// MARK: - Мелкие детали

/// Пилюля состояния: «Идёт», «В норме», «Перерасход».
struct StatusPill: View {
    var text: String
    var tint: Color = Palette.income
    var live = false
    @State private var blink = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 5) {
            if live {
                Circle().fill(tint).frame(width: 6, height: 6).opacity(blink ? 0.35 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { blink = true }
                    }
            }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, DS.s10).padding(.vertical, 5)
        .background(Capsule().fill(tint.opacity(0.14)).overlay(Capsule().strokeBorder(tint.opacity(0.3), lineWidth: 1)))
    }
}

/// Надстрочная подпись: мелко, прописными, с разрядкой.
struct Eyebrow: View {
    var text: String
    var tint: Color = Palette.muted
    init(_ text: String, tint: Color = Palette.muted) { self.text = text; self.tint = tint }
    var body: some View {
        Text(text.uppercased(with: .current)).font(.caption2.weight(.semibold)).tracking(1.1).foregroundStyle(tint).lineLimit(1)
    }
}

/// Шапка карточки: цветной значок, название и что-нибудь справа (пилюля, подпись).
struct CardHeader<Trailing: View>: View {
    var symbol: String
    var title: String
    var tint: Color
    var trailing: Trailing

    init(symbol: String, title: String, tint: Color, @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol; self.title = title; self.tint = tint; self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
            Spacer(minLength: DS.s8)
            trailing
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(symbol: String, title: String, tint: Color) { self.init(symbol: symbol, title: title, tint: tint) { EmptyView() } }
}

/// Крупное число с мелкой единицей рядом: «496 мс», «97 %», «День 3 из 5».
struct BigFigure: View {
    var value: String
    var unit: String = ""
    var size: CGFloat = 44
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value).font(.system(size: size, weight: .bold, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.5)
            if !unit.isEmpty { Text(unit).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).lineLimit(1) }
        }
    }
}
