import SwiftUI

/// Все разделы приложения — вместо таб-бара.
enum HubPage: String, Hashable, CaseIterable, Identifiable {
    case transactions, analytics, budgets, recurring, goals, trackers, accounts, categories,
         history, templates, rules, autoImport, siri, settings, currency, wishlist, reminders, general, homeEditor,
         shopping, trips, debts, merchants, bankImport, yearRecap, family, entrySettings,
         warranties, work, business, assets, calendar, appearance, tags, forecast, score, help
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
        case .work: return String(localized: "Работа и смены")
        case .business: return String(localized: "Бизнес")
        case .assets: return String(localized: "Активы")
        case .calendar: return String(localized: "Календарь платежей")
        case .appearance: return String(localized: "Оформление")
        case .tags: return String(localized: "Теги")
        case .forecast: return String(localized: "Прогноз")
        case .score: return String(localized: "Ваш балл")
        case .help: return String(localized: "Справочник")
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
        case .work: return "clock.badge.checkmark.fill"
        case .business: return "briefcase.fill"
        case .assets: return "chart.line.uptrend.xyaxis"
        case .calendar: return "calendar"
        case .appearance: return "paintpalette.fill"
        case .tags: return "tag.fill"
        case .forecast: return "chart.line.uptrend.xyaxis.circle.fill"
        case .score: return "heart.fill"
        case .help: return "questionmark.circle.fill"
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
        case .work: return Palette.amber
        case .business: return Color(hex: 0xA3A3A3)
        case .assets: return Palette.income
        case .calendar: return Palette.coral
        case .appearance: return Palette.coral
        case .tags: return Palette.blue
        case .forecast: return Color(hex: 0x818CF8)
        case .score: return Palette.coral
        case .help: return Palette.blue
        }
    }

    @ViewBuilder var destination: some View {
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
        case .trips: TripsView()
        case .debts: DebtsView()
        case .merchants: MerchantsView()
        case .bankImport: BankImportView()
        case .yearRecap: YearRecapView()
        case .family: FamilyView()
        case .entrySettings: EntrySettingsView()
        case .warranties: WarrantiesView()
        case .work: WorkView()
        case .business: BusinessView()
        case .assets: AssetsView()
        case .calendar: PaymentsCalendarView()
        case .appearance: AppearanceView()
        case .tags: TagsView()
        case .forecast: ForecastView()
        case .score: ScoreView()
        case .help: HelpView()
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
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: HubPage.self) { page in
                page.destination
                    .environment(store)
                    .environment(\.hideAmounts, store.hide)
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
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.muted) }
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
                listSection(pinnedTitle.isEmpty ? String(localized: "Закреплённые") : pinnedTitle, pinned, keepPinned: true)
                    .alert(String(localized: "Название раздела"), isPresented: $renamingPinned) {
                        TextField(String(localized: "Закреплённые"), text: $pinnedDraft)
                        Button(String(localized: "Готово")) { pinnedTitle = pinnedDraft.trimmingCharacters(in: .whitespaces) }
                        Button(String(localized: "Отмена"), role: .cancel) {}
                    }
            }
            listSection(String(localized: "Деньги"), [.transactions, .tags, .shopping, .trips, .debts, .merchants, .wishlist, .currency, .templates].filter { !embedded || $0 != .transactions }).edgeSoftening()
            listSection(String(localized: "Учёт"), [.forecast, .score, .calendar, .assets, .work, .business, .warranties].filter { !embedded || $0 != .forecast }).edgeSoftening()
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
                                .frame(width: 34, height: 34)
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
                    .frame(width: 58, height: 58)
                    .background(IconPlate(tint: tint))
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink.opacity(0.8)).lineLimit(1).minimumScaleFactor(0.65)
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
                    .frame(width: 46, height: 46)
                    .background(IconPlate(tint: tint))
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(title).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                    Text(subtitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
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
        case .templates: return d.templates.isEmpty ? nil : "\(d.templates.count)"
        case .trips: return d.trips.isEmpty ? nil : "\(d.trips.count)"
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

    @ViewBuilder
    private func listSection(_ title: String, _ all: [HubPage], keepPinned: Bool = false) -> some View {
        let pinnedSet = Set(pinnedRaw.split(separator: ",").map(String.init))
        let hiddenSet = Set(hiddenRaw.split(separator: ",").map(String.init))
        let pages = (keepPinned ? all : all.filter { !pinnedSet.contains($0.rawValue) }).filter { !hiddenSet.contains($0.rawValue) }
        if !pages.isEmpty {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted).padding(.leading, DS.s6).padding(.top, DS.s8)
            VStack(spacing: 0) {
                ForEach(pages.indices, id: \.self) { i in
                    let p = pages[i]
                    Button { path.append(p) } label: {
                        HStack(spacing: DS.s14) {
                            Image(systemName: p.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(p.color)
                                .frame(width: 34, height: 34).background(IconPlate(tint: p.color))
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
                        if p != .settings {
                            Button {
                                withAnimation(.snappy) { hiddenRaw = (hiddenRaw.split(separator: ",").map(String.init) + [p.rawValue]).joined(separator: ",") }
                            } label: { Label(String(localized: "Скрыть раздел"), systemImage: "eye.slash") }
                        }
                        if keepPinned {
                            if i > 0 {
                                Button { movePinned(p, by: -1) } label: { Label(String(localized: "Выше"), systemImage: "arrow.up") }
                            }
                            if i < pages.count - 1 {
                                Button { movePinned(p, by: 1) } label: { Label(String(localized: "Ниже"), systemImage: "arrow.down") }
                            }
                            Button { pinnedDraft = pinnedTitle; renamingPinned = true } label: { Label(String(localized: "Переименовать раздел"), systemImage: "pencil") }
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
            if pages.isEmpty && found.isEmpty {
                EmptyState(symbol: "magnifyingglass", title: String(localized: "Ничего не нашлось"), subtitle: String(localized: "Попробуйте название, заметку, тег или сумму."))
            }
        }
    }
}
