import SwiftUI

@main
struct SpendApp: App {
    @State private var store = ExpenseStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .preferredColorScheme(.dark)
                .tint(Palette.accent)
        }
        .onChange(of: scenePhase) { _, phase in
            // траты могли добавиться через виджет или «Команды»
            if phase == .active { store.reload() }
        }
    }
}
