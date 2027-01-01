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
    init(tint: Color) { self.tint = tint.vividBackdrop }
    @State private var covered = false
    @Environment(\.inGlassSheet) private var inGlass

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(BackdropKey.self) { v in covered = v }
            .scrollIndicators(.hidden)
            .toolbarBackground(.hidden, for: .navigationBar)
            .modifier(SoftTopEdge())
            .overlay(alignment: .top) { if !covered && !inGlass { TopGlass(tint: tint) } }
            .background {
                if !covered {
                    if inGlass {
                        // Лист из стекла: под ним виден размытый экран, сверху — только цвет раздела.
                        GlassSheetTint(tint: tint).ignoresSafeArea()
                    } else {
                        ZStack {
                            Palette.bg
                            SheetGlow(tint: tint)
                        }
                        .ignoresSafeArea()
                    }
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

/// Переключатель Embera: компактный, включён — тёплая заливка акцентом и галочка в ручке,
/// выключен — тихая дорожка с пустой ручкой. Один стиль на всё приложение.
struct NeutralToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        let on = configuration.isOn
        HStack(spacing: DS.s12) {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: on ? .trailing : .leading) {
                Capsule()
                    .fill(on ? AnyShapeStyle(LinearGradient(colors: [Palette.accent, Palette.accent.mix(with: .black, by: 0.12)],
                                                              startPoint: .leading, endPoint: .trailing))
                             : AnyShapeStyle(Palette.ink.opacity(0.12)))
                    .overlay(Capsule().strokeBorder(Palette.ink.opacity(on ? 0 : 0.10), lineWidth: 1))
                    .shadow(color: Palette.accent.opacity(on ? 0.35 : 0), radius: 6, y: 1)
                Circle()
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .heavy))
                            .foregroundStyle(Palette.accent.mix(with: .black, by: 0.25))
                            .opacity(on ? 1 : 0)
                            .scaleEffect(on ? 1 : 0.4)
                    }
                    .padding(2.5)
            }
            .frame(width: 42, height: 26)
            .opacity(enabled ? 1 : 0.45)
            .animation(.spring(duration: 0.26, bounce: 0.3), value: on)
        }
        .contentShape(Rectangle())
        .onTapGesture { if enabled { configuration.isOn.toggle() } }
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

    /// Подложка листа в стиле приложения. На iOS 26 — системное стекло (сквозь него виден размытый экран)
    /// с цветом раздела сверху; на старых версиях и при «Понижении прозрачности» — фон и свет раздела.
    /// Внутри листа операции открываются своим листом.
    func themedSheet(_ tint: Color = Palette.indigo) -> some View {
        modifier(ThemedSheet(tint: tint))
    }
}

/// Мы внутри стеклянного листа: фон экрана не закрашиваем сплошным, карточки — полупрозрачные.
private struct InGlassSheetKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var inGlassSheet: Bool {
        get { self[InGlassSheetKey.self] }
        set { self[InGlassSheetKey.self] = newValue }
    }
}

private struct ThemedSheet: ViewModifier {
    var tint: Color
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), !reduceTransparency, !Prefs.solid {
            content
                .environment(\.inGlassSheet, true)
                .txnDetailHost()
                .sheetToasts()
                .toggleStyle(NeutralToggleStyle())
        } else {
            content
                .txnDetailHost()
                .sheetToasts()
                .toggleStyle(NeutralToggleStyle())
                .presentationBackground { ZStack(alignment: .top) { Palette.bg; SheetGlow(tint: tint) }.ignoresSafeArea() }
        }
    }
}

/// Цвет раздела поверх стекла листа: мягкое пятно сверху, которое гаснет к середине.
struct GlassSheetTint: View {
    var tint: Color
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack(alignment: .top) {
            // Светлое стекло почти белое: без серой подложки белые карточки и строки с ним сливаются.
            // Подложка полупрозрачная — стекло и экран под листом всё равно проступают.
            // Здесь, а не в модификаторе листа: вложенные листы (редакторы) тоже получают её.
            if scheme == .light { Palette.bg.opacity(0.8) }
            // Только намёк на цвет у шапки: сильнее — и стекло с полупрозрачными карточками смешиваются в мутный тон.
            // На светлой серой подложке цвет нужен заметнее, иначе раздел выглядит бесцветным.
            LinearGradient(stops: [.init(color: tint.opacity(scheme == .dark ? 0.16 : 0.2), location: 0),
                                   .init(color: tint.opacity(scheme == .dark ? 0.05 : 0.07), location: 0.25),
                                   .init(color: .clear, location: 0.5)],
                           startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Поверхность карточки: на обычном экране — сплошная `Palette.card`,
/// в стеклянном листе — полупрозрачная, чтобы сквозь неё проступали стекло и цвет раздела.
struct SurfaceStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        environment.inGlassSheet ? Palette.surfaceOnGlass(environment.colorScheme) : Palette.card
    }
}

extension ShapeStyle where Self == SurfaceStyle {
    static var surface: SurfaceStyle { SurfaceStyle() }
}

/// Дорожка под переключателем или неактивный чип: на iOS 26 — стекло, иначе тихая заливка.
private struct GlassTrack<S: Shape>: ViewModifier {
    var shape: S
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), !Prefs.solid {
            content.glassEffect(.regular, in: shape)
        } else {
            content
                .background(shape.fill(Palette.ink.opacity(0.07)))
                .overlay(shape.stroke(Palette.ink.opacity(0.06), lineWidth: 1))
        }
    }
}

struct GlassIfInactive: ViewModifier {
    var active: Bool
    func body(content: Content) -> some View {
        if active { content } else { content.glassTrack(Capsule()) }
    }
}

extension View {
    func glassTrack<S: Shape>(_ shape: S) -> some View { modifier(GlassTrack(shape: shape)) }
}

/// Строки списка в стеклянном листе — полупрозрачные (как карточки), на обычном экране — системные.
struct GlassRows: ViewModifier {
    @Environment(\.inGlassSheet) private var inGlass
    func body(content: Content) -> some View {
        if inGlass { content.listRowBackground(Rectangle().fill(.surface)) } else { content }
    }
}

/// Список, строки которого становятся стеклом внутри стеклянного листа.
struct GlassList<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { List { content.modifier(GlassRows()) } }
}

/// Форма, строки которой становятся стеклом внутри стеклянного листа.
struct GlassForm<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View { Form { content.modifier(GlassRows()) } }
}

/// Цвет «выреза» вокруг значка или бейджа: на обычном экране — фон, в стеклянном листе — тонкая светлая кромка,
/// а не чёрное кольцо.
struct CutoutStyle: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> Color {
        guard environment.inGlassSheet else { return Palette.bg }
        return environment.colorScheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.8)
    }
}

extension ShapeStyle where Self == CutoutStyle {
    static var cutout: CutoutStyle { CutoutStyle() }
}

extension View {
    /// Пикер в форме показывает выбранное значение только текстом: на iOS 26 значок встаёт вплотную к названию.
    /// В раскрытом меню значки остаются.
    /// Раньше срезала значки и в строке, и в самом меню — теперь значки видны в меню.
    func pickerValueOnly() -> some View { self }
}

extension View {
    /// Содержимое не вылезает ниже листа: на iOS 26 лист «парит» над краем экрана, а прокрутка
    /// без обрезки рисовалась и под ним. Сверху не режем — там шапка и свет раздела.
    /// Только для листов без нижних панелей: поиск и кнопки внизу живут в нижней безопасной зоне и обрезались бы.
    func clipToSheet() -> some View {
        // Маска доходит до низа листа: иначе подложка обрезалась над нижним краем,
        // и в светлой теме внизу оставалась полоса прозрачного стекла.
        mask(alignment: .top) { Rectangle().ignoresSafeArea() }
    }
}

/// Градиент «цвет → поверхность карточки»: в стеклянном листе поверхность полупрозрачная,
/// поэтому карточка не получает чёрную половину.
struct SurfaceGradient: ShapeStyle {
    var colors: [Color]
    var startPoint: UnitPoint
    var endPoint: UnitPoint
    func resolve(in environment: EnvironmentValues) -> LinearGradient {
        let surface = environment.inGlassSheet ? Palette.surfaceOnGlass(environment.colorScheme) : Palette.card
        return LinearGradient(colors: colors + [surface], startPoint: startPoint, endPoint: endPoint)
    }
}

/// Строка выбора со значками: в меню у каждого пункта свой значок, а в строке выбранный значок
/// стоит с правильным отступом от названия (системный пикер на iOS 26 ставит его вплотную).
struct IconMenuRow<V: Hashable>: View {
    struct Option { let value: V; let title: String; let symbol: String? }
    let title: String
    var symbol: String? = nil
    @Binding var selection: V
    let options: [Option]

    var body: some View {
        let cur = options.first { $0.value == selection }
        Menu {
            Picker(title, selection: $selection) {
                ForEach(options.indices, id: \.self) { i in
                    let o = options[i]
                    Group {
                        if let s = o.symbol { Label(o.title, systemImage: s) } else { Text(o.title) }
                    }
                    .tag(o.value)
                }
            }
        } label: {
            HStack(spacing: DS.s8) {
                // Значок — как у полей формы (IconField): одна колонка значков на весь экран.
                if let symbol {
                    HStack(spacing: DS.s12) {
                        Image(systemName: symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Palette.muted).frame(width: 22)
                        Text(title).foregroundStyle(Palette.ink)
                    }
                } else { Text(title).foregroundStyle(Palette.ink) }
                Spacer(minLength: DS.s8)
                if let s = cur?.symbol { Image(systemName: s).font(.subheadline).foregroundStyle(Palette.muted) }
                Text(cur?.title ?? "—").foregroundStyle(Palette.muted).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            }
            .contentShape(Rectangle())
        }
    }
}

/// Тосты («Удалено · Вернуть» и т. п.) видны и поверх листа — иначе они прятались под ним.
private struct SheetToastHost: ViewModifier {
    @Environment(SpendStore.self) private var store: SpendStore?
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let t = store?.toast {
                ToastView(toast: t)
                    .padding(.top, DS.s6)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: store?.toast?.id)
    }
}

extension View {
    func sheetToasts() -> some View { modifier(SheetToastHost()) }
}

/// Выбор из нескольких вариантов плашками в одну ленту — сразу видно все варианты и выбранный,
/// без лишнего касания по меню.
struct ChipPicker<V: Hashable>: View {
    let title: String
    @Binding var selection: V
    let options: [(V, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title)
            ScrollView(.horizontal) {
                HStack(spacing: DS.s8) {
                    ForEach(options.indices, id: \.self) { i in
                        Button { withAnimation(.snappy) { selection = options[i].0 } } label: {
                            Chip(title: options[i].1, active: selection == options[i].0)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .sensoryFeedback(.selection, trigger: selection)
        }
        .padding(.vertical, DS.s4)
    }
}


extension Color {
    /// Свет фона только из «живого» цвета: чёрный, серый или почти бесцветный тон давал грязную серую тень сверху.
    var vividBackdrop: Color {
        var h: CGFloat = 0, sat: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light)).getHue(&h, saturation: &sat, brightness: &b, alpha: &a)
        return sat < 0.18 || b < 0.25 ? Palette.indigo : self
    }
}
