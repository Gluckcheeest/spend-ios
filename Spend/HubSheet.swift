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
        case .score: return String(localized: "Финансовый пульс")
        case .help: return String(localized: "Справочник")
        case .ask: return String(localized: "Спросить Embera")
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
        case .score: return "waveform.path.ecg"
        case .help: return "questionmark.circle.fill"
        case .ask: return "sparkles"
        }
    }

    var color: Color {
        switch self {
        case .transactions: return Palette.blue
        case .analytics: return Palette.violet
        case .budgets: return Palette.income
        case .recurring: return Palette.indigo
        case .goals: return Palette.coral
        case .trackers: return Palette.lime
        case .accounts: return Palette.blue
        case .categories: return Palette.sky
        case .history: return Palette.violet
        case .templates: return Color(hex: 0x8B5CF6)
        case .rules: return Palette.cyan
        case .autoImport: return Palette.cyan
        case .siri: return Palette.magenta
        case .settings: return Palette.indigo
        case .currency: return Palette.cyan
        case .wishlist: return Color(hex: 0xF472B6)
        case .reminders: return Palette.coral
        case .general: return Palette.blue
        case .homeEditor: return Palette.indigo
        case .shopping: return Color(hex: 0x22C55E)
        case .trips: return Palette.sky
        case .debts: return Palette.coral
        case .merchants: return Palette.blue
        case .bankImport: return Palette.lime
        case .yearRecap: return Color(hex: 0xF472B6)
        case .family: return Palette.violet
        case .entrySettings: return Palette.indigo
        case .warranties: return Palette.sky
        case .loyalty: return Palette.lime
        case .prices: return Palette.coral
        case .week: return Palette.violet
        case .spendMap: return Palette.income
        case .live: return Palette.blue
        case .loan: return Palette.sky
        case .work: return Palette.sky
        case .business: return Palette.income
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
            pageView.backdrop(color)
        }
        #else
        // У каждого раздела один фон с его светом в шапке: на нём же лежат карточки (в светлой — на тёплой бумаге).
        pageView.backdrop(color)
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
    @Environment(\.dynamicTypeSize) private var typeSize
    private var largeType: Bool { typeSize >= .xxLarge }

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
            .backdrop(Palette.indigo)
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
                    .toolbar(embedded ? .hidden : .automatic, for: .tabBar)
                    // Без zoom: при zoom-переходе отступ под шапку приходил в конце анимации и экран «прыгал».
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
        .onChange(of: path.count) { _, n in if embedded { withAnimation(.snappy) { store.tabBarHidden = n > 0 } } }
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
        return VStack(spacing: DS.s14) {
            // Свой взгляд, а не сетка «пульта»: кошелёк карт, лента «что важно сейчас» и плитки с живыми цифрами.
            walletStrip(d)
            nowStrip(d)
            quickActions
            bento(d)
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
            Text("Embera \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")")
                .font(.caption).foregroundStyle(Palette.faint).padding(.top, DS.s8)
        }
    }

    // MARK: Кошелёк — счета мини-картами

    private func walletStrip(_ d: AppData) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s10) {
                ForEach(d.visibleAccounts) { a in
                    let c = Color(hex: a.colorHex)
                    let bal = d.balance(of: a)
                    Button { path.append(HubPage.accounts) } label: {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack {
                                Image(systemName: a.kind.symbol).font(.footnote.weight(.bold))
                                Spacer(minLength: 0)
                                if let l4 = a.last4 { Text(verbatim: "•• \(l4)").font(.caption2.weight(.semibold)).monospacedDigit() }
                            }
                            Spacer(minLength: DS.s8)
                            Text(Money.format(bal, a.currency)).font(.system(.subheadline, design: .rounded).weight(.bold))
                                .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
                            Text(a.name).font(.caption2.weight(.medium)).opacity(0.85).lineLimit(1)
                        }
                        .foregroundStyle(.white)
                        .padding(DS.s12)
                        .frame(width: 140, height: 88)
                        .background(
                            ZStack {
                                LinearGradient(colors: [c, c.mix(with: .black, by: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                Circle().fill(.white.opacity(0.14)).frame(width: 120).offset(x: 60, y: -40)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
                        )
                        .shadow(color: c.opacity(0.35), radius: 10, y: 5)
                    }
                    .buttonStyle(PressStyle())
                }
                Button { path.append(HubPage.accounts) } label: {
                    Image(systemName: "plus").font(.headline).foregroundStyle(Palette.muted)
                        .frame(width: 56, height: 88)
                        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                            .strokeBorder(Palette.ink.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5])))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text(String(localized: "Счета")))
            }
            .padding(.vertical, DS.s6)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }

    // MARK: Что важно сейчас — живые подсказки из ваших данных

    private struct NowItem: Identifiable {
        let id: String
        let symbol: String
        let tint: Color
        let title: String
        let value: String
        let note: String
        let progress: Double?
        let page: HubPage
    }

    private func nowItems(_ d: AppData) -> [NowItem] {
        var out: [NowItem] = []
        if let per = d.perDayAllowance {
            let today = d.spent(in: Period.day.interval(containing: Date()))
            out.append(NowItem(id: "day", symbol: "sun.max.fill", tint: per - today >= 0 ? Palette.amber : Palette.coral,
                               title: String(localized: "Можно сегодня"), value: Money.format(max(0, per - today), d.base),
                               note: per - today >= 0 ? String(localized: "из \(Money.short(per, d.base)) на день") : String(localized: "Сверх дня на \(Money.format(today - per, d.base))"),
                               progress: per > 0 ? min(1, today / per) : nil, page: .budgets))
        }
        if let r = d.recurring.filter({ $0.isActive && $0.kind == .expense }).min(by: { $0.nextDate < $1.nextDate }) {
            let days = max(0, Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: r.nextDate)).day ?? 0)
            out.append(NowItem(id: "pay", symbol: "arrow.triangle.2.circlepath", tint: Color(hex: r.colorHex),
                               title: r.name, value: Money.format(r.amount, r.currency),
                               note: days == 0 ? String(localized: "Спишется сегодня") : String(localized: "Через \(days) дн. · \(DayFormat.dayMonth(r.nextDate))"),
                               progress: nil, page: .recurring))
        }
        if let g = d.goals.first(where: { $0.completedAt == nil && !$0.isReached }) {
            out.append(NowItem(id: "goal", symbol: g.symbol, tint: Color(hex: g.colorHex),
                               title: g.name, value: "\(Int((g.progress * 100).rounded()))%",
                               note: String(localized: "\(Money.short(g.saved, g.currency)) из \(Money.short(g.target, g.currency))"),
                               progress: g.progress, page: .goals))
        }
        let t = d.debtTotals
        if t.owedToMe > 0 || t.iOwe > 0 {
            out.append(NowItem(id: "debt", symbol: "arrow.left.arrow.right", tint: t.owedToMe >= t.iOwe ? Palette.income : Palette.coral,
                               title: String(localized: "Долги"), value: Money.format(abs(t.owedToMe - t.iOwe), d.base),
                               note: t.owedToMe >= t.iOwe ? String(localized: "вам должны больше") : String(localized: "вы должны больше"),
                               progress: nil, page: .debts))
        }
        if let tr = d.trackers.first {
            out.append(NowItem(id: "tracker", symbol: "leaf.fill", tint: Palette.lime,
                               title: tr.name, value: String(localized: "\(tr.days()) дн."), note: String(localized: "без срывов"),
                               progress: nil, page: .trackers))
        }
        return out
    }

    @ViewBuilder private func nowStrip(_ d: AppData) -> some View {
        let items = nowItems(d)
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: DS.s8) {
                Label(String(localized: "Сейчас важно"), systemImage: "sparkles")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s4)
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s10) {
                        ForEach(items) { it in
                            Button { path.append(it.page) } label: { nowCard(it) }
                                .buttonStyle(PressStyle())
                                .scrollTransition(.interactive, axis: .horizontal) { v, phase in
                                    v.scaleEffect(phase.isIdentity ? 1 : 0.94).opacity(phase.isIdentity ? 1 : 0.7)
                                }
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }

    private func nowCard(_ it: NowItem) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: DS.s8) {
                Image(systemName: it.symbol).font(.footnote.weight(.bold)).foregroundStyle(.white)
                    .frame(width: 28, height: 28).background(Circle().fill(it.tint))
                Text(it.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Palette.faint)
            }
            Text(it.value).font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            if let p = it.progress {
                GeometryReader { g in
                    Capsule().fill(Palette.ink.opacity(0.08))
                        .overlay(alignment: .leading) { Capsule().fill(it.tint).frame(width: max(6, g.size.width * p)) }
                }
                .frame(height: 5)
            }
            Text(it.note).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8).moneyPrivacy(store.hide)
        }
        .padding(DS.s14)
        // С крупным шрифтом карточка шире и выше — текст не обрезается многоточием.
        .frame(width: largeType ? 300 : 236, height: largeType ? 168 : 128, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
            .fill(SurfaceGradient(colors: [it.tint.opacity(0.20)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(it.tint.opacity(0.22)))
    }

    // MARK: Быстрые действия — одна полоса пилюль

    private var quickActions: some View {
        HStack(spacing: DS.s8) {
            actionPill(String(localized: "Скан"), "doc.viewfinder", Palette.cyan) { onRoute(.scan) }
            actionPill(String(localized: "Фразой"), "text.bubble.fill", Palette.violet) { onRoute(.phrase) }
            actionPill(String(localized: "Голос"), "mic.fill", Palette.coral) { onRoute(.voice) }
            actionPill(String(localized: "Перевод"), "arrow.left.arrow.right", Palette.blue) { onRoute(.entry(EntryConfig(kind: .transfer))) }
        }
    }

    private func actionPill(_ title: String, _ symbol: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s6) {
                Image(systemName: symbol).font(.system(.body, weight: .semibold)).foregroundStyle(tint)
                    .symbolRenderingMode(.hierarchical)
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity).frame(height: 62)
            .background(Capsule(style: .continuous).fill(tint.opacity(0.12)))
            .overlay(Capsule(style: .continuous).strokeBorder(tint.opacity(0.2)))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Бенто — главные разделы с живыми цифрами

    private func bento(_ d: AppData) -> some View {
        let budget = d.budget
        let spent = d.spentThisMonth
        let share = budget.map { $0 > 0 ? spent / $0 : 0 } ?? 0
        let nextPay = d.recurring.filter { $0.isActive }.min { $0.nextDate < $1.nextDate }
        let top = d.byCategory(.expense, in: d.thisMonth).first
        let lastWallet = UserDefaults(suiteName: SharedStore.appGroup)?.object(forKey: "lastWalletImport") as? Date
        return VStack(spacing: DS.s10) {
            HStack(spacing: DS.s10) {
                // Большая плитка бюджета: кольцо и остаток.
                Button { path.append(HubPage.budgets) } label: {
                    VStack(alignment: .leading, spacing: DS.s10) {
                        HStack {
                            Text(String(localized: "Бюджеты")).font(.headline).foregroundStyle(Palette.ink)
                                .lineLimit(1).minimumScaleFactor(0.6)
                            Spacer(minLength: 0)
                            Image(systemName: "chart.pie.fill").foregroundStyle(Palette.lime)
                        }
                        ZStack {
                            ProgressRing(progress: share, lineWidth: 10, tint: share > 1 ? Palette.coral : Palette.lime, tint2: share > 1 ? nil : Palette.income)
                            VStack(spacing: 0) {
                                Text(verbatim: budget == nil ? "—" : "\(Int((share * 100).rounded()))%")
                                    .font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                                    .lineLimit(1).minimumScaleFactor(0.5)
                                Text(String(localized: "потрачено")).font(.caption2).foregroundStyle(Palette.muted)
                                    .lineLimit(1).minimumScaleFactor(0.5)
                            }
                            .padding(.horizontal, 14)
                        }
                        .frame(width: 104, height: 104)
                        .frame(maxWidth: .infinity)
                        Text(budget.map { $0 - spent >= 0 ? String(localized: "Осталось \(Money.short($0 - spent, d.base))") : String(localized: "Сверх на \(Money.short(spent - $0, d.base))") } ?? String(localized: "Задайте бюджет"))
                            .font(.caption.weight(.semibold)).foregroundStyle(share > 1 ? Palette.coral : Palette.muted)
                            .lineLimit(1).minimumScaleFactor(0.7).moneyPrivacy(store.hide)
                    }
                    .padding(DS.s14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .background(bentoFill(Palette.lime))
                }
                .buttonStyle(PressStyle())
                .matchedTransitionSource(id: HubPage.budgets, in: zoom)
                VStack(spacing: DS.s10) {
                    bentoSmall(.recurring, String(localized: "Платежи"), "arrow.triangle.2.circlepath", Palette.violet,
                               nextPay.map { DayFormat.dayMonth($0.nextDate) + " · " + Money.short($0.amount, $0.currency) } ?? String(localized: "Нет платежей"))
                    bentoSmall(.goals, String(localized: "Цели"), "target", Palette.coral,
                               d.goals.isEmpty ? String(localized: "Начать") : String(localized: "\(d.goals.count) \(plural(d.goals.count, String(localized: "цель"), String(localized: "цели"), String(localized: "целей")))"))
                }
            }
            .frame(height: largeType ? 260 : 216)
            HStack(spacing: DS.s10) {
                bentoSmall(.categories, String(localized: "Категории"), "square.grid.2x2.fill", Palette.blue, top.map { $0.category.name } ?? String(localized: "Все категории"))
                bentoSmall(.autoImport, "Apple Pay", "wave.3.right", Palette.ink, lastWallet == nil ? String(localized: "Настроить") : String(localized: "Работает"))
                    .popoverTip(lastWallet == nil ? ApplePayTip() : nil)
            }
            .frame(height: largeType ? 84 : 66)
            HStack(spacing: DS.s10) {
                bentoSmall(embedded ? .forecast : .analytics, embedded ? HubPage.forecast.title : String(localized: "Аналитика"), embedded ? HubPage.forecast.symbol : "chart.bar.fill", Palette.orange, String(localized: "Куда идут деньги"))
                bentoSmall(.trackers, String(localized: "Отказ"), "leaf.fill", Palette.income, d.trackers.first.map { String(localized: "\($0.days()) дн. без") } ?? String(localized: "Начать"))
            }
            .frame(height: largeType ? 84 : 66)
        }
    }

    private func bentoFill(_ tint: Color) -> some View {
        RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
            .fill(SurfaceGradient(colors: [tint.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(tint.opacity(0.18)))
    }

    private func bentoSmall(_ page: HubPage, _ title: String, _ symbol: String, _ tint: Color, _ note: String) -> some View {
        Button { path.append(page) } label: {
            HStack(spacing: DS.s10) {
                Image(systemName: symbol).font(.system(.subheadline, weight: .bold))
                    .foregroundStyle(tint == Palette.ink ? Palette.onInk : .white)
                    .frame(width: 38, height: 38)
                    .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous)
                        .fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing)))
                    .shadow(color: tint.opacity(0.3), radius: 6, y: 2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7)
                    Text(note).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.7).moneyPrivacy(store.hide)
                }
                Spacer(minLength: 0)
            }
            .padding(DS.s12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(bentoFill(tint == Palette.ink ? Palette.slate : tint))
        }
        .buttonStyle(PressStyle())
        .matchedTransitionSource(id: page, in: zoom)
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
                RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface)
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
            // Плитки по три в ряд: разделы видно сразу, а не длинным списком.
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s10), count: 3), spacing: DS.s10) {
                ForEach(pages.indices, id: \.self) { i in
                    let p = pages[i]
                    Button { path.append(p) } label: {
                        VStack(alignment: .leading, spacing: DS.s8) {
                            HStack(alignment: .top) {
                                Image(systemName: p.symbol).font(.system(.headline, weight: .semibold)).foregroundStyle(p.color)
                                    .frame(width: 38, height: 38).background(IconPlate(tint: p.color))
                                Spacer(minLength: 0)
                                if let st = status(p) {
                                    Text(st).font(.caption2.weight(.bold)).monospacedDigit().lineLimit(1)
                                        .foregroundStyle(p == .debts && st.contains(":") ? Palette.coral : Palette.muted)
                                        .padding(.horizontal, 6).padding(.vertical, 2)
                                        .background(Capsule().fill(Palette.ink.opacity(0.06)))
                                }
                            }
                            Spacer(minLength: 0)
                            Text(p.title).font(.system(.footnote, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink)
                                .lineLimit(2).multilineTextAlignment(.leading).minimumScaleFactor(0.85)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(DS.s10)
                        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
                        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(p.color.opacity(0.06)))
                        .contentShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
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
                }
            }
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
                            Text(String(localized: "Спросить Embera")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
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
                        TxnLink(id: t.id) { TxnRow(txn: t, showDate: true) }.buttonStyle(.plain).txnMenu(t)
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
