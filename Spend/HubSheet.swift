import SwiftUI

/// Все разделы приложения — вместо таб-бара.
enum HubPage: String, Hashable, CaseIterable, Identifiable {
    case transactions, analytics, budgets, recurring, goals, trackers, accounts, categories,
         history, templates, rules, autoImport, siri, settings, currency, wishlist, reminders, general, homeEditor,
         shopping, trips, debts, merchants, bankImport, yearRecap, family, entrySettings,
         warranties, loyalty, prices, week, spendMap, live, loan, work, business, assets, calendar, appearance, tags, forecast, score, help, ask
    var id: String { rawValue }

    var title: String {
        switch self {
        case .transactions: return String(localized: "Операции")
        case .analytics: return String(localized: "Аналитика")
        case .budgets: return String(localized: "Бюджеты")
        case .recurring: return String(localized: "Платежи")
        case .goals: return String(localized: "Цели")
        case .trackers: return String(localized: "Отказ от привычки")
        case .accounts: return String(localized: "Счета")
        case .categories: return String(localized: "Категории")
        case .history: return String(localized: "История")
        case .templates: return String(localized: "Шаблоны")
        case .rules: return String(localized: "Правила")
        case .autoImport: return String(localized: "Автоимпорт")
        case .siri: return String(localized: "Siri и Команды")
        case .settings: return String(localized: "Настройки")
        case .currency: return String(localized: "Валюта")
        case .wishlist: return String(localized: "Хотелки")
        case .reminders: return String(localized: "Напоминания")
        case .general: return String(localized: "Общие")
        case .homeEditor: return String(localized: "Карточки на главной")
        case .shopping: return String(localized: "Поход в магазин")
        case .trips: return String(localized: "Поездки")
        case .debts: return String(localized: "Долги")
        case .merchants: return String(localized: "Магазины")
        case .bankImport: return String(localized: "SMS банка")
        case .yearRecap: return String(localized: "Итоги года")
        case .family: return String(localized: "Семья")
        case .entrySettings: return String(localized: "Ввод операции")
        case .warranties: return String(localized: "Гарантии")
        case .loyalty: return String(localized: "Карты лояльности")
        case .prices: return String(localized: "Цены товаров")
        case .week: return String(localized: "Неделя в историях")
        case .spendMap: return String(localized: "Карта трат")
        case .live: return String(localized: "На экране блокировки")
        case .loan: return String(localized: "Калькулятор кредита")
        case .work: return String(localized: "Работа и смены")
        case .business: return String(localized: "Бизнес")
        case .assets: return String(localized: "Активы")
        case .calendar: return String(localized: "Календарь платежей")
        case .appearance: return String(localized: "Оформление")
        case .tags: return String(localized: "Теги")
        case .forecast: return String(localized: "Прогноз")
        case .score: return String(localized: "Ваш балл")
        case .help: return String(localized: "Справочник")
        case .ask: return String(localized: "Спросить Spend")
        }
    }

    var symbol: String {
        switch self {
        case .transactions: return "list.bullet.rectangle.portrait.fill"
        case .analytics: return "chart.bar.xaxis"
        case .budgets: return "chart.pie.fill"
        case .recurring: return "arrow.triangle.2.circlepath"
        case .goals: return "target"
        case .trackers: return "leaf.fill"
        case .accounts: return "building.columns.fill"
        case .categories: return "folder.fill"
        case .history: return "clock.arrow.circlepath"
        case .templates: return "bookmark.fill"
        case .rules: return "wand.and.stars"
        case .autoImport: return "bolt.horizontal.fill"
        case .siri: return "waveform"
        case .settings: return "gearshape.fill"
        case .currency: return "eurosign.arrow.circlepath"
        case .wishlist: return "gift.fill"
        case .reminders: return "bell.badge.fill"
        case .general: return "slider.horizontal.3"
        case .homeEditor: return "square.grid.2x2.fill"
        case .shopping: return "cart.fill"
        case .trips: return "airplane"
        case .debts: return "arrow.left.arrow.right.circle.fill"
        case .merchants: return "storefront.fill"
        case .bankImport: return "message.fill"
        case .yearRecap: return "sparkles.rectangle.stack.fill"
        case .family: return "person.2.fill"
        case .entrySettings: return "keyboard"
        case .warranties: return "checkmark.shield.fill"
        case .loyalty: return "creditcard.and.123"
        case .prices: return "chart.line.uptrend.xyaxis.circle.fill"
        case .week: return "play.square.stack.fill"
        case .spendMap: return "map.fill"
        case .live: return "iphone.gen3.radiowaves.left.and.right"
        case .loan: return "function"
        case .work: return "clock.badge.checkmark.fill"
        case .business: return "briefcase.fill"
        case .assets: return "chart.line.uptrend.xyaxis"
        case .calendar: return "calendar"
        case .appearance: return "paintpalette.fill"
        case .tags: return "tag.fill"
        case .forecast: return "chart.line.uptrend.xyaxis.circle.fill"
        case .score: return "heart.fill"
        case .help: return "questionmark.circle.fill"
        case .ask: return "sparkles"
        }
    }

    var color: Color {
        switch self {
        case .transactions: return Palette.blue
        case .analytics: return Palette.orange
        case .budgets: return Palette.lime
        case .recurring: return Color(hex: 0x818CF8)
        case .goals: return Palette.coral
        case .trackers: return Palette.lime
        case .accounts: return Palette.blue
        case .categories: return Palette.sky
        case .history: return Palette.violet
        case .templates: return Color(hex: 0x8B5CF6)
        case .rules: return Palette.amber
        case .autoImport: return Palette.cyan
        case .siri: return Palette.magenta
        case .settings: return Palette.muted
        case .currency: return Palette.accent
        case .wishlist: return Color(hex: 0xF472B6)
        case .reminders: return Palette.coral
        case .general: return Palette.blue
        case .homeEditor: return Palette.accent
        case .shopping: return Color(hex: 0x22C55E)
        case .trips: return Palette.sky
        case .debts: return Palette.amber
        case .merchants: return Palette.blue
        case .bankImport: return Palette.lime
        case .yearRecap: return Color(hex: 0xF472B6)
        case .family: return Palette.violet
        case .entrySettings: return Palette.accent
        case .warranties: return Palette.sky
        case .loyalty: return Palette.amber
        case .prices: return Palette.coral
        case .week: return Palette.violet
        case .spendMap: return Palette.income
        case .live: return Palette.blue
        case .loan: return Palette.sky
        case .work: return Palette.amber
        case .business: return Color(hex: 0xA3A3A3)
        case .assets: return Palette.income
        case .calendar: return Palette.coral
        case .appearance: return Palette.coral
        case .tags: return Palette.blue
        case .forecast: return Color(hex: 0x818CF8)
        case .score: return Palette.coral
        case .help: return Palette.blue
        case .ask: return Palette.violet
        }
    }

    @ViewBuilder var destination: some View {
        #if DEBUG
        // Снимки в CI (`-open`): сразу подробный экран вместо второго перехода — двойной переход при запуске терялся.
        if let v = DebugFlags.value("-open"), [.tags, .trackers, .trips].contains(self) {
            DebugOpenDetail(page: self, value: v)
        } else {
            pageView.background(Palette.bg.ignoresSafeArea())
        }
        #else
        // У каждого раздела один фон: в светлой теме белые карточки лежат на тёплой бумаге, а не на белом.
        pageView.background(Palette.bg.ignoresSafeArea())
        #endif
    }

    @ViewBuilder private var pageView: some View {
        switch self {
        case .transactions: TransactionsView()
        case .analytics: AnalyticsView()
        case .budgets: BudgetsView()
        case .recurring: RecurringView()
        case .goals: AccountsGoalsView(tab: 1)
        case .trackers: TrackersView()
        case .accounts: AccountsGoalsView(tab: 0)
        case .categories: CategoriesView()
        case .history: HistoryView()
        case .templates: TemplatesView()
        case .rules: RulesView()
        case .autoImport: AutoImportView()
        case .siri: SiriView()
        case .settings: SettingsView()
        case .currency: CurrencyView()
        case .wishlist: WishlistView()
        case .reminders: ReminderSettingsView()
        case .general: GeneralSettingsView()
        case .homeEditor: HomeEditorView()
        case .shopping: ShoppingView()
        case .trips: TravelModeView()
        case .debts: DebtsView()
        case .merchants: MerchantsView()
        case .bankImport: BankImportView()
        case .yearRecap: YearRecapView()
        case .family: FamilyView()
        case .entrySettings: EntrySettingsView()
        case .warranties: WarrantiesView()
        case .loyalty: LoyaltyView()
        case .prices: PricesView()
        case .week: WeekStoriesList()
        case .spendMap: SpendingMapView()
        case .live: LiveMoneyView()
        case .loan: LoanCalculatorView()
        case .work: WorkView()
        case .business: BusinessView()
        case .assets: AssetsView()
        case .calendar: PaymentsCalendarView()
        case .appearance: AppearanceView()
        case .tags: TagsView()
        case .forecast: ForecastView()
        case .score: ScoreView()
        case .help: HelpView()
        case .ask: AskView()
        }
    }
}

/// Стек вкладки: те же переходы, что и в «Разделах».
struct TabStack<Content: View>: View {
    @Environment(SpendStore.self) private var store
    @Namespace private var zoom
    @ViewBuilder var content: Content

    var body: some View {
        NavigationStack {
            content
                .navigationDestination(for: HubPage.self) { page in
                    // У каждого раздела — свой свет в шапке; если у экрана свой фон, он закрывает этот.
                    page.destination.environment(store).environment(\.hideAmounts, store.hide)
                        .backdrop(page.color)
                }
                .navigationDestination(for: UUID.self) { id in
                    TransactionDetailView(id: id).environment(store)
                        .navigationTransition(.zoom(sourceID: id, in: zoom))
                }
        }
        .environment(\.zoomNS, zoom)
    }
}

struct HubSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var initial: HubPage?
    /// Встроен во вкладку «Разделы»: без кнопки закрытия.
    var embedded = false
    var onRoute: (Route) -> Void = { _ in }

    @State private var path = NavigationPath()
    @Namespace private var zoom
    @State private var query = ""
    @AppStorage("pinnedPages") private var pinnedRaw = ""
    @AppStorage("hiddenPages") private var hiddenRaw = ""
    @AppStorage("pinnedTitle") private var pinnedTitle = ""
    @State private var renamingPinned = false
    @State private var pinnedDraft = ""
    /// Свои разделы: JSON-список {id, title, pages}.
    @AppStorage("customSections") private var customRaw = ""
    /// Разделы, показанные плитками (id своего раздела или "pinned").
    @AppStorage("tileSections") private var tileRaw = ""
    /// Крупные плитки (во всю ширину).
    @AppStorage("wideTiles") private var wideRaw = ""
    @State private var naming: NamingTarget?
    @State private var nameDraft = ""

    private enum NamingTarget: Identifiable {
        case newSection(HubPage)
        case rename(String)
        var id: String {
            switch self {
            case .newSection(let p): return "new-" + p.rawValue
            case .rename(let s): return "rename-" + s
            }
        }
    }
    @FocusState private var searching: Bool

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: DS.s14) {
                    searchBar
                    if query.isEmpty { tiles } else { results }
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, DS.s24)
            }
            .scrollDismissesKeyboard(.interactively)
            .backdrop()
            .alert(String(localized: "Название раздела"), isPresented: Binding(get: { naming != nil }, set: { if !$0 { naming = nil } })) {
                TextField(String(localized: "Например, «Каждый день»"), text: $nameDraft)
                Button(String(localized: "Готово")) {
                    let name = nameDraft.trimmingCharacters(in: .whitespaces)
                    guard !name.isEmpty, let target = naming else { naming = nil; return }
                    switch target {
                    case .newSection(let p):
                        let id = UUID().uuidString
                        saveCustom(customSections + [CustomSection(id: id, title: name, pages: [])])
                        move(p, to: id)
                    case .rename(let id):
                        var list = customSections
                        if let i = list.firstIndex(where: { $0.id == id }) { list[i].title = name }
                        saveCustom(list)
                    }
                    naming = nil
                }
                Button(String(localized: "Отмена"), role: .cancel) { naming = nil }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HubPage.self) { page in
                page.destination
                    .environment(store)
                    .environment(\.hideAmounts, store.hide)
                    .backdrop(page.color)
                    .navigationTransition(.zoom(sourceID: page, in: zoom))
            }
            .navigationDestination(for: UUID.self) { id in
                TransactionDetailView(id: id).environment(store)
                    .navigationTransition(.zoom(sourceID: id, in: zoom))
            }
        }
        .environment(\.zoomNS, zoom)
        .onAppear {
            if let p = initial, path.isEmpty { path.append(p) }
        }
    }

    // MARK: Поиск

    private var searchBar: some View {
        HStack(spacing: DS.s10) {
            HStack(spacing: DS.s8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Palette.muted)
                TextField(String(localized: "Поиск: разделы, траты, суммы"), text: $query)
                    .focused($searching)
                    .submitLabel(.search)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").accessibilityLabel(Text("Очистить")).foregroundStyle(Palette.muted) }
                }
            }
            .padding(.horizontal, DS.s16)
            .frame(height: 52)
            .background(Capsule().fill(Palette.ink.opacity(0.08)))
            if !embedded { GlassButton(symbol: "xmark", size: 48) { dismiss() } }
        }
        .padding(.top, embedded ? 8 : 20)
    }

    // MARK: Плитки

    private var tiles: some View {
        let d = store.data
        return VStack(spacing: DS.s12) {
            pinnedAccounts(d)
            HStack(spacing: DS.s12) {
                VStack(spacing: DS.s12) {
                    HStack(spacing: DS.s12) {
                        roundTile(String(localized: "Бюджеты"), "chart.pie.fill", Palette.lime) { path.append(HubPage.budgets) }
                            .matchedTransitionSource(id: HubPage.budgets, in: zoom)
                        if embedded {
                            // Аналитика уже есть во вкладках — здесь её место занимает прогноз.
                            roundTile(HubPage.forecast.title, HubPage.forecast.symbol, Palette.orange) { path.append(HubPage.forecast) }
                                .matchedTransitionSource(id: HubPage.forecast, in: zoom)
                        } else {
                            roundTile(String(localized: "Аналитика"), "chart.bar.fill", Palette.orange) { path.append(HubPage.analytics) }
                                .matchedTransitionSource(id: HubPage.analytics, in: zoom)
                        }
                    }
                    HStack(spacing: DS.s12) {
                        roundTile(String(localized: "Скан чека"), "doc.viewfinder", Palette.cyan) { onRoute(.scan) }
                        roundTile(String(localized: "Фразой"), "text.bubble.fill", Palette.violet) { onRoute(.phrase) }
                    }
                }
                .padding(DS.s14)
                .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(Palette.card))
                VStack(spacing: DS.s12) {
                    wideTile(String(localized: "Цели"), subtitle: d.goals.isEmpty ? String(localized: "Начать") : String(localized: "\(d.goals.count) \(plural(d.goals.count, String(localized: "цель"), String(localized: "цели"), String(localized: "целей")))"), "target", Palette.coral) { path.append(HubPage.goals) }
                    wideTile(String(localized: "Отказ"), subtitle: d.trackers.first.map { String(localized: "\($0.days()) дн. без") } ?? String(localized: "Начать"), "leaf.fill", Palette.lime) { path.append(HubPage.trackers) }
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s12), count: 4), spacing: DS.s12) {
                squareTile(.autoImport, title: "Apple Pay", symbol: "apple.logo", tint: Palette.ink)
                    .popoverTip(UserDefaults(suiteName: SharedStore.appGroup)?.object(forKey: "lastWalletImport") == nil ? ApplePayTip() : nil)
                squareTile(.recurring, title: String(localized: "Платежи"))
                squareTile(.categories)
                squareTile(.accounts)
            }
            let pinned = pinnedRaw.split(separator: ",").compactMap { HubPage(rawValue: String($0)) }
            if !pinned.isEmpty {
                sectionView(pinnedTitle.isEmpty ? String(localized: "Закреплённые") : pinnedTitle, pinned, kind: .pinned)
                    .alert(String(localized: "Название раздела"), isPresented: $renamingPinned) {
                        TextField(String(localized: "Закреплённые"), text: $pinnedDraft)
                        Button(String(localized: "Готово")) { pinnedTitle = pinnedDraft.trimmingCharacters(in: .whitespaces) }
                        Button(String(localized: "Отмена"), role: .cancel) {}
                    }
            }
            ForEach(customSections) { c in
                sectionView(c.title, c.pages.compactMap(HubPage.init(rawValue:)), kind: .custom(c.id))
            }
            listSection(String(localized: "Деньги"), [.transactions, .tags, .shopping, .trips, .debts, .merchants, .wishlist, .currency, .templates].filter { !embedded || $0 != .transactions }).edgeSoftening()
            listSection(String(localized: "Учёт"), [.ask, .week, .spendMap, .loyalty, .prices, .live, .loan, .forecast, .score, .calendar, .assets, .work, .business, .warranties].filter { !embedded || $0 != .forecast }).edgeSoftening()
            listSection(String(localized: "Вместе"), [.family, .yearRecap]).edgeSoftening()
            listSection(String(localized: "Автоматизация"), [.autoImport, .bankImport, .siri, .rules]).edgeSoftening()
            listSection(String(localized: "Ещё"), [.history, .settings, .help]).edgeSoftening()
            if !hiddenRaw.isEmpty {
                Button { withAnimation(.snappy) { hiddenRaw = "" } } label: {
                    Label(String(localized: "Показать скрытые разделы: \(hiddenRaw.split(separator: ",").count)"), systemImage: "eye")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        .frame(maxWidth: .infinity).frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
            Text("Spend \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.caption).foregroundStyle(Palette.faint).padding(.top, DS.s8)
        }
    }

    private func pinnedAccounts(_ d: AppData) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s10) {
                ForEach(d.visibleAccounts) { a in
                    Button { path.append(HubPage.accounts) } label: {
                        HStack(spacing: DS.s10) {
                            Image(systemName: a.kind.symbol).font(.system(.subheadline, weight: .semibold))
                                .foregroundStyle(Color(hex: a.colorHex))
                                .frame(width: DS.iconM, height: DS.iconM)
                                .background(RoundedRectangle(cornerRadius: DS.rM).fill(Color(hex: a.colorHex).opacity(0.18)))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(a.name).font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                                Text(Money.format(d.balance(of: a), a.currency)).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                            }
                        }
                        .padding(.leading, DS.s8).padding(.trailing, DS.s16).padding(.vertical, DS.s8)
                        .background(Capsule().fill(Palette.ink.opacity(0.06)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func roundTile(_ title: String, _ symbol: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s8) {
                Image(systemName: symbol)
                    .font(.system(.title2, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: DS.iconXL, height: DS.iconXL)
                    .background(IconPlate(tint: tint))
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
    }

    private func wideTile(_ title: String, subtitle: String, _ symbol: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.s12) {
                Image(systemName: symbol)
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: DS.iconL, height: DS.iconL)
                    .background(IconPlate(tint: tint))
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(title).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Text(subtitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.7)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.s14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(Palette.card))
        }
        .buttonStyle(PressStyle())
    }

    private func squareTile(_ page: HubPage, title: String? = nil, symbol: String? = nil, tint: Color? = nil) -> some View {
        Button { path.append(page) } label: {
            VStack(spacing: DS.s8) {
                Image(systemName: symbol ?? page.symbol)
                    .font(.system(.title3, weight: .semibold))
                    .foregroundStyle(tint ?? page.color)
                    .frame(width: 48, height: 48)
                    .background(IconPlate(tint: (tint ?? page.color)))
                Text(title ?? page.title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.ink.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, DS.s12)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.card))
        }
        .buttonStyle(PressStyle())
    }

    /// Главное о разделе прямо в строке списка.
    private func status(_ p: HubPage) -> String? {
        let d = store.data
        switch p {
        case .debts:
            let open = d.debts.filter { !$0.closed }
            let late = open.filter { ($0.due ?? .distantFuture) < Date() }.count
            return late > 0 ? String(localized: "просрочено: \(late)") : (open.isEmpty ? nil : "\(open.count)")
        case .wishlist:
            let n = d.wishes.filter { !$0.bought }.count
            return n > 0 ? "\(n)" : nil
        case .shopping:
            let n = d.settings.shoppingList.count
            return n > 0 ? String(localized: "в списке: \(n)") : nil
        case .warranties: return d.warranties.isEmpty ? nil : "\(d.warranties.count)"
        case .loyalty: return d.loyaltyCards.isEmpty ? nil : "\(d.loyaltyCards.count)"
        case .prices: return d.personalInflation.map { pct($0) }
        case .week: return nil
        case .spendMap: return nil
        case .live: return nil
        case .loan: return nil
        case .templates: return d.templates.isEmpty ? nil : "\(d.templates.count)"
        case .trips: return d.trips.isEmpty ? nil : "\(d.trips.count)"
        case .goals:
            guard !d.goals.isEmpty else { return nil }
            return String(localized: "\(d.goals.count) \(plural(d.goals.count, String(localized: "цель"), String(localized: "цели"), String(localized: "целей")))")
        case .budgets:
            return d.budgetShare.map { String(localized: "потрачено") + " \(Int(($0 * 100).rounded()))%" }
        default: return nil
        }
    }

    private func share(_ p: HubPage) -> Double? {
        switch p {
        case .budgets: return store.data.budgetShare
        default: return nil
        }
    }

    private func movePinned(_ p: HubPage, by step: Int) {
        var list = pinnedRaw.split(separator: ",").map(String.init)
        guard let i = list.firstIndex(of: p.rawValue), list.indices.contains(i + step) else { return }
        list.swapAt(i, i + step)
        withAnimation(.snappy) { pinnedRaw = list.joined(separator: ",") }
    }

    private func togglePin(_ p: HubPage) {
        var list = pinnedRaw.split(separator: ",").map(String.init)
        if let i = list.firstIndex(of: p.rawValue) { list.remove(at: i) } else { list.insert(p.rawValue, at: 0) }
        withAnimation(.snappy) { pinnedRaw = list.joined(separator: ",") }
    }

    // MARK: Свои разделы и плитки

    struct CustomSection: Codable, Identifiable, Equatable {
        var id: String
        var title: String
        var pages: [String]
    }

    private enum SectionKind: Equatable {
        case pinned
        case custom(String)
        var key: String {
            switch self {
            case .pinned: return "pinned"
            case .custom(let id): return id
            }
        }
    }

    private var customSections: [CustomSection] {
        (try? JSONDecoder().decode([CustomSection].self, from: Data(customRaw.utf8))) ?? []
    }

    private func saveCustom(_ list: [CustomSection]) {
        let json = (try? JSONEncoder().encode(list)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
        withAnimation(DS.Motion.move) { customRaw = list.isEmpty ? "" : json }
    }

    private func set(_ raw: String) -> Set<String> { Set(raw.split(separator: ",").map(String.init)) }

    private func toggleTiles(_ key: String) {
        var s = set(tileRaw)
        if s.contains(key) { s.remove(key) } else { s.insert(key) }
        withAnimation(DS.Motion.move) { tileRaw = s.sorted().joined(separator: ",") }
    }

    private func toggleWide(_ p: HubPage) {
        var s = set(wideRaw)
        if s.contains(p.rawValue) { s.remove(p.rawValue) } else { s.insert(p.rawValue) }
        withAnimation(DS.Motion.move) { wideRaw = s.sorted().joined(separator: ",") }
    }

    /// Перенести раздел в свой раздел (из любого места).
    private func move(_ p: HubPage, to id: String) {
        var list = customSections
        for i in list.indices { list[i].pages.removeAll { $0 == p.rawValue } }
        if let i = list.firstIndex(where: { $0.id == id }) { list[i].pages.append(p.rawValue) }
        var pins = pinnedRaw.split(separator: ",").map(String.init)
        pins.removeAll { $0 == p.rawValue }
        pinnedRaw = pins.joined(separator: ",")
        saveCustom(list)
    }

    private func removeFromCustom(_ p: HubPage) {
        var list = customSections
        for i in list.indices { list[i].pages.removeAll { $0 == p.rawValue } }
        saveCustom(list)
    }

    @ViewBuilder
    private func moveMenu(_ p: HubPage) -> some View {
        Menu {
            ForEach(customSections) { c in
                Button(c.title) { move(p, to: c.id) }
            }
            Button { nameDraft = ""; naming = .newSection(p) } label: { Label(String(localized: "Новый раздел…"), systemImage: "plus") }
        } label: { Label(String(localized: "Переместить в свой раздел"), systemImage: "folder") }
    }

    /// Закреплённый или свой раздел: списком или плитками (обычными и во всю ширину).
    @ViewBuilder
    private func sectionView(_ title: String, _ all: [HubPage], kind: SectionKind) -> some View {
        let hidden = set(hiddenRaw)
        let pages = all.filter { !hidden.contains($0.rawValue) }
        if set(tileRaw).contains(kind.key), !pages.isEmpty {
            let wide = set(wideRaw)
            VStack(alignment: .leading, spacing: DS.s8) {
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted).padding(.leading, DS.s6).padding(.top, DS.s8)
                    .contextMenu { sectionMenu(kind) }
                ForEach(tileRows(pages, wide: wide), id: \.self) { row in
                    HStack(spacing: DS.s12) {
                        ForEach(row, id: \.self) { p in
                            pageTile(p, wide: row.count == 1 && wide.contains(p.rawValue), kind: kind)
                        }
                        if row.count == 1 && !wide.contains(row[0].rawValue) { Color.clear.frame(maxWidth: .infinity) }
                    }
                }
            }
        } else if case .custom = kind {
            if pages.isEmpty {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted).padding(.leading, DS.s6).padding(.top, DS.s8)
                    Text(String(localized: "Пусто. Долгое нажатие на любой раздел → «Переместить в свой раздел»."))
                        .font(.footnote).foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(padding: DS.s16, radius: DS.r2XL)
                }
                .contextMenu { sectionMenu(kind) }
            } else {
                listSection(title, pages, keepPinned: true, kind: kind)
            }
        } else {
            listSection(title, pages, keepPinned: true, kind: kind)
        }
    }

    @ViewBuilder
    private func sectionMenu(_ kind: SectionKind) -> some View {
        Button { toggleTiles(kind.key) } label: {
            set(tileRaw).contains(kind.key)
                ? Label(String(localized: "Показать списком"), systemImage: "list.bullet")
                : Label(String(localized: "Показать плитками"), systemImage: "square.grid.2x2")
        }
        switch kind {
        case .pinned:
            Button { pinnedDraft = pinnedTitle; renamingPinned = true } label: { Label(String(localized: "Переименовать раздел"), systemImage: "pencil") }
        case .custom(let id):
            Button { nameDraft = customSections.first { $0.id == id }?.title ?? ""; naming = .rename(id) } label: {
                Label(String(localized: "Переименовать раздел"), systemImage: "pencil")
            }
            if let i = customSections.firstIndex(where: { $0.id == id }) {
                if i > 0 {
                    Button { moveSection(i, by: -1) } label: { Label(String(localized: "Выше"), systemImage: "arrow.up") }
                }
                if i < customSections.count - 1 {
                    Button { moveSection(i, by: 1) } label: { Label(String(localized: "Ниже"), systemImage: "arrow.down") }
                }
            }
            Button(role: .destructive) { saveCustom(customSections.filter { $0.id != id }) } label: {
                Label(String(localized: "Удалить раздел"), systemImage: "trash")
            }
        }
    }

    private func moveSection(_ i: Int, by step: Int) {
        var list = customSections
        list.swapAt(i, i + step)
        withAnimation(.snappy) { saveCustom(list) }
    }

    /// Крупная плитка занимает строку целиком, обычные идут парами.
    private func tileRows(_ pages: [HubPage], wide: Set<String>) -> [[HubPage]] {
        var rows: [[HubPage]] = []
        var pending: HubPage?
        for p in pages {
            if wide.contains(p.rawValue) {
                rows.append([p])
            } else if let first = pending {
                rows.append([first, p]); pending = nil
            } else {
                pending = p
            }
        }
        if let p = pending { rows.append([p]) }
        return rows
    }

    private func pageTile(_ p: HubPage, wide: Bool, kind: SectionKind) -> some View {
        Button { path.append(p) } label: {
            Group {
                if wide {
                    HStack(spacing: DS.s14) {
                        Image(systemName: p.symbol).font(.system(.title3, weight: .semibold)).foregroundStyle(p.color)
                            .frame(width: DS.iconL, height: DS.iconL).background(IconPlate(tint: p.color))
                        VStack(alignment: .leading, spacing: DS.s4) {
                            Text(p.title).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).lineLimit(1)
                            Text(status(p) ?? String(localized: "Открыть")).font(.footnote).monospacedDigit()
                                .foregroundStyle(Palette.muted).lineLimit(1)
                            if let v = share(p) {
                                Capsule().fill(Palette.ink.opacity(0.08)).frame(height: 4)
                                    .overlay(alignment: .leading) {
                                        GeometryReader { g in Capsule().fill(p.color).frame(width: g.size.width * min(v, 1)) }
                                    }
                                    .padding(.top, DS.s4)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                    }
                    .frame(maxWidth: .infinity, minHeight: DS.controlL + DS.s16, alignment: .leading)
                } else {
                    HStack(spacing: DS.s10) {
                        Image(systemName: p.symbol).font(.system(.body, weight: .semibold)).foregroundStyle(p.color)
                            .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: p.color))
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(p.title).font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(Palette.ink).lineLimit(2).minimumScaleFactor(0.85)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(status(p) ?? String(localized: "Открыть")).font(.caption).monospacedDigit()
                                .foregroundStyle(Palette.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: DS.controlM, alignment: .leading)
                }
            }
            .padding(DS.s14)
            .background(
                RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.card)
                    .overlay(alignment: .topTrailing) {
                        if wide {
                            Circle().fill(p.color.opacity(0.16)).frame(width: 120).blur(radius: DS.s24).offset(x: 30, y: -50)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
            )
        }
        .buttonStyle(PressStyle())
        .matchedTransitionSource(id: p, in: zoom)
        .contextMenu {
            Button { toggleWide(p) } label: {
                set(wideRaw).contains(p.rawValue)
                    ? Label(String(localized: "Обычная плитка"), systemImage: "square")
                    : Label(String(localized: "Крупная плитка"), systemImage: "rectangle")
            }
            moveMenu(p)
            if case .custom = kind {
                Button { removeFromCustom(p) } label: { Label(String(localized: "Убрать из раздела"), systemImage: "minus.circle") }
            } else {
                Button { togglePin(p) } label: { Label(String(localized: "Открепить"), systemImage: "pin.slash") }
            }
            sectionMenu(kind)
        }
    }

    @ViewBuilder
    private func listSection(_ title: String, _ all: [HubPage], keepPinned: Bool = false, kind: SectionKind? = nil) -> some View {
        let pinnedSet = Set(pinnedRaw.split(separator: ",").map(String.init))
        let hiddenSet = Set(hiddenRaw.split(separator: ",").map(String.init))
        let customSet = Set(customSections.flatMap(\.pages))
        let pages = (keepPinned ? all : all.filter { !pinnedSet.contains($0.rawValue) && !customSet.contains($0.rawValue) }).filter { !hiddenSet.contains($0.rawValue) }
        if !pages.isEmpty {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted).padding(.leading, DS.s6).padding(.top, DS.s8)
                .contextMenu { if let kind { sectionMenu(kind) } }
            VStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { i in
                    let p = pages[i]
                    Button { path.append(p) } label: {
                        HStack(spacing: DS.s14) {
                            Image(systemName: p.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(p.color)
                                .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: p.color))
                            Text(p.title).font(.system(.body, design: .rounded)).foregroundStyle(Palette.ink)
                            Spacer()
                            if let s = status(p) {
                                Text(s).font(.footnote).monospacedDigit().foregroundStyle(p == .debts && s.contains(":") ? Palette.coral : Palette.muted)
                            }
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                        }
                        .padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .matchedTransitionSource(id: p, in: zoom)
                    .contextMenu {
                        Button { togglePin(p) } label: {
                            Label(pinnedSet.contains(p.rawValue) ? String(localized: "Открепить") : String(localized: "Закрепить наверху"),
                                  systemImage: pinnedSet.contains(p.rawValue) ? "pin.slash" : "pin")
                        }
                        moveMenu(p)
                        if p != .settings {
                            Button {
                                withAnimation(.snappy) { hiddenRaw = (hiddenRaw.split(separator: ",").map(String.init) + [p.rawValue]).joined(separator: ",") }
                            } label: { Label(String(localized: "Скрыть раздел"), systemImage: "eye.slash") }
                        }
                        if case .custom = kind {
                            Button { removeFromCustom(p) } label: { Label(String(localized: "Убрать из раздела"), systemImage: "minus.circle") }
                            Button { toggleTiles(kind?.key ?? "") } label: { Label(String(localized: "Показать плитками"), systemImage: "square.grid.2x2") }
                        } else if keepPinned {
                            if i > 0 {
                                Button { movePinned(p, by: -1) } label: { Label(String(localized: "Выше"), systemImage: "arrow.up") }
                            }
                            if i < pages.count - 1 {
                                Button { movePinned(p, by: 1) } label: { Label(String(localized: "Ниже"), systemImage: "arrow.down") }
                            }
                            Button { pinnedDraft = pinnedTitle; renamingPinned = true } label: { Label(String(localized: "Переименовать раздел"), systemImage: "pencil") }
                            Button { toggleTiles("pinned") } label: { Label(String(localized: "Показать плитками"), systemImage: "square.grid.2x2") }
                        }
                    }
                    if i < pages.count - 1 { Divider().padding(.leading, 62).opacity(0.4) }
                }
            }
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.card))
        }
        }
    }

    // MARK: Результаты поиска

    private var results: some View {
        let d = store.data
        let q = query.lowercased().trimmingCharacters(in: .whitespaces)
        let pages = HubPage.allCases.filter { $0.title.lowercased().contains(q) }
        let amount = AmountParser.parse(q)
        let found = d.txns.filter { t in
            d.title(of: t).lowercased().contains(q) || t.note.lowercased().contains(q) || t.merchant.lowercased().contains(q)
                || t.tags.contains { $0.contains(q) } || (d.category(t.categoryID)?.name.lowercased().contains(q) ?? false)
                || (amount != nil && abs(t.amount - (amount ?? 0)) < 0.005)
        }.sorted { $0.date > $1.date }.prefix(50)
        return VStack(alignment: .leading, spacing: DS.s12) {
            // Похоже на вопрос — сразу предлагаем спросить Spend.
            if q.count >= 6, q.contains(" ") {
                NavigationLink { AskView(initial: query).environment(store) } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: "sparkles").font(.headline).foregroundStyle(Palette.violet)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Спросить Spend")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text("«\(query)»").font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.faint)
                    }
                    .padding(DS.s14).background(RoundedRectangle(cornerRadius: DS.rXL).fill(Palette.violet.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
            if !pages.isEmpty {
                Text(String(localized: "Разделы")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                ForEach(pages) { p in
                    Button { path.append(p) } label: {
                        Label(p.title, systemImage: p.symbol).foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(DS.s14).background(RoundedRectangle(cornerRadius: DS.rXL).fill(Palette.ink.opacity(0.06)))
                    }
                }
            }
            if !found.isEmpty {
                Text(String(localized: "Операции · \(found.count)")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted).padding(.top, DS.s6)
                VStack(spacing: DS.s12) {
                    ForEach(Array(found)) { t in
                        NavigationLink(value: t.id) { TxnRow(txn: t, showDate: true) }.buttonStyle(.plain).txnMenu(t)
                    }
                }
                .card()
            }
            if pages.isEmpty && found.isEmpty && !(q.count >= 6 && q.contains(" ")) {
                EmptyState(symbol: "magnifyingglass", title: String(localized: "Ничего не нашлось"), subtitle: String(localized: "Попробуйте название, заметку, тег или сумму."))
            }
        }
    }
}

#if DEBUG
private struct DebugOpenDetail: View {
    @Environment(SpendStore.self) private var store
    let page: HubPage
    let value: String

    var body: some View {
        switch page {
        case .tags:
            // Имена тегов в демо зависят от языка: если такого нет, берём второй по порядку (как «#друзья»).
            let all = store.data.allTags
            TagDetailView(tag: all.contains(value) ? value : (all.count > 1 ? all[1] : all.first ?? value))
        case .trackers: if let t = store.data.trackers.first { TrackerDetailView(id: t.id) }
        case .trips: if let t = store.data.trips.first(where: { $0.end < Date() }) { TripDetailView(tripID: t.id) }
        default: EmptyView()
        }
    }
}
#endif
