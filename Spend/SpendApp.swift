import SwiftUI

@main
struct SpendApp: App {
    @State private var store = SpendStore()

    init() { SpendTips.configure() }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.hideAmounts, store.hide)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
        }
    }
}
