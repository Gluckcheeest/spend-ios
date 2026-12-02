import SwiftUI

@main
struct SpendApp: App {
    @UIApplicationDelegateAdaptor(SpendAppDelegate.self) private var appDelegate
    @State private var store = SpendStore()

    init() {
        SpendTips.configure()
        // Календарь выбора даты остаётся цветным: белая отметка дня на белом не читается.
        UIDatePicker.appearance().tintColor = UIColor(Palette.accent)
        // Переключатели-сегменты: светлая плашка выбранного пункта на тихой дорожке, как у чипов.
        let seg = UISegmentedControl.appearance()
        let size = UIFont.preferredFont(forTextStyle: .footnote).pointSize
        seg.selectedSegmentTintColor = UIColor(Palette.ink)
        seg.setTitleTextAttributes([.foregroundColor: UIColor(Palette.onInk), .font: UIFont.systemFont(ofSize: size, weight: .semibold)], for: .selected)
        seg.setTitleTextAttributes([.foregroundColor: UIColor(Palette.muted), .font: UIFont.systemFont(ofSize: size, weight: .medium)], for: .normal)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.hideAmounts, store.hide)
                .environment(\.iconStyle, store.settings.iconStyle)
                .environment(\.squareIcons, store.settings.squareIcons)
                .fontDesign(Prefs.fontDesign)
                .preferredColorScheme(store.settings.themeByTime ? ((7..<20).contains(Cal.current.component(.hour, from: Date())) ? .light : .dark) : store.settings.theme == 1 ? nil : store.settings.theme == 2 ? .light : .dark)
                .tint(Palette.control)
                .toggleStyle(NeutralToggleStyle())
                .progressViewStyle(RulerProgressStyle())
                .dynamicTypeSize(...DynamicTypeSize.accessibility3)
                .modifier(DebugTypeSize())
                .onReceive(NotificationCenter.default.publisher(for: .familyJoined)) { n in
                    store.change { d in
                        d.family.enabled = true
                        d.family.isOwner = false
                        d.family.name = (n.object as? String) ?? d.family.name
                    }
                    store.show(String(localized: "Вы в семье «\(store.data.family.name)»"), symbol: "person.2.fill")
                    Task { await store.refreshFamily() }
                }
        }
    }
}
