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

    var id: String {
        switch self {
        case .entry(let c): return "entry-\(c.id)"
        case .hub(let p): return "hub-\(p.map { "\($0)" } ?? "")"
        case .detail(let id): return "detail-\(id)"
        case .scan: return "scan"
        case .phrase: return "phrase"
        case .voice: return "voice"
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
}

struct RootView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var showPro = false
    @State private var pro = ProStore()
    @State private var route: Route?
    @State private var locked = false

    var body: some View {
        content.tint(Palette.accent)
            .grayscale(store.settings.monochrome ? 1 : 0)
    }

    @ViewBuilder private var content: some View {
        ZStack {
            AppBackground(solid: store.settings.solidPanels)
            if store.settings.onboardingDone {
                HomeView(route: $route)
                    .id(store.settings.accentHex)
                    .safeAreaInset(edge: .bottom) { hubBar }
                    .transition(.opacity)
                // Контент не «пролезает» под статус-бар при прокрутке.
                VStack(spacing: 0) {
                    Rectangle().fill(.ultraThinMaterial)
                        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.55), .init(color: .clear, location: 1)],
                                             startPoint: .top, endPoint: .bottom))
                        .frame(height: 64)
                    Spacer()
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            } else {
                OnboardingView()
                    .transition(.opacity)
            }
            if locked { LockView(locked: $locked).transition(.opacity).zIndex(10) }
        }
        .overlay(alignment: .top) {
            if let t = store.toast {
                ToastView(toast: t)
                    .padding(.top, 6)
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
                .grayscale(store.settings.monochrome ? 1 : 0)
        }
        .onOpenURL(perform: handle)
        .onReceive(NotificationCenter.default.publisher(for: .deviceDidShake)) { _ in
            if store.settings.shakeToAdd, store.settings.onboardingDone, route == nil { route = .entry(EntryConfig()) }
        }
        .sheet(isPresented: $showPro) { ProView() }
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
                LiveTrials.sync(store.data)
                if let p = PendingRoute.take() { open(p) }
                Task { await store.refreshRates() }
                if store.data.settings.saveLocation || store.data.activeTrip != nil { LocationOnce.shared.start() }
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

    // MARK: Нижняя капсула Hub

    private var hubBar: some View {
        HStack(spacing: 12) {
            Button { route = .hub(nil) } label: {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .semibold))
                    Text(String(localized: "Поиск и разделы")).font(.system(.body, design: .rounded))
                    Spacer()
                    Image(systemName: "square.grid.2x2.fill").font(.system(size: 15)).foregroundStyle(Palette.muted)
                }
                .foregroundStyle(Palette.ink.opacity(0.8))
                .padding(.horizontal, 20)
                .frame(height: 60)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.1)))
            }
            .buttonStyle(PressStyle())

            if store.settings.homeScanButton {
                Button { route = .scan } label: {
                    Image(systemName: "doc.viewfinder").font(.system(size: 20, weight: .semibold)).foregroundStyle(Palette.ink)
                        .frame(width: 52, height: 52).background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Palette.ink.opacity(0.1)))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(String(localized: "Сканировать чек"))
            }
            if store.settings.homeVoiceButton {
                Button { route = .voice } label: {
                    Image(systemName: "mic.fill").font(.system(size: 20, weight: .semibold)).foregroundStyle(Palette.ink)
                        .frame(width: 52, height: 52).background(.ultraThinMaterial, in: Circle())
                        .overlay(Circle().strokeBorder(Palette.ink.opacity(0.1)))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(String(localized: "Сказать голосом"))
            }
            Button { route = .entry(EntryConfig()) } label: {
                Image(systemName: "plus")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 60, height: 60)
                    .background(
                        Circle().fill(LinearGradient(colors: [Palette.accent, Palette.accent.opacity(0.75)], startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().strokeBorder(LinearGradient(colors: [Color.white.opacity(0.6), .clear], startPoint: .top, endPoint: .center), lineWidth: 1))
                    )
                    .shadow(color: Palette.accent.opacity(0.7), radius: 5)
                    .shadow(color: Palette.accent.opacity(0.45), radius: 22, y: 4)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(String(localized: "Новая трата"))
            .popoverTip(store.data.txns.count >= 1 ? QuickWaysTip() : nil, arrowEdge: .bottom)
            .contextMenu {
                Button { route = .entry(EntryConfig(kind: .expense)) } label: { Label(String(localized: "Расход"), systemImage: "arrow.up.right") }
                Button { route = .entry(EntryConfig(kind: .income)) } label: { Label(String(localized: "Доход"), systemImage: "arrow.down.left") }
                Button { route = .entry(EntryConfig(kind: .transfer)) } label: { Label(String(localized: "Перевод"), systemImage: "arrow.left.arrow.right") }
                Divider()
                Button { route = .scan } label: { Label(String(localized: "Сканировать чек"), systemImage: "doc.viewfinder") }
                Button { route = .phrase } label: { Label(String(localized: "Ввести фразой"), systemImage: "text.bubble") }
                Button { route = .voice } label: { Label(String(localized: "Сказать голосом"), systemImage: "mic") }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 4)
        .background(
            LinearGradient(stops: [.init(color: Palette.bg.opacity(0), location: 0), .init(color: Palette.bg.opacity(0.9), location: 0.45), .init(color: Palette.bg, location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        )
    }

    @ViewBuilder
    private func sheet(for r: Route) -> some View {
        switch r {
        case .entry(let c):
            // Экран ввода всегда тёмный: калькулятор с цветным свечением так читается лучше.
            EntrySheet(config: c)
                .presentationDetents([.large])
                .presentationCornerRadius(36)
        case .hub(let page):
            HubSheet(initial: page) { r in route = r }
                .presentationDetents(page == nil ? [.medium, .large] : [.large])
                .presentationCornerRadius(36)
                .presentationBackground(store.settings.solidPanels ? AnyShapeStyle(Palette.bg) : AnyShapeStyle(.ultraThinMaterial))
        case .detail(let id):
            NavigationStack { TransactionDetailView(id: id) }
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(36)
        case .scan:
            ScanView { result in
                route = .entry(result)
            }
        case .phrase, .voice:
            PhraseEntryView(startVoice: r == .voice)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(36)
        }
    }

    // MARK: Диплинки: spend://add?category=cafe, spend://scan, spend://hub/analytics

    private func handle(_ url: URL) {
        guard url.scheme == "spend" else { return }
        let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let q = Dictionary(uniqueKeysWithValues: (comps?.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        switch url.host {
        case "add":
            var c = EntryConfig()
            c.categoryID = q["category"]
            if let k = q["kind"].flatMap(TxKind.init(rawValue:)) { c.kind = k }
            c.source = q["source"] == "widget" ? .widget : .manual
            route = .entry(c)
        case "scan": route = .scan
        case "phrase": route = .phrase
        case "voice": route = .voice
        case "hub": route = .hub(HubPage(rawValue: url.lastPathComponent))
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
        if DebugFlags.args.contains("-onboarding") { store.updateSettings { $0.onboardingDone = false } }
        guard let r = DebugFlags.route else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            switch r {
            case "entry": route = .entry(EntryConfig())
            case "entry-amount": route = .entry(EntryConfig(amount: 12.5, categoryID: "cafe.coffee", merchant: "Starbucks"))
            case "scan": route = .scan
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
