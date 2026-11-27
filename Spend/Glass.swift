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

/// Фон приложения: живой градиент, либо сплошной цвет, если включены «сплошные панели».
struct AppBackground: View {
    var solid: Bool

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            if !solid { LivingBackground() }
        }
    }
}

// MARK: - Стекло

extension View {
    /// Стеклянная подложка произвольной формы: размытие, блик сверху-слева, неоновая кромка.
    func glass<S: InsettableShape>(_ shape: S, tint: Color = Palette.accent) -> some View {
        background(
            shape.fill(.ultraThinMaterial)
                .overlay(shape.fill(LinearGradient(colors: [Color.white.opacity(0.10), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                .overlay(shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.34), Color.white.opacity(0.05), tint.opacity(0.28)],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1))
        )
    }
}

/// Тактильный отклик без привязки к виду: превышение бюджета и т. п.
enum Haptic {
    static func warning() {
        guard Prefs.haptics else { return }
        DispatchQueue.main.async { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    }
}

extension AppData {
    var isOverBudget: Bool {
        guard let b = settings.monthlyBudget, b > 0 else { return false }
        return spent(in: budgetSpan) > b
    }
}
