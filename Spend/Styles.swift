import PhotosUI
import SwiftUI

// MARK: - Стили главного кольца

/// Визуал вокруг главной суммы: кольцо, объектив, аура, орбита или циферблат.
struct HeroVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.particlesPaused) private var particlesPaused
    var style: HeroStyle
    var progress: Double
    var tint: Color
    var tint2: Color? = nil

    private var p: Double { max(0, min(progress, 1)) }

    var body: some View {
        switch style {
        case .lens: lens
        case .aura: aura
        case .orbit: orbit
        case .dial: dial
        case .particles: ParticleRing(progress: p, tint: tint, tint2: tint2)
        default: ProgressRing(progress: progress, lineWidth: 18, tint: tint, tint2: tint2)
        }
    }

    private var t2: Color { tint2 ?? tint }

    /// Точка на окружности радиуса r в месте, докуда дошёл прогресс.
    private func tip(_ r: CGFloat) -> CGSize {
        let a: Double = p * 2 * .pi
        return CGSize(width: r * CGFloat(sin(a)), height: -r * CGFloat(cos(a)))
    }

    /// Объектив: оправа с делениями, толстая дуга с переливом и стеклянная линза внутри.
    private var lens: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let r = side / 2
            let w = side * 0.09
            ZStack {
                // Стекло линзы: глубина и блик сверху слева.
                Circle()
                    .fill(RadialGradient(colors: [tint.opacity(0.22), tint.opacity(0.05), .clear], center: .center, startRadius: 0, endRadius: r))
                Circle()
                    .fill(LinearGradient(colors: [Palette.ink.opacity(0.10), .clear], startPoint: .topLeading, endPoint: .center))
                    .padding(w * 1.9)
                    .blur(radius: 2)
                // Дорожка и дуга прогресса.
                Circle().stroke(Palette.ink.opacity(0.06), lineWidth: w).padding(w)
                Circle().trim(from: 0, to: max(0.001, p))
                    .stroke(AngularGradient(colors: [t2, tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(p, 0.01))),
                            style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(w)
                    .shadow(color: tint.opacity(0.45), radius: 12)
                // Внутренние кольца оправы.
                Circle().stroke(Palette.ink.opacity(0.14), lineWidth: 1).padding(w * 1.75)
                Circle().stroke(Palette.ink.opacity(0.07), lineWidth: 1).padding(w * 2.15)
                // Деления по внешнему краю: пройденные подсвечены.
                ForEach(0..<60, id: \.self) { i in
                    let major = i % 5 == 0
                    let lit = Double(i) / 60 < p
                    Capsule()
                        .fill(lit ? tint.opacity(major ? 0.9 : 0.55) : Palette.ink.opacity(major ? 0.32 : 0.12))
                        .frame(width: major ? 2 : 1.2, height: major ? side * 0.04 : side * 0.022)
                        .offset(y: -(r - side * 0.025))
                        .rotationEffect(.degrees(Double(i) * 6))
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .animation(.spring(duration: 0.9), value: p)
    }

    /// Аура: переливающееся кольцо света медленно вращается, поверх — тонкая дуга прогресса.
    private var aura: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || particlesPaused)) { t in
                let phase = reduceMotion ? 0 : t.date.timeIntervalSinceReferenceDate
                ZStack {
                    // Мягкое облако — дышит и растёт вместе с тратами.
                    Circle()
                        .fill(RadialGradient(colors: [tint.opacity(0.35), t2.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: side * 0.5))
                        .scaleEffect(CGFloat(0.85 + 0.15 * p + 0.03 * sin(phase * 1.2)))
                    // Световое кольцо.
                    Circle()
                        .stroke(AngularGradient(colors: [tint, t2, Palette.violet, tint], center: .center), lineWidth: side * 0.07)
                        .padding(side * 0.07)
                        .blur(radius: side * 0.06)
                        .opacity(0.55 + 0.35 * p)
                        .rotationEffect(Angle.radians(phase * 0.35))
                    Circle()
                        .stroke(AngularGradient(colors: [tint.opacity(0.9), t2.opacity(0.4), tint.opacity(0.9)], center: .center), lineWidth: 1.2)
                        .padding(side * 0.07)
                        .rotationEffect(Angle.radians(-phase * 0.2))
                    // Сколько прошло — тонкой линией с огоньком на конце.
                    Circle().trim(from: 0, to: max(0.001, p))
                        .stroke(Palette.ink.opacity(0.85), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(side * 0.07)
                    Circle().fill(Palette.ink)
                        .frame(width: 7, height: 7)
                        .shadow(color: tint, radius: 8)
                        .offset(tip(side / 2 - side * 0.07))
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .animation(.spring(duration: 1), value: p)
    }

    /// Орбита: спутник со шлейфом идёт по пунктирной орбите, внутри медленно вращается вторая.
    private var orbit: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let r = side / 2 - 12
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || particlesPaused)) { t in
                let phase = reduceMotion ? 0 : t.date.timeIntervalSinceReferenceDate
                ZStack {
                    Circle().fill(RadialGradient(colors: [tint.opacity(0.14), .clear], center: .center, startRadius: 0, endRadius: side * 0.5))
                    // Внешняя орбита и пройденный путь.
                    Circle().stroke(Palette.ink.opacity(0.12), style: StrokeStyle(lineWidth: 1.5, dash: [2, 7]))
                        .padding(12)
                    Circle().trim(from: 0, to: max(0.001, p))
                        .stroke(AngularGradient(colors: [t2.opacity(0.2), tint], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(p, 0.01))),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(12)
                    // Внутренняя орбита с двумя «лунами».
                    ZStack {
                        Circle().stroke(Palette.ink.opacity(0.07), lineWidth: 1)
                        ForEach(0..<2, id: \.self) { i in
                            Circle().fill(i == 0 ? t2.opacity(0.8) : Palette.ink.opacity(0.35))
                                .frame(width: i == 0 ? 6 : 4, height: i == 0 ? 6 : 4)
                                .offset(y: -(r - side * 0.12))
                                .rotationEffect(.degrees(Double(i) * 160))
                        }
                    }
                    .padding(12 + side * 0.12)
                    .rotationEffect(Angle.radians(phase * 0.25))
                    // Метки четвертей.
                    ForEach(0..<4, id: \.self) { i in
                        Capsule().fill(Palette.ink.opacity(0.3)).frame(width: 2, height: 8)
                            .offset(y: -(side / 2 - 4))
                            .rotationEffect(.degrees(Double(i) * 90))
                    }
                    // Спутник с ореолом.
                    ZStack {
                        Circle().fill(tint.opacity(0.25))
                            .frame(width: 26, height: 26)
                            .scaleEffect(CGFloat(1 + 0.18 * sin(phase * 2.4)))
                        Circle().fill(tint).frame(width: 14, height: 14)
                            .overlay(Circle().fill(Color.white.opacity(0.7)).frame(width: 5, height: 5).offset(x: -2, y: -2))
                            .shadow(color: tint, radius: 10)
                    }
                    .offset(tip(r))
                }
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .animation(.spring(duration: 1.1), value: p)
    }

    /// Циферблат: шкала в три четверти круга с цветом от спокойного к тревожному и указателем на дуге.
    private var dial: some View {
        GeometryReader { g in
            let side = min(g.size.width, g.size.height)
            let r = side / 2
            let w = side * 0.065
            ZStack {
                Circle().fill(RadialGradient(colors: [tint.opacity(0.12), .clear], center: .center, startRadius: 0, endRadius: r))
                Circle().trim(from: 0.125, to: 0.875)
                    .stroke(Palette.ink.opacity(0.07), style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .padding(w * 1.6)
                Circle().trim(from: 0.125, to: 0.125 + 0.75 * max(0.001, p))
                    .stroke(AngularGradient(colors: [Palette.income, Palette.amber, Palette.coral], center: .center, startAngle: .degrees(135), endAngle: .degrees(405)),
                            style: StrokeStyle(lineWidth: w, lineCap: .round))
                    .rotationEffect(.degrees(90))
                    .padding(w * 1.6)
                    .shadow(color: tint.opacity(0.35), radius: 10)
                // Шкала снаружи дуги.
                ForEach(0...30, id: \.self) { i in
                    let major = i % 5 == 0
                    Capsule().fill(Palette.ink.opacity(major ? 0.4 : 0.15))
                        .frame(width: major ? 2 : 1, height: major ? side * 0.045 : side * 0.025)
                        .offset(y: -(r - side * 0.03))
                        .rotationEffect(.degrees(-135 + Double(i) * 9))
                }
                // Указатель — треугольник на внешнем краю, не заслоняет сумму в центре.
                Triangle()
                    .fill(Palette.ink)
                    .frame(width: side * 0.06, height: side * 0.055)
                    .rotationEffect(.degrees(180))
                    .offset(y: -(r - w * 1.6 - w / 2 - side * 0.065))
                    .shadow(color: tint.opacity(0.6), radius: 6)
                    .rotationEffect(.degrees(-135 + 270 * p))
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .animation(.spring(duration: 1, bounce: 0.25), value: p)
    }
}

private struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: r.midX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
            p.closeSubpath()
        }
    }
}

// MARK: - Фон главной

struct HomeBackground: View {
    var style: Int

    var body: some View {
        switch style {
        case 1: Color.clear
        case 2:
            RadialGradient(colors: [Palette.accent.opacity(0.28), .clear], center: .top, startRadius: 0, endRadius: 460)
        case 3:
            ZStack {
                Circle().fill(Palette.violet.opacity(0.25)).frame(width: 340).blur(radius: 90).offset(x: -120, y: -260)
                Circle().fill(Palette.accent.opacity(0.22)).frame(width: 300).blur(radius: 90).offset(x: 140, y: -180)
                Circle().fill(Palette.blue.opacity(0.18)).frame(width: 280).blur(radius: 100).offset(x: 0, y: 120)
            }
        case 5:
            if let img = BackgroundPhoto.image {
                GeometryReader { g in
                    Image(uiImage: img).resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                        .overlay(LinearGradient(colors: [Palette.bg.opacity(0.35), Palette.bg.opacity(0.85), Palette.bg], startPoint: .top, endPoint: .bottom))
                }
            } else { DotGrid() }
        case 4:
            Canvas { ctx, size in
                let step: CGFloat = 32
                var x: CGFloat = 0
                while x < size.width { ctx.fill(Path(CGRect(x: x, y: 0, width: 0.5, height: size.height)), with: .color(Palette.ink.opacity(0.05))); x += step }
                var y: CGFloat = 0
                while y < size.height { ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 0.5)), with: .color(Palette.ink.opacity(0.05))); y += step }
            }
        default: DotGrid()
        }
    }
}

// MARK: - Настройки оформления

struct AppearanceView: View {
    @Environment(SpendStore.self) private var store
    @State private var photoItem: PhotosPickerItem?

    var body: some View {
        let s = store.settings
        GlassList {
            LooksSection()
            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s12) {
                        ForEach(HeroStyle.allCases) { h in
                            Button { store.updateSettings { $0.heroStyle = h } } label: {
                                VStack(spacing: DS.s8) {
                                    ZStack {
                                        if h == .number {
                                            Text("492").font(.system(.title, design: Prefs.fontDesign, weight: .bold)).foregroundStyle(Palette.ink)
                                        } else {
                                            HeroVisual(style: h, progress: 0.68, tint: Palette.accent, tint2: Palette.accent3).frame(width: 70, height: 70)
                                        }
                                    }
                                    .frame(width: 86, height: 86)
                                    .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.bg))
                                    .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(s.heroStyle == h ? Palette.control : .clear, lineWidth: 2))
                                    .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
                                    Text(h.title).font(.caption).foregroundStyle(s.heroStyle == h ? Palette.control : Palette.muted)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, DS.s6)
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
                ChipPicker(title: String(localized: "Что показывать"), selection: Binding(get: { s.heroValue }, set: { v in store.updateSettings { $0.heroValue = v } }), options: [(0, String(localized: "Остаток бюджета")), (1, String(localized: "Доступный баланс"))])
                ChipPicker(title: String(localized: "Стиль свечения"), selection: Binding(get: { s.glowStyle }, set: { v in store.updateSettings { $0.glowStyle = v } }), options: [(0, String(localized: "Сплошной")), (1, String(localized: "Диагональный")), (2, String(localized: "Радиальный"))])
                Toggle(String(localized: "Компактный циферблат при прокрутке"), isOn: Binding(get: { s.compactHero }, set: { v in store.updateSettings { $0.compactHero = v } }))
            } header: { Text(String(localized: "Главная сумма")) } footer: {
                // Отдельные строки: в подвале списка длинный абзац обрезался многоточием.
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(String(localized: "Доступный баланс — деньги на счетах минус отложенное."))
                    Text(String(localized: "Свечение — цвет за суммой."))
                }
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                Toggle(String(localized: "Тема по времени суток"), isOn: Binding(get: { s.themeByTime }, set: { v in store.updateSettings { $0.themeByTime = v } }))
                Toggle(String(localized: "Сплошные панели без прозрачности"), isOn: Binding(get: { s.solidPanels }, set: { v in store.updateSettings { $0.solidPanels = v } }))
                Toggle(String(localized: "Чистый чёрный"), isOn: Binding(get: { s.pureBlack }, set: { v in Palette.setPureBlack(v); store.updateSettings { $0.pureBlack = v } }))
                Toggle(String(localized: "Монохромный"), isOn: Binding(get: { s.monochrome }, set: { v in store.updateSettings { $0.monochrome = v } }))
            } footer: {
                Text(String(localized: "По времени суток: с 7 до 20 светлая тема, вечером и ночью — тёмная. Чистый чёрный — самый тёмный фон; монохромный убирает все цвета."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Picker(String(localized: "Фон главной"), selection: Binding(get: { s.homeBackground }, set: { v in store.updateSettings { $0.homeBackground = v } })) {
                    Text(String(localized: "Точки")).tag(0)
                    Text(String(localized: "Без фона")).tag(1)
                    Text(String(localized: "Свечение")).tag(2)
                    Text(String(localized: "Аврора")).tag(3)
                    Text(String(localized: "Сетка")).tag(4)
                    if BackgroundPhoto.exists { Text(String(localized: "Своё фото")).tag(5) }
                }
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(String(localized: "Изменить фон"), systemImage: "photo")
                }
                .onChange(of: photoItem) { _, item in
                    Task {
                        if let data = try? await item?.loadTransferable(type: Data.self), BackgroundPhoto.save(data) {
                            store.updateSettings { $0.homeBackground = 5 }
                        }
                    }
                }
                ChipPicker(title: String(localized: "Градиент фона"), selection: Binding(get: { s.bgGradient }, set: { v in store.updateSettings { $0.bgGradient = v } }), options: [(0, String(localized: "Нет")), (1, String(localized: "Тёплая слоновая кость")), (2, String(localized: "Холодный океан")), (3, String(localized: "Лес")), (4, String(localized: "Закат"))])
                ChipPicker(title: String(localized: "Приветствие"), selection: Binding(get: { s.greetingStyle }, set: { v in store.updateSettings { $0.greetingStyle = v } }), options: [(0, String(localized: "По времени суток")), (3, String(localized: "Мотивационное")), (1, String(localized: "Только имя")), (2, String(localized: "Название месяца")), (4, String(localized: "Без приветствия"))])
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                ChipPicker(title: String(localized: "Шрифт"), selection: Binding(get: { s.fontStyle }, set: { v in store.updateSettings { $0.fontStyle = v } }), options: [(0, String(localized: "Округлый")), (1, String(localized: "Системный")), (2, String(localized: "С засечками")), (3, String(localized: "Моноширинный"))])
                Text("1 234,56 €").font(.system(.largeTitle, design: Prefs.fontDesign, weight: .bold)).frame(maxWidth: .infinity)
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                let samples: [(String, UInt32)] = [("cart.fill", 0x4ADE80), ("cup.and.saucer.fill", 0xFB923C), ("car.fill", 0x60A5FA), ("house.fill", 0xA78BFA), ("heart.fill", 0xFB7185)]
                ForEach(0..<5, id: \.self) { i in
                    Button { store.updateSettings { $0.iconStyle = i } } label: {
                        HStack(spacing: DS.s10) {
                            ForEach(samples, id: \.0) { sm in
                                CategoryIcon(symbol: sm.0, color: Color(hex: sm.1), size: DS.iconM).environment(\.iconStyle, i)
                            }
                            Spacer()
                            Text([String(localized: "Мягкие"), String(localized: "Залитые"), String(localized: "Стекло"), String(localized: "Контур"), String(localized: "Яркие")][i])
                                .font(.subheadline).foregroundStyle(s.iconStyle == i ? Palette.control : Palette.muted)
                            if s.iconStyle == i { Image(systemName: "checkmark").foregroundStyle(Palette.control) }
                        }
                    }
                    .buttonStyle(.plain)
                }
                Toggle(String(localized: "Квадратные значки"), isOn: Binding(get: { s.squareIcons }, set: { v in store.updateSettings { $0.squareIcons = v } }))
            } header: { Text(String(localized: "Значки категорий")) }
            .listRowBackground(Rectangle().fill(.surface))
        }
        // Превью закреплено сверху: цвет и вид главной суммы видны сразу при любом выборе ниже.
        .safeAreaInset(edge: .top, spacing: 0) {
            LookPreview(accent: store.settings.accentHex)
                .padding(.horizontal, DS.s16).padding(.top, DS.s6).padding(.bottom, DS.s10)
                // Плотная подложка с мягким краем: строки списка уходят под превью, а не просвечивают сквозь него.
                .background {
                    Rectangle().fill(.regularMaterial)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.82), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                        .ignoresSafeArea(edges: .top)
                }
        }
        .themedList(Color(hex: store.settings.accentHex))
        .navigationTitle(String(localized: "Оформление"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Частицы: облако точек кружит по кольцу; доля цветных — прогресс бюджета.
struct ParticleRing: View {
    var progress: Double
    var tint: Color
    var tint2: Color? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.particlesPaused) private var paused

    private struct Seed { var angle: Double; var radius: Double; var speed: Double; var size: Double; var phase: Double }
    private static let seeds: [Seed] = {
        var g = SystemRandomNumberGenerator()
        return (0..<140).map { _ in
            Seed(angle: .random(in: 0..<(2 * .pi), using: &g), radius: .random(in: -14...14, using: &g),
                 speed: .random(in: 0.05...0.22, using: &g), size: .random(in: 1.5...4, using: &g), phase: .random(in: 0..<(2 * .pi), using: &g))
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || paused)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            // Точки собираются в несколько общих путей (цвет × ступень яркости):
            // вместо ~280 отдельных заливок за кадр — около двух десятков.
            Canvas(rendersAsynchronously: true) { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2 - 18
                let lit = Int((Double(Self.seeds.count) * progress).rounded())
                let scale = min(size.width, size.height) / 236
                let steps = 5
                var dots = Array(repeating: Path(), count: 2 * steps + 1)
                var halos = Array(repeating: Path(), count: 2 * steps)
                for (i, s) in Self.seeds.enumerated() {
                    let a = s.angle + t * s.speed
                    let rr = r + s.radius + sin(t * 1.3 + s.phase) * 3
                    let p = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
                    let dot = s.size * scale
                    let rect = CGRect(x: p.x - dot / 2, y: p.y - dot / 2, width: dot, height: dot)
                    guard i < lit else { dots[2 * steps].addEllipse(in: rect); continue }
                    let level = min(steps - 1, Int((0.5 + 0.5 * sin(t * 2 + s.phase)) * Double(steps)))
                    let idx = (i % 3 == 0 ? steps : 0) + level
                    dots[idx].addEllipse(in: rect)
                    halos[idx].addEllipse(in: rect.insetBy(dx: -dot * 1.1, dy: -dot * 1.1))
                }
                ctx.fill(dots[2 * steps], with: .color(Palette.ink.opacity(0.14)))
                for idx in 0..<(2 * steps) {
                    let col = idx >= steps ? (tint2 ?? tint) : tint
                    let alpha = 0.55 + 0.45 * (Double(idx % steps) + 0.5) / Double(steps)
                    ctx.fill(halos[idx], with: .color(col.opacity(alpha * 0.18)))
                    ctx.fill(dots[idx], with: .color(col.opacity(alpha)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}


private struct ParticlesPausedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    /// Останавливает анимацию частиц (например, пока главная прокручивается).
    var particlesPaused: Bool {
        get { self[ParticlesPausedKey.self] }
        set { self[ParticlesPausedKey.self] = newValue }
    }
}
