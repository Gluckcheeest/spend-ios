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

// MARK: - Живой фон

/// Медленно переливающийся неоновый градиент под всем приложением; чуть сдвигается от наклона телефона.
struct LivingBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let paused = reduceMotion || phase != .active || ProcessInfo.processInfo.isLowPowerModeEnabled
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: paused)) { tl in
            mesh(tl.date.timeIntervalSinceReferenceDate)
        }
        .ignoresSafeArea()
        .onAppear { if !reduceMotion { Tilt.start() } }
        .onDisappear { Tilt.stop() }
        .onChange(of: phase) { _, p in if p == .active { if !reduceMotion { Tilt.start() } } else { Tilt.stop() } }
        .accessibilityHidden(true)
    }

    private func mesh(_ t: Double) -> some View {
        let tx = Float(Tilt.x) * 0.07, ty = Float(Tilt.y) * 0.07
        func w(_ a: Double, _ s: Double) -> Float { Float(sin(t * s + a)) * 0.09 }
        let bg = Palette.bg
        let cyan = Color(hex: 0x22D3EE)
        let a = bg.mix(with: Palette.accent, by: 0.42)
        let v = bg.mix(with: Palette.violet, by: 0.40)
        let c = bg.mix(with: cyan, by: 0.26)
        let v2 = bg.mix(with: Palette.violet, by: 0.16)
        let a2 = bg.mix(with: Palette.accent, by: 0.14)
        let points: [SIMD2<Float>] = [
            SIMD2(0, 0), SIMD2(0.5 + w(0.5, 0.13), 0), SIMD2(1, 0),
            SIMD2(0, 0.30 + w(0, 0.21)), SIMD2(0.5 + w(1, 0.17) + tx, 0.28 + w(2, 0.23) + ty), SIMD2(1, 0.33 + w(3, 0.19)),
            SIMD2(0, 0.62 + w(4, 0.15)), SIMD2(0.5 + w(5, 0.20) - tx, 0.66 + w(6, 0.18) - ty), SIMD2(1, 0.60 + w(7, 0.22)),
            SIMD2(0, 1), SIMD2(0.5 + w(8, 0.11), 1), SIMD2(1, 1),
        ]
        return MeshGradient(width: 3, height: 4, points: points, colors: [
            a, bg, v,
            bg, v2, c,
            c, bg, a2,
            bg, v2, bg,
        ])
    }
}

/// Живое свечение только за кольцом на главной: сверху яркое, к середине экрана гаснет в сплошной фон.
struct HomeAura: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if !Prefs.solid && !reduceTransparency {
            LivingBackground()
                .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black.opacity(0.5), location: 0.3), .init(color: .clear, location: 0.62)],
                                     startPoint: .top, endPoint: .bottom).ignoresSafeArea())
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
            .offset(y: shown ? 0 : 14)
            .onAppear {
                guard !shown else { return }
                if reduceMotion { shown = true } else {
                    withAnimation(.spring(duration: 0.45).delay(Double(min(index, 6)) * 0.05)) { shown = true }
                }
            }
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
                .frame(width: 30, height: 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "Как это считается"))
        .popover(isPresented: $shown) {
            Text(text)
                .font(.subheadline)
                .foregroundStyle(Palette.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(16)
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
