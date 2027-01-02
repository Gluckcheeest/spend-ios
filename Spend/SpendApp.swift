import SwiftUI

@main
struct SpendApp: App {
    @UIApplicationDelegateAdaptor(SpendAppDelegate.self) private var appDelegate
    @State private var store = SpendStore()

    init() {
        SpendTips.configure()
        CrashReports.start()
        // Календарь выбора даты остаётся цветным: белая отметка дня на белом не читается.
        UIDatePicker.appearance().tintColor = UIColor(Palette.accent)
    }

    var body: some Scene {
        WindowGroup {
            DebugGalleryOr {
                RootView()
            }
                .dismissKeyboardOnTapOutside()
                .scrollIndicators(.hidden)
                .environment(store)
                .environment(\.hideAmounts, store.hide)
                .environment(\.iconStyle, store.settings.iconStyle)
                .environment(\.squareIcons, store.settings.squareIcons)
                .fontDesign(Prefs.fontDesign)
                .preferredColorScheme(DebugFlags.args.contains("-light") ? .light : DebugFlags.args.contains("-onboarding") ? .dark
                    : store.settings.themeByTime ? ((7..<20).contains(Cal.current.component(.hour, from: Date())) ? .light : .dark) : store.settings.theme == 1 ? nil : store.settings.theme == 2 ? .light : .dark)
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

/// Отладочные галереи для снимков: виджеты, живые активности и лист «Поделиться» — без домашнего экрана.
private struct DebugGalleryOr<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        #if DEBUG
        if DebugFlags.args.contains("-widgets") {
            WidgetGallery().preferredColorScheme(DebugFlags.args.contains("-light") ? .light : .dark)
        } else if DebugFlags.args.contains("-share-demo") {
            ShareView(model: ShareModel.demo).preferredColorScheme(.dark).tint(Palette.accent)
        } else {
            content
        }
        #else
        content
        #endif
    }
}
