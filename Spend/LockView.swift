import LocalAuthentication
import SwiftUI

/// Экран блокировки Face ID.
struct LockView: View {
    @Binding var locked: Bool
    @State private var failed = false

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "faceid")
                    .font(.system(size: 56, weight: .regular))
                    .foregroundStyle(Palette.accent)
                Text(String(localized: "Spend заблокирован")).font(.system(.title3, design: .rounded).weight(.bold))
                Text(String(localized: "Ваши траты видны только вам")).font(.subheadline).foregroundStyle(Palette.muted)
                Button(String(localized: "Разблокировать")) { authenticate() }
                    .font(.system(.headline, design: .rounded))
                    .padding(.horizontal, 26).padding(.vertical, 14)
                    .background(Capsule().fill(Palette.accent.opacity(0.18)))
                    .foregroundStyle(Palette.accent)
                    .padding(.top, 8)
            }
        }
        .onAppear { authenticate() }
    }

    private func authenticate() {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            locked = false
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: String(localized: "Откройте Spend")) { ok, _ in
            DispatchQueue.main.async {
                if ok { withAnimation { locked = false } } else { failed = true }
            }
        }
    }
}

enum Biometrics {
    static func authenticate(reason: String) async -> Bool {
        let ctx = LAContext()
        var error: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { return false }
        return (try? await ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)) ?? false
    }
}
