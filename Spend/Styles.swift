import PhotosUI
import SwiftUI

// MARK: - Стили главного кольца

/// Визуал вокруг главной суммы: кольцо, объектив, аура, орбита или циферблат.
struct HeroVisual: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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
        case .particles: ParticleRing(progress: p, tint: tint)
        default: ProgressRing(progress: progress, lineWidth: 18, tint: tint, tint2: tint2)
        }
    }

    /// Объектив: кольца разной толщины, как оправа линзы.
    private var lens: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [tint.opacity(0.18), .clear], center: .center, startRadius: 10, endRadius: 120))
            Circle().stroke(Palette.ink.opacity(0.06), lineWidth: 26)
            Circle().trim(from: 0, to: max(0.001, p))
                .stroke(tint, style: StrokeStyle(lineWidth: 26, lineCap: .butt))
                .rotationEffect(.degrees(-90))
            Circle().stroke(Palette.ink.opacity(0.12), lineWidth: 1).padding(DS.s24)
            Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 1).padding(DS.s32)
            ForEach(0..<60, id: \.self) { i in
                Capsule().fill(Palette.ink.opacity(i % 5 == 0 ? 0.35 : 0.12))
                    .frame(width: 1.5, height: i % 5 == 0 ? 8 : 4)
                    .offset(y: -100)
                    .rotationEffect(.degrees(Double(i) * 6))
            }
        }
        .animation(.spring(duration: 0.9), value: p)
    }

    /// Аура: мягкое свечение, которое растёт вместе с тратами.
    private var aura: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: reduceMotion)) { t in
            let phase = reduceMotion ? 0 : t.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(tint.opacity(0.35 - Double(i) * 0.08))
                        .frame(width: 120 + CGFloat(p) * 90 + CGFloat(i) * 30)
                        .offset(x: cos(phase * 0.6 + Double(i) * 2) * 14, y: sin(phase * 0.5 + Double(i)) * 12)
                        .blur(radius: 30 + CGFloat(i) * 10)
                }
                Circle().stroke(tint.opacity(0.25), lineWidth: 1)
            }
        }
    }

    /// Орбита: точка-спутник показывает, сколько прошло.
    private var orbit: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2 - 10
            ZStack {
                Circle().stroke(Palette.ink.opacity(0.1), style: StrokeStyle(lineWidth: 1.5, dash: [2, 6]))
                Circle().trim(from: 0, to: max(0.001, p))
                    .stroke(tint.opacity(0.7), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Circle().stroke(Palette.ink.opacity(0.06), lineWidth: 1).padding(DS.s32)
                Circle().fill(tint)
                    .frame(width: DS.iconXS, height: DS.iconXS)
                    .shadow(color: tint, radius: 10)
                    .offset(x: r * sin(p * 2 * .pi), y: -r * cos(p * 2 * .pi))
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .animation(.spring(duration: 1.1), value: p)
    }

    /// Циферблат: полукруглый спидометр со стрелкой.
    private var dial: some View {
        ZStack {
            Circle().trim(from: 0.125, to: 0.875)
                .stroke(Palette.ink.opacity(0.07), style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(90))
            Circle().trim(from: 0.125, to: 0.125 + 0.75 * max(0.001, p))
                .stroke(AngularGradient(colors: [Palette.income, Palette.amber, Palette.coral], center: .center, startAngle: .degrees(135), endAngle: .degrees(405)),
                        style: StrokeStyle(lineWidth: 16, lineCap: .round))
                .rotationEffect(.degrees(90))
            ForEach(0..<11, id: \.self) { i in
                Capsule().fill(Palette.ink.opacity(0.3)).frame(width: 2, height: 9)
                    .offset(y: -86)
                    .rotationEffect(.degrees(-135 + Double(i) * 27))
            }
            Capsule().fill(tint).frame(width: 4, height: 70)
                .offset(y: -35)
                .rotationEffect(.degrees(-135 + 270 * p))
                .shadow(color: tint.opacity(0.6), radius: 6)
                .opacity(0.35)
        }
        .animation(.spring(duration: 1), value: p)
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
        List {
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
                                            HeroVisual(style: h, progress: 0.68, tint: Palette.accent).frame(width: 74, height: 74)
                                                .scaleEffect(h == .lens || h == .dial ? 0.36 : 0.9)
                                                .frame(width: 80, height: 80)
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
                Picker(String(localized: "Что показывать"), selection: Binding(get: { s.heroValue }, set: { v in store.updateSettings { $0.heroValue = v } })) {
                    Text(String(localized: "Остаток бюджета")).tag(0)
                    Text(String(localized: "Доступный баланс")).tag(1)
                }
                Picker(String(localized: "Стиль свечения"), selection: Binding(get: { s.glowStyle }, set: { v in store.updateSettings { $0.glowStyle = v } })) {
                    Text(String(localized: "Сплошной")).tag(0)
                    Text(String(localized: "Диагональный")).tag(1)
                    Text(String(localized: "Радиальный")).tag(2)
                }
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
            .listRowBackground(Palette.card)

            Section {
                Toggle(String(localized: "Тема по времени суток"), isOn: Binding(get: { s.themeByTime }, set: { v in store.updateSettings { $0.themeByTime = v } }))
                Toggle(String(localized: "Сплошные панели без прозрачности"), isOn: Binding(get: { s.solidPanels }, set: { v in store.updateSettings { $0.solidPanels = v } }))
                Toggle(String(localized: "Чистый чёрный"), isOn: Binding(get: { s.pureBlack }, set: { v in Palette.setPureBlack(v); store.updateSettings { $0.pureBlack = v } }))
                Toggle(String(localized: "Монохромный"), isOn: Binding(get: { s.monochrome }, set: { v in store.updateSettings { $0.monochrome = v } }))
            } footer: {
                Text(String(localized: "По времени суток: с 7 до 20 светлая тема, вечером и ночью — тёмная. Чистый чёрный — самый тёмный фон; монохромный убирает все цвета."))
            }
            .listRowBackground(Palette.card)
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
                Picker(String(localized: "Градиент фона"), selection: Binding(get: { s.bgGradient }, set: { v in store.updateSettings { $0.bgGradient = v } })) {
                    Text(String(localized: "Нет")).tag(0)
                    Text(String(localized: "Тёплая слоновая кость")).tag(1)
                    Text(String(localized: "Холодный океан")).tag(2)
                    Text(String(localized: "Лес")).tag(3)
                    Text(String(localized: "Закат")).tag(4)
                }
                Picker(String(localized: "Приветствие"), selection: Binding(get: { s.greetingStyle }, set: { v in store.updateSettings { $0.greetingStyle = v } })) {
                    Text(String(localized: "По времени суток")).tag(0)
                    Text(String(localized: "Мотивационное")).tag(3)
                    Text(String(localized: "Только имя")).tag(1)
                    Text(String(localized: "Название месяца")).tag(2)
                    Text(String(localized: "Без приветствия")).tag(4)
                }
            }
            .listRowBackground(Palette.card)

            Section {
                Picker(String(localized: "Шрифт"), selection: Binding(get: { s.fontStyle }, set: { v in store.updateSettings { $0.fontStyle = v } })) {
                    Text(String(localized: "Округлый")).tag(0)
                    Text(String(localized: "Системный")).tag(1)
                    Text(String(localized: "С засечками")).tag(2)
                    Text(String(localized: "Моноширинный")).tag(3)
                }
                Text("1 234,56 €").font(.system(.largeTitle, design: Prefs.fontDesign, weight: .bold)).frame(maxWidth: .infinity)
            }
            .listRowBackground(Palette.card)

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
            .listRowBackground(Palette.card)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(String(localized: "Оформление"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Частицы: облако точек кружит по кольцу; доля цветных — прогресс бюджета.
struct ParticleRing: View {
    var progress: Double
    var tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Seed { var angle: Double; var radius: Double; var speed: Double; var size: Double; var phase: Double }
    private static let seeds: [Seed] = {
        var g = SystemRandomNumberGenerator()
        return (0..<140).map { _ in
            Seed(angle: .random(in: 0..<(2 * .pi), using: &g), radius: .random(in: -14...14, using: &g),
                 speed: .random(in: 0.05...0.22, using: &g), size: .random(in: 1.5...4, using: &g), phase: .random(in: 0..<(2 * .pi), using: &g))
        }
    }()

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2 - 18
                let lit = Int((Double(Self.seeds.count) * progress).rounded())
                for (i, s) in Self.seeds.enumerated() {
                    let a = s.angle + t * s.speed
                    let rr = r + s.radius + sin(t * 1.3 + s.phase) * 3
                    let p = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
                    let on = i < lit
                    let alpha = on ? 0.55 + 0.45 * (0.5 + 0.5 * sin(t * 2 + s.phase)) : 0.16
                    let rect = CGRect(x: p.x - s.size / 2, y: p.y - s.size / 2, width: s.size, height: s.size)
                    ctx.fill(Path(ellipseIn: rect), with: .color(on ? tint.opacity(alpha) : Palette.ink.opacity(alpha)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}
