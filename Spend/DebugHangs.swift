#if DEBUG
import SwiftUI

/// Только для CI-видео (`-hangs`): меряет, на сколько замирает главный поток, и показывает это поверх экрана.
@MainActor @Observable
final class HangMeter {
    static let shared = HangMeter()
    var last = 0
    var worst = 0

    nonisolated static func start() {
        Thread.detachNewThread {
            while true {
                let sem = DispatchSemaphore(value: 0)
                let t0 = Date()
                DispatchQueue.main.async { sem.signal() }
                sem.wait()
                let ms = Int(Date().timeIntervalSince(t0) * 1000)
                if ms > 80 {
                    DispatchQueue.main.async {
                        HangMeter.shared.last = ms
                        HangMeter.shared.worst = max(HangMeter.shared.worst, ms)
                    }
                }
                Thread.sleep(forTimeInterval: 0.03)
            }
        }
    }
}

struct HangBadge: View {
    @State private var meter = HangMeter.shared
    var body: some View {
        Text(verbatim: "hang \(meter.last) ms · max \(meter.worst) ms")
            .font(.caption2.monospacedDigit().weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(.red.opacity(0.75)))
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(.top, 2)
            .allowsHitTesting(false)
    }
}
#endif
