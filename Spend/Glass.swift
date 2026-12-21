import CoreMotion
import SwiftUI
import UIKit

// MARK: - Наклон телефона (для живого фона)

/// Простые статические значения без наблюдения: фон читает их в своём таймере и не перерисовывает остальной интерфейс.
enum Tilt {
    nonisolated(unsafe) static var x = 0.0
    nonisolated(unsafe) static var y = 0.0
    nonisolated(unsafe) private static let manager = CMMotionManager()

    static func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30
        manager.startDeviceMotionUpdates(to: .main) { motion, _ in
            guard let a = motion?.attitude else { return }
            x = max(-1, min(1, a.roll / 0.6))
            y = max(-1, min(1, (a.pitch - 0.6) / 0.6))
        }
    }

    static func stop() {
        manager.stopDeviceMotionUpdates()
        x = 0; y = 0
    }
}

// MARK: - Живой свет

/// Всплеск света после записи траты. Фон читает время в своём таймере, кольцо слушает уведомление.
enum Pulse {
    nonisolated(unsafe) static var at = Date.distantPast
    static let notification = Notification.Name("spendPulse")
    /// Бюджет только что превышен: кольцо коротко покачивается.
    static let overNotification = Notification.Name("spendOverBudget")

    nonisolated(unsafe) static var lastID: UUID?

    static func fire(_ id: UUID? = nil) {
        lastID = id
        at = Date()
        NotificationCenter.default.post(name: notification, object: nil)
    }

    /// 1 сразу после записи, 0 через полторы секунды.
    static func level(_ now: Date) -> Double {
        let t = now.timeIntervalSince(at)
        guard t >= 0, t < 1.5 else { return 0 }
        let x = t / 1.5
        return (1 - x) * (1 - x)
    }
}

/// Тёплый свет за главным показателем: оживает при открытии и после записи траты, чуть сдвигается от наклона телефона. Цвет говорит о бюджете: в норме — акцент, при перерасходе — коралл.
struct LivingBackground: View {
    var tint: Color = Palette.accent
    var tint2: Color = Palette.accent2
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    @Environment(\.colorScheme) private var scheme
    /// Свет двигается только по событию (открытие экрана, запись траты) и затем замирает: без бесконечной пульсации.
    @State private var awakeUntil = Date.distantPast
    @State private var stamp = Date()

    var body: some View {
        let awake = stamp < awakeUntil
        let paused = !awake || reduceMotion || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: paused)) { tl in
            mesh(tl.date.timeIntervalSinceReferenceDate, flash: Pulse.level(tl.date))
        }
        .ignoresSafeArea()
        .task(id: awakeUntil) {
            guard awakeUntil > Date() else { return }
            if !reduceMotion { Tilt.start() }
            try? await Task.sleep(for: .seconds(max(0, awakeUntil.timeIntervalSinceNow)))
            Tilt.stop()
            stamp = Date()
        }
        .onAppear { wake(3) }
        .onDisappear { Tilt.stop() }
        .onChange(of: phase) { _, p in if p == .active { wake(3) } else { Tilt.stop() } }
        .onReceive(NotificationCenter.default.publisher(for: Pulse.notification)) { _ in wake(2.5) }
        .accessibilityHidden(true)
    }

    private func wake(_ seconds: Double) {
        guard !reduceMotion else { return }
        stamp = Date()
        awakeUntil = Date().addingTimeInterval(seconds)
    }

    private func mesh(_ t: Double, flash: Double) -> some View {
        let tx = Float(Tilt.x) * 0.07, ty = Float(Tilt.y) * 0.07
        func w(_ a: Double, _ s: Double) -> Float { Float(sin(t * s + a)) * 0.08 }
        let k = 1 + 0.55 * flash
        let bg = Palette.bg
        func m(_ c: Color, _ by: Double) -> Color { bg.mix(with: c, by: min(0.9, by * k)) }
        let dark = scheme == .dark
        // Тёмная тема: самый яркий свет — у верхнего края, второй тон (к розовому) держит цвет сочным,
        // чтобы тёплый акцент на чёрном не уходил в бурый.
        let core = m(tint, dark ? 0.62 : 0.40)
        let warm = m(tint2, dark ? 0.44 : 0.30)
        let rose = m(tint2, dark ? 0.5 : 0.34)
        let rose2 = m(tint2, dark ? 0.24 : 0.14)
        let edge = m(tint, dark ? 0.16 : 0.08)
        let f = Float(flash) * 0.05
        let points: [SIMD2<Float>] = [
            SIMD2(0, 0), SIMD2(0.5 + w(0.5, 0.13), 0), SIMD2(1, 0),
            SIMD2(0, 0.26 + w(0, 0.21)), SIMD2(0.56 + w(1, 0.17) + tx, 0.30 + w(2, 0.23) + ty + f), SIMD2(1, 0.30 + w(3, 0.19)),
            SIMD2(0, 0.58 + w(4, 0.15) + f), SIMD2(0.42 + w(5, 0.20) - tx, 0.62 + w(6, 0.18) - ty + f), SIMD2(1, 0.56 + w(7, 0.22) + f),
            SIMD2(0, 1), SIMD2(0.5 + w(8, 0.11), 1), SIMD2(1, 1),
        ]
        return MeshGradient(width: 3, height: 4, points: points, colors: dark ? [
            warm, core, rose,
            rose2, warm, rose2,
            edge, rose2, edge,
            bg, bg, bg,
        ] : [
            warm, core, rose,
            rose2, warm, rose2,
            edge, rose2, edge,
            bg, bg, bg,
        ])
    }
}

/// Свет только в верхней части главной: к середине экрана гаснет в сплошной фон.
struct HomeAura: View {
    var over = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if !Prefs.solid && !reduceTransparency {
            LivingBackground(tint: over ? Palette.coral : Palette.indigo, tint2: over ? Palette.amber : Palette.blue)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.6), location: 0.32), .init(color: .clear, location: 0.66)],
                                     startPoint: .top, endPoint: .bottom).ignoresSafeArea())
                .animation(.easeInOut(duration: 0.8), value: over)
        }
    }
}

/// Тот же свет, но неподвижный и тихий — шапка листов и внутренних экранов.
struct SheetGlow: View {
    var tint: Color = Palette.accent
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if !Prefs.solid && !reduceTransparency {
            Group {
                if scheme == .dark {
                    // Тёмная тема: цвет раздела заливает шапку и сочно гаснет к чёрному —
                    // без бурой мути от слабого цвета на чёрном.
                    ZStack {
                        LinearGradient(stops: [.init(color: tint.opacity(0.38), location: 0),
                                               .init(color: tint.opacity(0.16), location: 0.42),
                                               .init(color: tint.opacity(0.06), location: 0.72),
                                               .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                        EllipticalGradient(colors: [tint.opacity(0.42), tint.opacity(0.1), .clear], center: .init(x: 0.62, y: -0.05),
                                           startRadiusFraction: 0, endRadiusFraction: 0.7)
                            .blendMode(.plusLighter)
                        EllipticalGradient(colors: [Palette.indigo.opacity(0.18), .clear], center: .init(x: 0.08, y: 0.02),
                                           startRadiusFraction: 0, endRadiusFraction: 0.5)
                    }
                    .frame(height: 480)
                } else {
                    // Светлая тема: чистая цветная заливка шапки на холодной белой бумаге —
                    // ярко у верха, мягко тает к середине, без серой мути.
                    ZStack {
                        LinearGradient(stops: [.init(color: tint.opacity(0.26), location: 0),
                                               .init(color: tint.opacity(0.11), location: 0.45),
                                               .init(color: tint.opacity(0.03), location: 0.75),
                                               .init(color: .clear, location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                        EllipticalGradient(colors: [tint.opacity(0.30), tint.opacity(0.06), .clear], center: .init(x: 0.66, y: -0.05),
                                           startRadiusFraction: 0, endRadiusFraction: 0.7)
                        EllipticalGradient(colors: [Palette.indigo.opacity(0.12), .clear], center: .init(x: 0.06, y: 0.02),
                                           startRadiusFraction: 0, endRadiusFraction: 0.5)
                    }
                    .frame(height: 440)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Стекло (только слой управления)

extension View {
    /// Системное стекло: Liquid Glass на iOS 26, Material на iOS 18. Только для кнопок и панелей, не для контента.
    @ViewBuilder
    func glass<S: Shape>(_ shape: S, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular.interactive(), in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape).overlay(shape.stroke(Palette.ink.opacity(0.1), lineWidth: 1))
        }
    }

    /// Таб-бар сворачивается при прокрутке вниз (iOS 26).
    @ViewBuilder
    func minimizingTabBar() -> some View {
        if #available(iOS 26.0, *) { self.tabBarMinimizeBehavior(.onScrollDown) } else { self }
    }

    /// Появление блока: один раз, снизу вверх, с небольшой задержкой по порядку.
    func entrance(_ index: Int) -> some View { modifier(Entrance(index: index)) }

    /// Значок один раз «подпрыгивает» при появлении.
    func bounceOnAppear() -> some View { modifier(BounceOnAppear()) }
}

private struct Entrance: ViewModifier {
    var index: Int
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 18)
            .scaleEffect(shown ? 1 : 0.97, anchor: .top)
            .blur(radius: shown ? 0 : 6)
            .edgeSoftening(!reduceMotion)
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true } else {
                    withAnimation(DS.Motion.stagger(index)) { shown = true }
                }
            }
    }
}

extension View {
    /// Блок у края прокрутки чуть уменьшается и гаснет: лента «уходит вглубь», а не обрезается.
    @ViewBuilder
    func edgeSoftening(_ on: Bool = true) -> some View {
        if on {
            scrollTransition(.interactive.threshold(.visible(0.12))) { c, phase in
                c.scaleEffect(phase.isIdentity ? 1 : 0.965).opacity(phase.isIdentity ? 1 : 0.55)
            }
        } else { self }
    }
}

private struct BounceOnAppear: ViewModifier {
    @State private var tick = 0
    func body(content: Content) -> some View {
        content.symbolEffect(.bounce, value: tick).onAppear { tick += 1 }
    }
}

/// Тактильный отклик без привязки к виду: превышение бюджета и т. п.
enum Haptic {
    static func warning() {
        guard Prefs.haptics else { return }
        DispatchQueue.main.async { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    }

    static func error() {
        guard Prefs.haptics else { return }
        DispatchQueue.main.async { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    }

    static func success() {
        guard Prefs.haptics else { return }
        DispatchQueue.main.async { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    }
}

extension AppData {
    var isOverBudget: Bool {
        guard let b = settings.monthlyBudget, b > 0 else { return false }
        return spent(in: budgetSpan) > b
    }
}

// MARK: - Объяснения

/// Маленькая «i» рядом с показателем: по нажатию объясняет, как он считается.
struct InfoDot: View {
    var text: String
    @State private var shown = false

    var body: some View {
        Button { shown = true } label: {
            Image(systemName: "info.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Palette.muted)
                .frame(width: DS.iconS, height: DS.iconS)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Как это считается"))
        .popover(isPresented: $shown) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(DS.s16)
                .frame(width: 280, alignment: .leading)
                .presentationCompactAdaptation(.popover)
        }
    }
}

extension View {
    /// Подпись с «i» справа, в одну строку.
    func explained(_ text: String) -> some View {
        HStack(spacing: 0) { self; InfoDot(text: text) }
    }

    /// То же, но подпись остаётся по центру: «i» висит сбоку.
    func explainedCentered(_ text: String?) -> some View {
        overlay(alignment: .trailing) { if let text { InfoDot(text: text).offset(x: 30) } }
    }

    /// График один раз «вырастает»: столбцы снизу вверх, линии слева направо.
    func reveal(_ edge: Edge = .bottom) -> some View { modifier(Reveal(edge: edge)) }

    @ViewBuilder
    func zoomSource(_ id: some Hashable, in ns: Namespace.ID?) -> some View {
        if let ns { matchedTransitionSource(id: id, in: ns) } else { self }
    }
}

private struct Reveal: ViewModifier {
    var edge: Edge
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .mask(Rectangle()
                .scaleEffect(x: edge == .leading ? (shown ? 1 : 0) : 1, y: edge == .bottom ? (shown ? 1 : 0) : 1,
                             anchor: edge == .leading ? .leading : .bottom)
                .padding(-8))
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true } else { withAnimation(.spring(duration: 0.7).delay(0.15)) { shown = true } }
            }
    }
}

private struct ZoomNSKey: EnvironmentKey { static let defaultValue: Namespace.ID? = nil }
extension EnvironmentValues {
    /// Пространство имён стека: строка операции «раскрывается» в свою карточку.
    var zoomNS: Namespace.ID? {
        get { self[ZoomNSKey.self] }
        set { self[ZoomNSKey.self] = newValue }
    }
}

// MARK: - Меню операции

/// Долгое нажатие на операцию в любом списке: изменить, повторить, удалить (с возвратом).
private struct TxnMenu: ViewModifier {
    @Environment(SpendStore.self) private var store
    var txn: Txn
    @State private var editing: Txn?

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button { editing = txn } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                Button { store.duplicate(txn) } label: { Label(String(localized: "Повторить сегодня"), systemImage: "plus.square.on.square") }
                if txn.kind != .transfer {
                    Button { store.makeRecurring(txn) } label: { Label(String(localized: "Повторять каждый месяц"), systemImage: "arrow.triangle.2.circlepath") }
                }
                if txn.kind == .expense {
                    Button { store.addWarranty(for: txn) } label: { Label(String(localized: "Добавить гарантию"), systemImage: "checkmark.seal") }
                }
                Button(role: .destructive) { store.delete(txn) } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
            }
            .sheet(item: $editing) { t in
                EntrySheet(config: EntryConfig(existing: t)).environment(store)
            }
    }
}

extension View {
    func txnMenu(_ t: Txn) -> some View { modifier(TxnMenu(txn: t)) }
}
