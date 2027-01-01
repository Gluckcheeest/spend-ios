import CoreSpotlight
import SwiftUI

/// Что открыть поверх главной.
enum Route: Identifiable, Hashable {
    case entry(EntryConfig)
    case hub(HubPage?)
    case detail(UUID)
    case scan
    case phrase
    case voice
    case card(UUID)
    /// «Мои питомцы».
    case pets
    /// Аналитика «Питомцы», при желании сразу по одному питомцу.
    case petsStats(UUID?)
    /// Ближайшие списания: календарь-лента и список по дням.
    case upcoming

    var id: String {
        switch self {
        case .entry(let c): return "entry-\(c.id)"
        case .hub(let p): return "hub-\(p.map { "\($0)" } ?? "")"
        case .detail(let id): return "detail-\(id)"
        case .scan: return "scan"
        case .phrase: return "phrase"
        case .voice: return "voice"
        case .card(let id): return "card-\(id)"
        case .pets: return "pets"
        case .upcoming: return "upcoming"
        case .petsStats(let id): return "pets-stats-\(id?.uuidString ?? "all")"
        }
    }
}

/// Параметры экрана ввода: новая запись, правка или заготовка из скана/шаблона.
struct EntryConfig: Hashable {
    var id = UUID()
    var existing: Txn? = nil
    var kind: TxKind = .expense
    var amount: Double? = nil
    var currency: String? = nil
    var categoryID: String? = nil
    var accountID: UUID? = nil
    var toAccountID: UUID? = nil
    var note: String = ""
    var merchant: String = ""
    var date: Date? = nil
    var source: TxSource = .manual
    /// Скидка по карте магазина, найденная в чеке.
    var loyaltySaved: Double? = nil
}

enum AppTab: String, Hashable {
    case home, transactions, analytics, more, add
}

struct RootView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPro = false
    /// Быстрые действия по долгому нажатию на «+».
    @State private var keyboardShown = false
    @State private var fan = false
    @State private var fanTracker = FanTracker()
    @State private var pro = ProStore()
    @State private var route: Route?
    @State private var locked = false
    @State private var tab: AppTab = .home

    var body: some View {
        content.tint(Palette.control)
            .grayscale(store.settings.monochrome ? 1 : 0)
    }

    @ViewBuilder private var content: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            if store.settings.onboardingDone {
                tabs.transition(.opacity)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
            if locked { LockView(locked: $locked).transition(.opacity).zIndex(10) }
            FlightLayer().zIndex(15)
            #if DEBUG
            if DebugFlags.args.contains("-hangs") { HangBadge().zIndex(20) }
            #endif
        }
        .overlay(alignment: .top) {
            if let t = store.toast {
                ToastView(toast: t)
                    .padding(.top, DS.s6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: store.settings.onboardingDone)
        .sheet(item: $route) { r in
            sheet(for: r)
                .environment(store)
                .environment(\.hideAmounts, store.hide)
                .environment(\.iconStyle, store.settings.iconStyle)
                .environment(\.squareIcons, store.settings.squareIcons)
                .fontDesign(Prefs.fontDesign)
                .tint(Palette.control)
                .toggleStyle(NeutralToggleStyle())
                .modifier(DebugTypeSize())
                .grayscale(store.settings.monochrome ? 1 : 0)
        }
        .onOpenURL(perform: handle)
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in
            if store.settings.shakeToAdd, store.settings.onboardingDone, route == nil { route = .entry(EntryConfig()) }
        }
        .fullScreenCover(isPresented: $showPro) { ProView() }
        .onContinueUserActivity(CSSearchableItemActionType) { activity in
            if let s = activity.userInfo?[CSSearchableItemActivityIdentifier] as? String, let id = UUID(uuidString: s),
               store.data.txns.contains(where: { $0.id == id }) {
                route = .detail(id)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                store.reload()
                store.pullCloud()
                store.postDue()
                LifeOSBridge.pull(into: store)
                LiveTrials.sync(store.data)
                if let p = PendingRoute.take() { open(p) }
                Task { await store.refreshRates() }
                if store.data.settings.saveLocation || (store.data.activeTrip != nil && LocationOnce.shared.authorized) { LocationOnce.shared.start() }
                if store.data.family.enabled { Task { await store.refreshFamily() } }
            case .background:
                if store.settings.lockWithFaceID { locked = true }
                Reminder.schedule(store.data)
                SpotlightIndex.reindex(store.data)
                AutoBackup.runIfNeeded(store)
            default: break
            }
        }
        .task { await pro.load() }
        .onAppear {
            #if DEBUG
            applyDebugFlags()
            #endif
            if store.settings.lockWithFaceID { locked = true }
            store.postDue()
            if let p = PendingRoute.take() { open(p) }
        }
        .task { await store.refreshRates() }
        .onReceive(NotificationCenter.default.publisher(for: PendingRoute.notification)) { _ in
            if let p = PendingRoute.take() { open(p) }
        }
    }

    // MARK: Вкладки

    /// «+» — отдельная круглая кнопка справа от таб-бара: открывает ввод и не переключает вкладку.
    private var tabs: some View {
        TabView(selection: Binding(get: { tab }, set: { v in
            if v == .add { route = .entry(EntryConfig()) } else { tab = v }
        })) {
            Tab(String(localized: "Главная"), systemImage: "house.fill", value: AppTab.home) {
                HomeView(route: $route).id(store.settings.accentHex)
            }
            Tab(String(localized: "Операции"), systemImage: "list.bullet", value: AppTab.transactions) {
                TabStack { TransactionsView() }
            }
            Tab(String(localized: "Аналитика"), systemImage: "chart.bar.fill", value: AppTab.analytics) {
                TabStack { AnalyticsView() }
            }
            Tab(String(localized: "Разделы"), systemImage: "square.grid.2x2.fill", value: AppTab.more) {
                HubSheet(initial: nil, embedded: true) { r in route = r }
            }
            Tab(String(localized: "Новая трата"), systemImage: "plus", value: AppTab.add, role: .search) {
                Color.clear
            }
        }
        .minimizingTabBar()
        .environment(\.hideAmounts, store.hide)
        // Операции из любых вкладок открываются листом из стекла.
        .txnDetailHost()
        // «+» — системная вкладка, жест на неё не вешается. Поверх лежит невидимая зона того же размера:
        // касание делает то же, что и вкладка, долгое нажатие раскрывает быстрые действия.
        .overlay(alignment: .bottomTrailing) {
            // Пока открыта клавиатура, зоны нет: иначе она ложится на кнопку «Отправить» над клавиатурой
            // (например, в «Спросить Embera») и вместо отправки открывает ввод траты.
            if !keyboardShown && !(tab == .more && store.tabBarHidden) {
            Color.clear
                .frame(width: 64, height: 64)
                .contentShape(Circle())
                .onTapGesture { route = .entry(EntryConfig()) }
                // Зажали — раскрылся веер; не отпуская, ведём палец к пункту (с вибрацией) и отпускаем — он открывается.
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.32)
                        .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                        .onChanged { v in
                            guard case .second(true, let drag) = v else { return }
                            if !fan { withAnimation(.spring(duration: 0.4, bounce: 0.3)) { fan = true } }
                            if let p = drag?.location { fanTracker.highlight = fanTracker.item(at: p) }
                        }
                        .onEnded { _ in
                            if let h = fanTracker.highlight, PlusFan.items.indices.contains(h) {
                                fan = false
                                route = PlusFan.items[h].3
                            }
                            fanTracker.highlight = nil
                        }
                )
                .padding(.trailing, 4).padding(.bottom, -14)
                .accessibilityHidden(true)
                .ignoresSafeArea(.keyboard)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in keyboardShown = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in keyboardShown = false }
        .overlay {
            if fan {
                PlusFan(tracker: fanTracker, close: { withAnimation(.snappy) { fan = false } }) { r in
                    fan = false
                    route = r
                }
                .transition(.opacity)
            }
        }
        .haptic(.impact(weight: .medium), trigger: fan)
        .onAppear {
            #if DEBUG
            if DebugFlags.args.contains("-plus-fan") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { withAnimation { fan = true } } }
            #endif
        }
    }

    @ViewBuilder
    private func sheet(for r: Route) -> some View {
        switch r {
        case .entry(let c):
            // Экран ввода следует теме приложения.
            EntrySheet(config: c)
                .presentationDetents([.large])
                
        case .hub(let page):
            HubSheet(initial: page) { r in route = r }
                // Короткие экраны (семья до настройки) — лист по содержимому, а не во весь экран.
                .presentationDetents(page == nil ? [.medium, .large] : (page == .family && !store.data.family.enabled) ? [.height(720), .large] : [.large])
                
                .themedSheet(Palette.indigo)
        case .detail(let id):
            TxnDetailSheet(id: id) { route = nil }
        case .scan:
            ScanView { result in
                route = .entry(result)
            }
            .presentationDetents([.height(560), .large])
            .presentationDragIndicator(.visible)
        case .card(let id):
            // Карта лояльности с виджета или часов: сразу штрихкод.
            LoyaltyDetailSheet(id: id) { c in route = .hub(.loyalty) }
                
        case .upcoming:
            UpcomingSheet { route = .hub(.recurring) }
                .presentationDetents([.large])
                
        case .pets:
            NavigationStack { PetsView() }
                .presentationDetents([.large])
                
                .themedSheet(Palette.amber)
        case .petsStats(let id):
            NavigationStack { PetsStatsView(petID: id) }
                .presentationDetents([.large])
                
                .themedSheet(Palette.amber)
        case .phrase, .voice:
            PhraseEntryView(startVoice: r == .voice)
                .presentationDetents([.large])
                
                .themedSheet(Palette.violet)
        }
    }

    // MARK: Диплинки: spend://add?category=cafe, spend://scan, spend://hub/analytics

    private func handle(_ url: URL) {
        guard url.scheme == "spend" else { return }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        // Повтор параметра в ссылке (?a=1&a=2) не должен ронять приложение — берём первый.
        let q = Dictionary((comps?.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        switch url.host {
        case "add":
            var c = EntryConfig()
            c.categoryID = q["category"]
            if let k = q["kind"].flatMap(TxKind.init(rawValue:)) { c.kind = k }
            c.source = q["source"] == "widget" ? .widget : .manual
            route = .entry(c)
        case "scan": route = .scan
        case "upcoming": route = .upcoming
        case "phrase": route = .phrase
        case "voice": route = .voice
        case "hub": route = .hub(HubPage(rawValue: url.lastPathComponent))
        case "card": if let id = UUID(uuidString: url.lastPathComponent) { route = .card(id) }
        case "category":
            // spend://category/pets[?pet=Имя] — аналитика «Питомцы», с фильтром по питомцу, если такой есть.
            if let link = PetLink.resolve(url, pets: store.data.pets) { route = .petsStats(link) } else { route = .hub(.analytics) }
        default: break
        }
    }

    private func open(_ pending: String) {
        switch pending {
        case "add": route = .entry(EntryConfig(source: .widget))
        case "scan": route = .scan
        case "phrase": route = .phrase
        case "voice": route = .voice
        default: break
        }
    }

    #if DEBUG
    /// Снимки экрана в CI: `-demo -route hub:analytics`.
    private func applyDebugFlags() {
        if DebugFlags.demo { store.change { $0 = DemoData.make() } }
        if DebugFlags.args.contains("-hangs") { HangMeter.start() }
        if DebugFlags.args.contains("-solid") { store.updateSettings { $0.solidPanels = true } }
        if DebugFlags.args.contains("-auto-add") {
            // Видео в CI: открыть ввод, «записать» трату и показать её полёт в «Недавние».
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(1500))
                route = .entry(EntryConfig(source: .widget))
                try? await Task.sleep(for: .milliseconds(1800))
                let amount = DebugFlags.value("-auto-add").flatMap(Double.init) ?? 12.5
                var t = Txn(kind: .expense, amount: amount, currency: store.data.settings.baseCurrency, accountID: store.data.accounts.first?.id)
                t.categoryID = store.data.recentCategories(.expense, limit: 1).first?.id
                route = nil
                store.save(t, isNew: true)
            }
        }
        if DebugFlags.demo, !DebugFlags.args.contains("-seed-custom") {
            // Снимки не должны наследовать свои разделы из прошлого запуска.
            UserDefaults.standard.removeObject(forKey: "customSections")
        }
        if DebugFlags.args.contains("-seed-custom") {
            UserDefaults.standard.set(#"[{"id":"c1","title":"Каждый день","pages":["shopping","wishlist","calendar","debts"]}]"#, forKey: "customSections")
        }
        if DebugFlags.args.contains("-emoji-cat") {
            store.change { d in
                if let i = d.categories.firstIndex(where: { $0.kind == .expense && $0.parentID == nil }) { d.categories[i].symbol = "🍕" }
            }
        }
        if DebugFlags.args.contains("-empty-sections") {
            store.change { d in
                d = AppData(); d.settings.onboardingDone = true
                d.settings.homeOrder = HomeCard.allCases.map(\.rawValue)
                d.settings.homeHidden = []
                d.txns = [Txn(kind: .expense, amount: 12, currency: d.base, accountID: d.accounts.first?.id)]
            }
        }
        if DebugFlags.args.contains("-no-pets") { store.change { $0.pets = [] } }
        if DebugFlags.args.contains("-family-demo") {
            // Семья для снимков: мои общие траты — продукты и дом, вторая участница — свои за 4 месяца.
            store.change { d in
                let cal = Cal.current, now = Date()
                d.family = FamilyState(enabled: true, name: String(localized: "Дом"), myName: String(localized: "Алекс"), isOwner: true, shareByDefault: false, lastSync: now)
                d.family.shareMode = 1
                d.family.incomes = [String(localized: "Мария"): 2100]
                d.family.budget = 900
                for i in d.txns.indices where d.txns[i].kind == .expense && ["food", "home"].contains(d.topCategory(d.txns[i].categoryID)?.id ?? "") {
                    d.txns[i].shared = true
                }
                var feed: [FamilyTxn] = []
                for m in 0...3 {
                    for (day, amt, title, cat) in [(1, 64.3, "Lidl", "food.super"), (6, 38.0, "Kaufland", "food.super"), (11, 120.0, String(localized: "Коммуналка"), "home.utilities"), (17, 52.4, "Carrefour", "food.super"), (23, 29.9, "IKEA", "home")] {
                        guard let base = cal.date(byAdding: .month, value: -m, to: now), let date = cal.date(byAdding: .day, value: -day, to: base), date <= now else { continue }
                        feed.append(FamilyTxn(id: UUID(), author: String(localized: "Мария"), kind: .expense, amount: amt, currency: "EUR", categoryID: cat, title: title, date: date))
                    }
                }
                d.familyFeed = feed
            }
        }
        if DebugFlags.args.contains("-empty") { store.change { $0 = AppData(); $0.settings.onboardingDone = true } }
        if DebugFlags.args.contains("-onboarding") { store.updateSettings { $0.onboardingDone = false } }
        if DebugFlags.args.contains("-light") { store.updateSettings { $0.theme = 2 } }
        if let t = DebugFlags.value("-tab").flatMap(AppTab.init(rawValue:)) { tab = t }
        guard let r = DebugFlags.route else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            switch r {
            case "entry": route = .entry(EntryConfig())
            case "entry-amount": route = .entry(EntryConfig(amount: 12.5, categoryID: "cafe.coffee", merchant: "Starbucks"))
            case "entry-split": route = .entry(EntryConfig(amount: 84, categoryID: "cafe.coffee", merchant: "Bistro 9"))
            case "entry-pets": route = .entry(EntryConfig(amount: 38.9, categoryID: "pets.food", merchant: "Zooplus"))
            case "pets": route = .pets
            case "pets-stats": route = .petsStats(nil)
            case "pet-stats": route = .petsStats(store.data.activePets.first?.id)
            case "scan": route = .scan
            case "upcoming": route = .upcoming
            case "phrase": route = .phrase
            case "detail": if let t = store.data.txns.max(by: { $0.date < $1.date }) { route = .detail(t.id) }
            case "hub": route = .hub(nil)
            case "transfer":
                let ron = store.data.accounts.first { $0.currency == "RON" }?.id
                route = .entry(EntryConfig(kind: .transfer, amount: 100, toAccountID: ron))
            case "pro": showPro = true
            default:
                if r.hasPrefix("hub:"), let p = HubPage(rawValue: String(r.dropFirst(4))) { route = .hub(p) }
            }
        }
    }
    #endif
}

// MARK: - Встряхивание

extension Notification.Name {
    static let deviceDidShake = Notification.Name("deviceDidShake")
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake { NotificationCenter.default.post(name: .deviceDidShake, object: nil) }
        super.motionEnded(motion, with: event)
    }
}
