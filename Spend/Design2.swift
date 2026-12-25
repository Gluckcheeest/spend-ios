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

/// Есть ли фон экрана глубже по дереву: тогда внешний не рисует второе стекло поверх.
private struct BackdropKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

/// Фон раздела с его цветом и стеклом шапки. Если экран внутри уже задал свой фон (свой цвет),
/// внешний — например, общий фон раздела из «Разделов» — уступает ему, а не кладёт второе стекло.
private struct BackdropModifier: ViewModifier {
    var tint: Color
    @State private var covered = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(BackdropKey.self) { v in covered = v }
            .scrollIndicators(.hidden)
            .toolbarBackground(.hidden, for: .navigationBar)
            .modifier(SoftTopEdge())
            .overlay(alignment: .top) { if !covered { TopGlass(tint: tint) } }
            .background {
                if !covered {
                    ZStack {
                        Palette.bg
                        SheetGlow(tint: tint)
                    }
                    .ignoresSafeArea()
                }
            }
            .preference(key: BackdropKey.self, value: true)
    }
}

/// iOS 26: контент мягко растворяется под шапкой, как в приложениях Apple (без резкой полосы стекла).
private struct SoftTopEdge: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
    }
}

extension View {
    /// Фон экрана: сплошной цвет и тихий тёплый свет в шапке.
    /// Контент при прокрутке уходит под стекло шапки, а цвет раздела остаётся сверху.
    func backdrop(_ tint: Color = Palette.accent) -> some View {
        modifier(BackdropModifier(tint: tint))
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


/// Стекло над шапкой экрана: под ним размывается всё, что уехало вверх, а сверху светится цвет раздела.
/// Край мягкий — контент не обрезается линией, а тает под заголовком, как в системных приложениях.
struct TopGlass: View {
    var tint: Color
    /// Насколько ниже шапки тянется мягкий край.
    var fade: CGFloat = 34
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if #available(iOS 26.0, *) {
            // Размытие под шапкой делает сама система (мягкий край прокрутки). Здесь — только цвет раздела,
            // который плавно гаснет вниз, без матовой плашки и без границы.
            LinearGradient(stops: [.init(color: tint.opacity(scheme == .dark ? 0.30 : 0.18), location: 0),
                                   .init(color: tint.opacity(scheme == .dark ? 0.14 : 0.08), location: 0.55),
                                   .init(color: .clear, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 56)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        } else {
            legacy
        }
    }

    private var legacy: some View {
        GeometryReader { geo in
            let h = max(geo.size.height, 1)
            let solid = max(0, (h - fade) / h)
            let mask = LinearGradient(stops: [.init(color: .black, location: 0),
                                              .init(color: .black, location: solid * 0.75),
                                              .init(color: .black.opacity(0.7), location: solid),
                                              .init(color: .clear, location: 1)],
                                      startPoint: .top, endPoint: .bottom)
            ZStack {
                if reduceTransparency || Prefs.solid {
                    Palette.bg
                } else {
                    Rectangle().fill(.ultraThinMaterial)
                    Palette.bg.opacity(scheme == .dark ? 0.55 : 0.45)
                }
                // Цвет раздела сверху — тот же свет, что у шапки, только поверх контента.
                LinearGradient(colors: [tint.opacity(scheme == .dark ? 0.34 : 0.22), tint.opacity(scheme == .dark ? 0.12 : 0.08)],
                               startPoint: .top, endPoint: .bottom)
                EllipticalGradient(colors: [tint.opacity(scheme == .dark ? 0.30 : 0.18), .clear], center: .init(x: 0.66, y: -0.2),
                                   startRadiusFraction: 0, endRadiusFraction: 0.9)
            }
            .mask(mask)
        }
        .frame(height: fade)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Форма или список в стиле приложения: без серой системной подложки, с цветным светом раздела сверху
    /// и стеклом шапки. Строки остаются системными карточками.
    func themedList(_ tint: Color = Palette.indigo) -> some View {
        scrollContentBackground(.hidden).backdrop(tint)
    }

    /// Подложка листа в стиле приложения: фон и цветной свет раздела сверху, а не голый чёрный.
    func themedSheet(_ tint: Color = Palette.indigo) -> some View {
        presentationBackground { ZStack(alignment: .top) { Palette.bg; SheetGlow(tint: tint) }.ignoresSafeArea() }
    }
}
