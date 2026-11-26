import SwiftUI

@main
struct SpendApp: App {
    @State private var store = SpendStore()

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
