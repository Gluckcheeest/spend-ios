import SwiftUI

// Оформление «Тёплый свет»: общие детали, которых нет в системных стилях.

/// Скруглённый квадрат с радиусом в долях стороны: плитка под значок любого размера.
struct Squircle: Shape {
    var ratio: CGFloat = 0.3
    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(rect.width, rect.height) * ratio, style: .continuous).path(in: rect)
    }
}

/// Плитка под значок: тёплая нейтральная поверхность с лёгким оттенком цвета значка.
struct IconPlate: View {
    var tint: Color
    var body: some View {
        Squircle().fill(Palette.cardHi.mix(with: tint, by: 0.2))
            .overlay(Squircle().stroke(Palette.ink.opacity(0.06), lineWidth: 1))
    }
}

extension View {
    /// Фон экрана: сплошной цвет и тихий тёплый свет в шапке.
    func backdrop(_ tint: Color = Palette.accent) -> some View {
        background {
            ZStack {
                Palette.bg
                SheetGlow(tint: tint)
            }
            .ignoresSafeArea()
        }
    }

    /// Полоса прогресса «наливается» слева при первом показе.
    func growIn() -> some View { modifier(GrowIn()) }
}

private struct GrowIn: ViewModifier {
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: shown ? 1 : 0.001, y: 1, anchor: .leading)
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true } else { withAnimation(.spring(duration: 0.8, bounce: 0.15).delay(0.2)) { shown = true } }
            }
    }
}

/// Нейтральный переключатель: включён — заливка цветом текста, без акцентного цвета.
struct NeutralToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: DS.s12) {
            configuration.label
            Spacer(minLength: 8)
            Capsule()
                .fill(configuration.isOn ? Palette.ink : Palette.ink.opacity(0.16))
                .frame(width: 51, height: 31)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? Palette.onInk : Color.white)
                        .shadow(color: .black.opacity(0.18), radius: 2, y: 1)
                        .padding(DS.s2)
                }
                .animation(.spring(duration: 0.28, bounce: 0.25), value: configuration.isOn)
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .haptic(.selection, trigger: configuration.isOn)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}
