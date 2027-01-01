import Charts
import SwiftUI

struct HomeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SpendStore.self) private var store
    @Environment(\.colorScheme) private var colorScheme
    @Binding var route: Route?
    /// Состояние прокрутки живёт в отдельном объекте: тело главной его не читает и не пересчитывается
    /// при каждом старте и остановке ленты — раньше это давало рывок в начале прокрутки.
    @State private var scroll = HomeScroll()
    @State private var newCredit = false
    @State private var newAccount = false
    @State private var openAccount: AccountRef?
    @State private var editAccount: AccountRef?
    @State private var hideTrigger = false
    @State private var overview = false
    @State private var editMetrics = false
    @AppStorage("capsuleDismissed") private var capsuleDismissed = ""

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(spacing: DS.s16) {
                header
                if d.family.enabled {
                    Segments(selection: Binding(get: { d.settings.familyHomeMode }, set: { v in store.updateSettings { $0.familyHomeMode = v } }), items: [(0, String(localized: "Вместе")), (1, String(localized: "Оплатил я")), (2, String(localized: "Моя доля"))])
                }
                Group {
                    // Кольцо — компактно рядом с цифрой; остальные стили главной цифры — как были.
                    if d.settings.heroStyle == .ring { HomeHeroCompact() } else { hero(d) }
                }
                    .onLongPressGesture(minimumDuration: 0.4) {
                        store.toggleHidden()
                        hideTrigger.toggle()
                        HideAmountsTip().invalidate(reason: .actionPerformed)
                    }
                    .popoverTip(d.txns.count >= 3 ? HideAmountsTip() : nil, arrowEdge: .bottom)
                if d.family.enabled { familyAvatars(d) }
                if d.txns.isEmpty { firstRun }
                WeekStoriesBanner()
                let cards = HomeCard.ordered(d.settings).filter { !d.settings.homeHidden.contains($0.rawValue) }
                ForEach(Array(cards.enumerated()), id: \.element) { i, c in
                    homeCard(c, d).entrance(i)
                }
                Color.clear.frame(height: 8)
            }
            .padding(.horizontal, DS.s16)
            // Новая операция: кольцо, суммы и список меняются одним движением.
            // Трата «прилетает» снизу, от кнопки «+», уже после того как лист ввода закрылся.
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.6, bounce: 0.22).delay(0.3), value: d.txns.count)
            .modifier(MonthWin())
        }
        // Частицы стоят, пока лента едет или кольцо ушло за экран: прокрутка остаётся плавной.
        .modifier(ParticlesPauser(scroll: scroll))
        .onScrollPhaseChange { _, phase in
            let v = phase.isScrolling
            if scroll.scrolling != v { scroll.scrolling = v }
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .scrollIndicators(.hidden)
        .modifier(TimeZoneTripPrompt())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            // Одно текущее дело; скрытое не возвращается до следующего дня.
            let stamp = (d.currentMatter?.key ?? "") + "|" + String(Cal.current.ordinality(of: .day, in: .era, for: Date()) ?? 0)
            if let m = d.currentMatter, capsuleDismissed != stamp {
                HomeCapsule(matter: m, open: { route = .hub($0) }, dismiss: { withAnimation(.snappy) { capsuleDismissed = stamp } })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top > 300
        } action: { _, new in
            withAnimation(.spring(duration: 0.35)) { scroll.collapsed = new }
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top > 12
        } action: { _, new in
            withAnimation(.easeOut(duration: 0.2)) { scroll.scrolled = new }
        }
        // Контент не просвечивает под часами и островом.
        .overlay(alignment: .top) { HomeTopVeil(scroll: scroll, compact: d.settings.compactHero) }
        .overlay(alignment: .top) {
            HomeStickyHost(scroll: scroll, enabled: d.settings.compactHero) { stickyBar(d) }
        }
        .haptic(.impact(weight: .medium), trigger: hideTrigger)
        .background(
            ZStack {
                HomeAura(over: d.isOverBudget && d.settings.heroValue == 0)
                HomeBackground(style: d.settings.homeBackground)
                BackgroundGradient(style: d.settings.bgGradient)
            }
            .ignoresSafeArea()
        )
        .sheet(isPresented: $editMetrics) {
            NavigationStack { MetricsEditor() }.environment(store).presentationDetents([.large]).themedSheet(Palette.blue)
        }
        .sheet(isPresented: $overview) {
            BudgetOverviewSheet().environment(store).clipToSheet().presentationDetents([.medium, .large]).themedSheet(Palette.accent)
        }
        // «+» на карточке кредиток сразу открывает новую кредитную карту, а не общий список счетов.
        .sheet(item: $openAccount) { b in
            NavigationStack { AccountDetailView(accountID: b.id, showClose: true) }
                .environment(store)
                .presentationDetents([.large])
                
        }
        .sheet(item: $editAccount) { b in
            if let a = store.data.account(b.id) {
                AccountEditor(account: a, isNew: false, balance: store.data.balance(of: a)).environment(store)
            }
        }
        .sheet(isPresented: $newAccount) {
            AccountEditor(account: Account(name: "", kind: .card, currency: store.data.base, colorHex: Palette.swatches.randomElement() ?? 0x60A5FA), isNew: true)
                .environment(store)
        }
        .sheet(isPresented: $newCredit) {
            AccountEditor(account: Account(name: "", kind: .credit, currency: store.data.base, colorHex: 0x60A5FA), isNew: true)
                .environment(store)
        }
    }

    @ViewBuilder
    private func homeCard(_ c: HomeCard, _ d: AppData) -> some View {
        switch c {
        case .stats: statsRow(d)
        case .metrics: if d.txns.count >= 3 { metricsStrip(d) }
        case .streak: if !d.txns.isEmpty { streakCard(d) }
        case .week: if !d.txns.isEmpty { weekCard(d) }
        case .scoreUpcoming:
            if !d.txns.isEmpty {
                HStack(spacing: DS.s12) {
                    scoreCard(d)
                    upcomingCard(d)
                }
            }
        case .subscriptions:
            if d.recurring.contains(where: { $0.isActive && $0.isSubscription && $0.kind == .expense }) { subscriptionsCard(d) }
            else { starter(.recurring, "arrow.triangle.2.circlepath", Palette.violet, String(localized: "Подписки"), String(localized: "Добавьте подписку — покажем, сколько уходит в месяц")) }
        case .recent: if !d.txns.isEmpty { recentCard(d) }
        case .tracker:
            if d.trackers.count > 1 { TrackerPager(trackers: d.trackers) { t in trackerCard(t, d) } }
            else if let tracker = d.trackers.first { trackerCard(tracker, d) }
            else { starter(.trackers, "leaf.fill", Palette.income, String(localized: "Отказ от привычки"), String(localized: "Бросьте привычку — посчитаем, сколько сэкономили")) }
        case .goal:
            if let goal = d.goals.first(where: { !$0.isReached && $0.completedAt == nil }) ?? d.goals.first(where: { $0.completedAt == nil }) { goalCard(goal) }
            else { starter(.goals, "target", Palette.coral, String(localized: "Цель"), String(localized: "Поставьте цель — покажем, сколько откладывать")) }
        case .wishlist:
            if d.wishes.contains(where: { !$0.bought }) { wishlistCard(d) }
            else { starter(.wishlist, "gift.fill", Palette.magenta, String(localized: "Хотелки"), String(localized: "Сохраните желание — покажем цену в часах работы")) }
        case .accounts: accountsCard(d)
        case .credit:
            // Кредитка — счёт вида «Кредитная карта» или любая карта с кредитным лимитом.
            if d.accounts.contains(where: { Self.isCredit($0) }) { creditCard(d) }
            else { starter(.accounts, "creditcard.and.123", Palette.blue, String(localized: "Кредитные карты"), String(localized: "Добавьте кредитную карту — покажем долг и лимит")) { newCredit = true } }
        case .debts:
            if d.debts.contains(where: { !$0.closed }) { debtsCard(d) }
            else { starter(.debts, "arrow.left.arrow.right", Palette.amber, String(localized: "Долги"), String(localized: "Запишите, кто кому должен, — напомним вовремя")) }
        case .work:
            if !d.shifts.isEmpty { workCard(d) }
            else { starter(.work, "briefcase.fill", Palette.amber, String(localized: "Работа и смены"), String(localized: "Записывайте смены — посчитаем заработок")) }
        case .family:
            if d.family.enabled { FamilyHomeCard() }
            // «Семья» по умолчанию не скрыта, поэтому приглашение — только если её включили в редакторе главной сами.
            else if d.settings.homeOrder.contains(HomeCard.family.rawValue) { starter(.family, "person.2.fill", Palette.sky, String(localized: "Семья"), String(localized: "Ведите общий бюджет на двоих")) }
        case .trends: if !d.txns.isEmpty { TrendsHomeCard { route = .hub(.forecast) } }
        case .catBudgets: CategoryBudgetsHomeCard { route = .hub(.budgets) }
        }
    }

    /// Карточка включена, а данных в разделе ещё нет: вместо пустоты — приглашение с переходом в раздел.
    static func isCredit(_ a: Account) -> Bool { !a.isHidden && (a.kind == .credit || (a.creditLimit ?? 0) > 0) }

    private func starter(_ page: HubPage, _ symbol: String, _ tint: Color, _ title: String, _ text: String, action: (() -> Void)? = nil) -> some View {
        Button { if let action { action() } else { route = .hub(page) } } label: {
            HStack(spacing: DS.s14) {
                CategoryIcon(symbol: symbol, color: tint, size: DS.iconL)
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(title).font(.headline).foregroundStyle(Palette.ink)
                    Text(text).font(.footnote).foregroundStyle(Palette.muted).multilineTextAlignment(.leading)
                }
                Spacer(minLength: DS.s8)
                Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(Palette.onInk)
                    .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.ink))
            }
            .card(padding: DS.s16)
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Кредитки, долги, работа

    @ViewBuilder
    private func creditCard(_ d: AppData) -> some View {
        let cards = d.accounts.filter { Self.isCredit($0) }
        if !cards.isEmpty {
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack {
                    // Заголовок ведёт в «Счета», «+» добавляет ещё одну кредитку.
                    Button { route = .hub(.accounts) } label: {
                        HStack(spacing: DS.s6) {
                            Label(String(localized: "Кредитные карты"), systemImage: "creditcard.and.123").font(.headline).foregroundStyle(Palette.ink)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.faint)
                        }
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button { newCredit = true } label: {
                        Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(Palette.ink)
                            .frame(width: 32, height: 32).background(Circle().fill(Palette.ink.opacity(0.08)))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(Text(String(localized: "Добавить")))
                }
                ForEach(cards) { a in
                    let bal = d.balance(of: a), lim = a.creditLimit ?? 0
                    let used = max(0, -bal)
                    let frac = lim > 0 ? min(used, lim) / lim : 0
                    let hot = frac > 0.8
                    Button { openAccount = AccountRef(id: a.id) } label: {
                        VStack(alignment: .leading, spacing: DS.s12) {
                            HStack(spacing: DS.s12) {
                                CreditMiniCard(account: a)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(a.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                                    Text(used > 0 ? String(localized: "Долг по карте") : bal > 0 ? String(localized: "На карте свои деньги") : String(localized: "Долга нет"))
                                        .font(.caption).foregroundStyle(used > 0 ? Palette.muted : Palette.income)
                                }
                                Spacer(minLength: DS.s8)
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Money.format(used > 0 ? used : max(0, bal), a.currency))
                                        .font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                                        .foregroundStyle(used > 0 ? (hot ? Palette.coral : Palette.ink) : Palette.income)
                                        .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
                                    if lim > 0 {
                                        Text(String(localized: "из \(Money.short(lim, a.currency))")).font(.caption2).foregroundStyle(Palette.faint).moneyPrivacy(store.hide)
                                    }
                                }
                            }
                            if lim > 0 {
                                // Полоса лимита: занято / свободно, подпись с доступным остатком.
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Palette.ink.opacity(0.07))
                                        Capsule().fill(LinearGradient(colors: hot ? [Palette.amber, Palette.coral] : [Color(hex: a.colorHex).opacity(0.7), Color(hex: a.colorHex)], startPoint: .leading, endPoint: .trailing))
                                            .frame(width: max(frac > 0 ? 8 : 0, g.size.width * frac))
                                    }
                                }
                                .frame(height: 8)
                                HStack {
                                    Label(String(localized: "Доступно \(Money.format(max(0, lim - used), a.currency))"), systemImage: "checkmark.circle.fill")
                                        .foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                                    Spacer()
                                    Text(DebtHero.pct(frac)).foregroundStyle(hot ? Palette.coral : Palette.faint).monospacedDigit()
                                }
                                .font(.caption.weight(.medium))
                            } else {
                                Button { editAccount = AccountRef(id: a.id) } label: {
                                    HStack(spacing: DS.s8) {
                                        Image(systemName: "gauge.with.dots.needle.33percent").foregroundStyle(Palette.accent)
                                        Text(String(localized: "Укажите лимит — покажем, сколько свободно")).foregroundStyle(Palette.ink)
                                        Spacer(minLength: 0)
                                        Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                                    }
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, DS.s12).frame(height: 36)
                                    .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(Palette.ink.opacity(0.15), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { editAccount = AccountRef(id: a.id) } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                        Button(role: .destructive) {
                            store.change { dd in if let i = dd.accounts.firstIndex(where: { $0.id == a.id }) { dd.accounts[i].isHidden = true } }
                            store.show(String(localized: "Карта скрыта"), symbol: "eye.slash")
                        } label: { Label(String(localized: "Скрыть"), systemImage: "eye.slash") }
                    }
                }
            }
            .card()
        }
    }

    @ViewBuilder
    private func debtsCard(_ d: AppData) -> some View {
        let open = d.debts.filter { !$0.closed }
        if !open.isEmpty {
            let toMe = open.filter { !$0.iOwe }.reduce(0) { $0 + d.convert($1.left, from: $1.currency, to: d.base) }
            let mine = open.filter(\.iOwe).reduce(0) { $0 + d.convert($1.left, from: $1.currency, to: d.base) }
            Button { route = .hub(.debts) } label: {
                HStack(spacing: DS.s12) {
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(String(localized: "Мне должны")).font(.caption).foregroundStyle(Palette.muted)
                        Text(Money.format(toMe, d.base)).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.income).moneyPrivacy(store.hide)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: DS.s4) {
                        Text(String(localized: "Я должен")).font(.caption).foregroundStyle(Palette.muted)
                        Text(Money.format(mine, d.base)).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.coral).moneyPrivacy(store.hide)
                    }
                }
                .card()
            }
            .buttonStyle(PressStyle())
        }
    }

    @ViewBuilder
    private func workCard(_ d: AppData) -> some View {
        let month = d.thisMonth
        let s = d.shifts.filter { month.contains($0.date) }
        if !d.shifts.isEmpty {
            let hours = s.reduce(0) { $0 + $1.hours }
            let earned = s.reduce(0) { $0 + d.convert($1.earned, from: $1.currency, to: d.base) }
            let unpaid = d.shifts.filter { !$0.paid }.reduce(0) { $0 + d.convert($1.earned, from: $1.currency, to: d.base) }
            Button { route = .hub(.work) } label: {
                HStack(spacing: DS.s14) {
                    Image(systemName: "clock.badge.checkmark.fill").font(.title2).foregroundStyle(Palette.amber)
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(String(localized: "\(String(format: "%g", hours)) ч в этом месяце")).font(.headline)
                        Text(String(localized: "Заработано \(Money.short(earned, d.base)) · ждёт оплаты \(Money.short(unpaid, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(Palette.faint)
                }
                .card()
            }
            .buttonStyle(PressStyle())
        }
    }

    // MARK: Серия записей

    private func streakCard(_ d: AppData) -> some View {
        let cal = Cal.current
        let days = Set(d.txns.map { cal.startOfDay(for: $0.createdAt) })
        var streak = 0
        var day = cal.startOfDay(for: Date())
        if !days.contains(day) { day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        while days.contains(day) { streak += 1; day = cal.date(byAdding: .day, value: -1, to: day) ?? day }
        let today = days.contains(cal.startOfDay(for: Date()))
        let week = (0..<7).reversed().map { i in days.contains(cal.date(byAdding: .day, value: -i, to: cal.startOfDay(for: Date())) ?? Date()) }
        return HStack(spacing: DS.s14) {
            Image(systemName: "flame.fill").font(.system(.title)).foregroundStyle(streak > 0 ? Palette.amber : Palette.muted)
                .symbolEffect(.bounce, value: streak)
                .frame(width: 52, height: 52).background(Circle().fill(Palette.amber.opacity(streak > 0 ? 0.16 : 0.05)))
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(String(localized: "\(streak) \(plural(streak, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) подряд"))
                    .font(.system(.headline, design: .rounded))
                    .contentTransition(.numericText(value: Double(streak)))
                    .animation(DS.Motion.snappy, value: streak)
                Text(today ? String(localized: "Сегодня уже записано — так держать") : String(localized: "Запишите трату сегодня, чтобы не прервать серию"))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            HStack(spacing: DS.s4) {
                ForEach(Array(week.enumerated()), id: \.offset) { _, on in
                    Capsule().fill(on ? Palette.amber : Palette.ink.opacity(0.1)).frame(width: 6, height: 22)
                }
            }
        }
        .card(padding: 16, radius: 24)
    }

    // MARK: Пузыри показателей

    private func metricsStrip(_ d: AppData) -> some View {
        let month = d.thisMonth
        let s = d.periodInsights(month)
        let earned = d.earned(in: month), spent = d.spent(in: month)
        let cal = Cal.current
        let daily = d.dailyExpenses(in: month)
        let passed = max(1, cal.component(.day, from: Date()))
        let quiet = max(0, passed - daily.filter { $0.value > 0 && $0.key <= Date() }.count)
        let top = d.byCategory(.expense, in: month).first
        var bubbles: [(String, String, String, Color)] = []
        for id in d.settings.metrics {
            switch HomeMetric(rawValue: id) {
            case .avgDay: bubbles.append(("sun.max.fill", String(localized: "Средний день"), Money.short(s.averageDay, d.base), Palette.amber))
            case .count: bubbles.append(("number", String(localized: "Операций"), "\(s.count)", Palette.blue))
            case .quiet: bubbles.append(("leaf.fill", String(localized: "Дней без трат"), "\(quiet)", Palette.income))
            case .topCat: if let top { bubbles.append((top.category.symbol, top.category.name, Money.short(top.sum, d.base), Color(hex: top.category.colorHex))) }
            case .savedRate: if earned > 0 { bubbles.append(("banknote.fill", String(localized: "Сбережено"), "\(Int(((earned - spent) / earned * 100).rounded()))%", Palette.violet)) }
            case .today: bubbles.append(("clock.fill", String(localized: "Потрачено сегодня"), Money.short(d.spentToday, d.base), Palette.coral))
            case .perDay: if let p = d.perDayAllowance { bubbles.append(("calendar", String(localized: "Можно в день"), Money.short(p, d.base), Palette.accent)) }
            case .biggest: if let b = s.biggestExpense { bubbles.append(("flame.fill", d.title(of: b), Money.short(d.baseAmount(b), d.base), Palette.amber)) }
            case .budgetPct: if let b = d.budget, b > 0 { bubbles.append(("chart.pie.fill", String(localized: "Бюджет"), "\(Int((d.spentThisMonth / b * 100).rounded()))%", Palette.accent)) }
            case .runway:
                let usual = d.forecast.usual ?? spent
                if usual > 0 { bubbles.append(("hourglass", String(localized: "Хватит на"), String(localized: "\(String(format: "%.1f", d.netWorth / usual)) мес."), Palette.blue)) }
            case nil: break
            }
        }
        if d.settings.showIncomeOnHome { bubbles.insert(("arrow.down.left", String(localized: "Доходы"), Money.short(earned, d.base), Palette.income), at: 0) }
        // Цвет значков: авто — цветные в светлой теме и нейтральные в тёмной.
        let iconMode = d.settings.metricIcons
        func iconTint(_ c: Color) -> Color {
            switch iconMode {
            case 1: return c
            case 2: return Palette.muted
            default: return c
            }
        }
        return Group {
            if d.settings.quickActions {
                HStack(spacing: DS.s10) {
                    quickAction(String(localized: "Добавить"), "plus") { route = .entry(EntryConfig()) }
                    quickAction(String(localized: "Сканировать"), "doc.viewfinder") { route = .scan }
                    quickAction(String(localized: "Перевести"), "arrow.left.arrow.right") { route = .entry(EntryConfig(kind: .transfer)) }
                    quickAction(String(localized: "Аналитика"), "chart.bar.xaxis") { route = .hub(.analytics) }
                }
            } else if d.settings.metricsStyle == 1 {
                HStack(spacing: 0) {
                    ForEach(Array(bubbles.prefix(4).enumerated()), id: \.offset) { i, b in
                        if i > 0 { Divider().frame(height: 34).opacity(0.4) }
                        VStack(spacing: DS.s4) {
                            Image(systemName: b.0).font(.system(.caption, weight: .bold)).foregroundStyle(iconTint(b.3))
                            Text(b.2).font(.system(.subheadline, design: .rounded).weight(.bold)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
                            Text(b.1).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .card(padding: 12, radius: 22)
                .onTapGesture { overview = true }
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s8) {
                        ForEach(Array(bubbles.enumerated()), id: \.offset) { _, b in
                            Button { overview = true } label: {
                                HStack(spacing: DS.s8) {
                                    // Круглый значок повторяет форму капсулы и не упирается в её край.
                                    Image(systemName: b.0).font(.system(.footnote, weight: .bold)).foregroundStyle(iconTint(b.3))
                                        .frame(width: 34, height: 34)
                                        .background(Circle().fill(iconTint(b.3).opacity(0.18)))
                                        .overlay(Circle().strokeBorder(iconTint(b.3).opacity(0.25), lineWidth: 1))
                                    VStack(alignment: .leading, spacing: 0) {
                                        Text(b.2).font(.system(.subheadline, design: .rounded).weight(.bold)).moneyPrivacy(store.hide)
                                        Text(b.1).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
                                    }
                                }
                                .padding(.leading, DS.s6).padding(.trailing, DS.s16).padding(.vertical, DS.s6)
                                .background(Capsule().fill(.surface))
                                .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.06), lineWidth: 1))
                            }
                            .buttonStyle(PressStyle())
                            .foregroundStyle(Palette.ink)
                        }
                        // В конце ленты — карандаш: какие пузыри показывать и в каком порядке.
                        Button { editMetrics = true } label: {
                            Image(systemName: "pencil")
                                .font(.system(.subheadline, weight: .bold)).foregroundStyle(Palette.muted)
                                .frame(width: 46, height: 46)
                                .background(Circle().fill(.surface))
                                .overlay(Circle().strokeBorder(Palette.ink.opacity(0.06), lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(String(localized: "Настроить пузыри"))
                    }
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }

    private func quickAction(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s6) {
                Image(systemName: symbol).font(.system(.body, weight: .semibold)).foregroundStyle(Palette.control)
                    .frame(width: DS.iconL, height: DS.iconL).background(IconPlate(tint: Palette.muted))
                Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(PressStyle())
    }

    // MARK: Подписки — веер иконок

    @ViewBuilder
    private func subscriptionsCard(_ d: AppData) -> some View {
        let subs = d.recurring.filter { $0.isActive && $0.isSubscription && $0.kind == .expense }
        if !subs.isEmpty {
            HStack(spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(String(localized: "Подписки")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.violet)
                    Text(Money.short(d.subscriptionsMonthly, d.base) + String(localized: "/мес"))
                        .font(.system(.title, design: .rounded, weight: .bold)).moneyPrivacy(store.hide)
                    Text(String(localized: "\(subs.count) \(plural(subs.count, String(localized: "подписка"), String(localized: "подписки"), String(localized: "подписок"))) · \(Money.short(d.subscriptionsMonthly * 12, d.base)) в год"))
                        .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
                Spacer(minLength: 0)
                SubscriptionFan(items: subs.sorted { d.convert($0.amount, from: $0.currency, to: d.base) > d.convert($1.amount, from: $1.currency, to: d.base) })
                    .frame(width: 130)
            }
            .card()
            .onTapGesture { route = .hub(.recurring) }
        }
    }

    // MARK: Хотелки

    @ViewBuilder
    private func wishlistCard(_ d: AppData) -> some View {
        let open = d.wishes.filter { !$0.bought }
        if let top = open.first {
            HStack(spacing: DS.s14) {
                ZStack {
                    Circle().fill(Color(hex: 0xF472B6).opacity(0.2))
                    if let img = WishImages.image(top.image) { Image(uiImage: img).resizable().scaledToFit().padding(DS.s8) }
                    else { Image(systemName: "gift.fill").foregroundStyle(Color(hex: 0xF472B6)) }
                }
                .frame(width: DS.iconXXL, height: DS.iconXXL)
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(String(localized: "Хотелки · \(open.count)")).font(.footnote.weight(.semibold)).foregroundStyle(Color(hex: 0xF472B6))
                    Text(top.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text([Money.format(top.price, top.currency), d.workHours(top.price, top.currency)].compactMap { $0 }.joined(separator: " · "))
                        .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
            }
            .card()
            .onTapGesture { route = .hub(.wishlist) }
        }
    }

    // MARK: Шапка

    private var greeting: String {
        let h = Cal.current.component(.hour, from: Date())
        let base = h < 5 ? String(localized: "Доброй ночи") : h < 12 ? String(localized: "Доброе утро") : h < 18 ? String(localized: "Добрый день") : String(localized: "Добрый вечер")
        let n = store.settings.userName
        switch store.settings.greetingStyle {
        case 1: return n.isEmpty ? "Embera" : n
        case 2: return DayFormat.monthName(Date()).capitalizedFirst
        case 3:
            let lines = [String(localized: "Каждая запись — шаг к цели"), String(localized: "Сегодня — хороший день, чтобы сэкономить"),
                         String(localized: "Маленькие траты тоже считаются"), String(localized: "Деньги любят счёт"), String(localized: "Вы управляете деньгами, а не они вами")]
            return lines[(Cal.current.ordinality(of: .day, in: .year, for: Date()) ?? 0) % lines.count]
        case 4: return ""
        
        default: return n.isEmpty ? base : "\(base), \(n)"
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(alignment: .center, spacing: DS.s8) {
                // Все счета одной капсулой: веер цветов ваших счетов и общий капитал. Касание — к счетам.
                Button { route = .hub(.accounts) } label: { WalletPill() }
                    .buttonStyle(PressStyle())
                    // Стекло — снаружи кнопки, как у круглых кнопок.
                    .glass(Capsule())
                Spacer(minLength: DS.s8)
                GlassButton(symbol: store.hide ? "eye.slash.fill" : "eye.fill", size: 42) { store.toggleHidden() }
                GlassButton(symbol: "gearshape.fill", size: 42) { route = .hub(.settings) }
            }
            VStack(alignment: .leading, spacing: DS.s2) {
                if !greeting.isEmpty {
                    Text(greeting).font(.system(store.settings.greetingStyle == 3 ? .headline : .title2, design: Prefs.fontDesign).weight(.bold)).lineLimit(2)
                }
                Text(DayFormat.label(Date())).font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .padding(.top, DS.s8)
    }

    // MARK: Герой

    @ViewBuilder
    private func hero(_ d: AppData) -> some View {
        let spent = d.familySpent(mode: d.settings.familyHomeMode)
        let budget = d.budget
        let left = (budget ?? 0) - spent
        let over = budget != nil && left < 0
        let tint = over ? Palette.coral : Palette.accent
        let monthName = DayFormat.monthName(Date())

        let showBalance = d.settings.heroValue == 1
        let balance = d.availableBalance
        VStack(spacing: DS.s14) {
            if d.settings.heroStyle != .number {
                ZStack {
                    HeroGlow(style: d.settings.glowStyle, tint: tint, pulse: over && !showBalance)
                    HeroVisual(style: d.settings.heroStyle, progress: budget.map { spent / $0 } ?? monthProgress, tint: tint, tint2: over ? nil : Palette.accent3)
                        .frame(width: 236, height: 236)
                    VStack(spacing: DS.s4) {
                        Text(showBalance ? String(localized: "доступный баланс") : budget == nil ? String(localized: "Потрачено за \(monthName)") : over ? String(localized: "Перерасход") : String(localized: "Осталось"))
                            .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                            .explainedCentered(showBalance ? nil : String(localized: "Число в кольце — бюджет на период минус расходы с его начала. Переводы между своими счетами не считаются. Без бюджета здесь траты за месяц."))
                        BigAmount(value: showBalance ? balance : budget == nil ? spent : abs(left), currency: d.base, size: 40, color: !showBalance && over ? Palette.coral : Palette.ink)
                            .moneyPrivacy(store.hide)
                            .padding(.horizontal, DS.s32)
                        if showBalance {
                            Text(String(localized: "потрачено \(Money.short(spent, d.base))")).font(.footnote).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        } else if let b = budget {
                            Text(String(localized: "из \(Money.short(b, d.base))")).font(.footnote).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        } else {
                            Text(String(localized: "день \(Cal.current.component(.day, from: Date())) из \(daysInMonth)")).font(.footnote).foregroundStyle(Palette.muted)
                        }
                    }
                }
                .padding(.top, DS.s10)
            } else {
                VStack(spacing: DS.s6) {
                    Text(showBalance ? String(localized: "доступный баланс") : budget == nil ? String(localized: "Потрачено за \(monthName)") : over ? String(localized: "Перерасход") : String(localized: "Осталось на \(monthName)"))
                        .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                    BigAmount(value: showBalance ? balance : budget == nil ? spent : abs(left), currency: d.base, size: 58, color: !showBalance && over ? Palette.coral : Palette.ink)
                        .moneyPrivacy(store.hide)
                        .background(HeroGlow(style: d.settings.glowStyle, tint: tint, pulse: over && !showBalance))
                    if let b = budget {
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.ink.opacity(0.08))
                                Capsule().fill(tint).frame(width: g.size.width * min(1, spent / b)).growIn()
                            }
                        }
                        .frame(height: 8)
                        .padding(.horizontal, DS.s40)
                        .padding(.top, DS.s6)
                    }
                }
                .padding(.vertical, DS.s24)
            }

            if budget == nil {
                Button { route = .hub(.budgets) } label: {
                    Label(String(localized: "Задать бюджет на месяц"), systemImage: "plus.circle.fill")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .padding(.horizontal, DS.s16).padding(.vertical, DS.s10)
                        .background(Capsule().fill(Palette.ink.opacity(0.1)))
                        .foregroundStyle(Palette.control)
                }
                .buttonStyle(PressStyle())
            } else {
                Text(String(localized: "Потрачено \(Money.format(spent, d.base))"))
                    .font(.footnote).foregroundStyle(Palette.muted)
                    .moneyPrivacy(store.hide)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s8)
        .contentShape(Rectangle())
        .onTapGesture { route = .hub(.analytics) }
        .accessibilityHint(String(localized: "Долгое нажатие скрывает суммы"))
    }

    /// Участники семьи под суммой: кто сколько потратил.
    @ViewBuilder
    private func familyAvatars(_ d: AppData) -> some View {
        let people = d.familyByPerson().sorted { $0.value > $1.value }
        if people.count > 1 {
            HStack(spacing: DS.s20) {
                ForEach(Array(people.prefix(5).enumerated()), id: \.offset) { i, p in
                    let c = Color(hex: Palette.swatches[(i * 3 + 3) % Palette.swatches.count])
                    VStack(spacing: DS.s4) {
                        Text(String(p.key.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.white)
                            .frame(width: DS.iconML, height: DS.iconML).background(Circle().fill(c))
                            .overlay(Circle().strokeBorder(c.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [2, 3])).padding(-4))
                        Text(p.key).font(.caption2.weight(.semibold)).lineLimit(1)
                        Text(Money.short(p.value, d.base)).font(.caption2).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    .frame(maxWidth: 70)
                }
            }
        }
    }

    private var daysInMonth: Int { Cal.current.range(of: .day, in: .month, for: Date())?.count ?? 30 }
    private var monthProgress: Double { Double(Cal.current.component(.day, from: Date())) / Double(daysInMonth) }

    // MARK: Сегодня / в день / выходные

    private func statsRow(_ d: AppData) -> some View {
        HStack(spacing: DS.s12) {
            stat(String(localized: "Сегодня"), Money.format(d.spentToday, d.base), "sun.max.fill", Palette.amber)
            if d.isWeekendNow, let wb = d.settings.weekendBudget {
                let left = wb - d.spent(in: d.weekendInterval)
                stat(String(localized: "На выходные"), Money.format(left, d.base), "party.popper.fill", left < 0 ? Palette.coral : Palette.violet)
            } else if let per = d.perDayAllowance, let sp = d.safeToSpend {
                stat(String(localized: "Можно в день"), Money.format(per, d.base), "calendar", Palette.accent,
                     info: String(localized: "Остаток бюджета \(Money.format(sp.left, d.base)) − счета до конца месяца \(Money.format(sp.bills, d.base)) − отложить на цели \(Money.format(sp.goals, d.base)), поделено на \(sp.days) дн. Сегодняшние траты не уменьшают эту цифру до завтра."))
            } else {
                stat(String(localized: "Средний день"), Money.format(d.insights(for: Date()).averageDay, d.base), "chart.bar.fill", Palette.blue)
            }
        }
    }

    private func stat(_ title: String, _ value: String, _ symbol: String, _ tint: Color, info: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            HStack(spacing: 0) {
                Label(title, systemImage: symbol)
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.55)
                    .foregroundStyle(tint)
                if let info { InfoDot(text: info) }
            }
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
        }
        .card(padding: 16, radius: 22)
    }

    // MARK: Первый запуск

    private var firstRun: some View {
        VStack(alignment: .leading, spacing: DS.s14) {
            Text(String(localized: "Первая трата")).font(.system(.title3, design: .rounded).weight(.bold))
            Text(String(localized: "Нажмите на пример или на «+» внизу")).font(.subheadline).foregroundStyle(Palette.muted)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DS.s10) {
                ForEach(Example.all) { e in
                    Button {
                        route = .entry(EntryConfig(amount: e.amount, categoryID: e.category))
                    } label: {
                        Text("\(e.title) · \(Money.short(e.amount, store.base))")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, DS.s14)
                            .background(RoundedRectangle(cornerRadius: DS.rL).fill(Palette.ink.opacity(0.06)))
                    }
                    .buttonStyle(PressStyle())
                    .foregroundStyle(Palette.ink)
                }
            }
            HStack(spacing: DS.s10) {
                Button { route = .scan } label: { Chip(title: String(localized: "Скан чека"), symbol: "doc.viewfinder") }
                Button { route = .phrase } label: { Chip(title: String(localized: "Фразой"), symbol: "text.bubble") }
                Button { route = .hub(.autoImport) } label: { Chip(title: "Apple Pay", symbol: "apple.logo") }
            }
            .buttonStyle(PressStyle())
        }
        .card()
    }

    // MARK: Неделя

    private func weekCard(_ d: AppData) -> some View {
        let week = d.lastWeek
        let total = week.reduce(0) { $0 + $1.sum }
        let cal = Cal.current
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack(alignment: .firstTextBaseline) {
                Text(String(localized: "7 дней")).font(.system(.headline, design: .rounded))
                Spacer()
                Text(Money.format(total, d.base)).font(.system(.headline, design: .rounded)).moneyPrivacy(store.hide)
            }
            Chart(week) { item in
                BarMark(x: .value(String(localized: "День"), item.day, unit: .day), y: .value(String(localized: "Сумма"), item.sum))
                    .foregroundStyle(cal.isDateInToday(item.day) ? Palette.accent : Palette.ink.opacity(0.22))
                    .cornerRadius(6)
            }
            .chartYAxis(.hidden)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { v in
                    AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                        .foregroundStyle(Palette.muted)
                }
            }
            .frame(height: 110)
            .reveal()
            .moneyPrivacy(store.hide)
        }
        .card()
        .onTapGesture { route = .hub(.transactions) }
    }

    // MARK: Балл и платежи

    private func scoreCard(_ d: AppData) -> some View {
        let s = d.scoreDetail
        let tint = s.value >= 60 ? Palette.accent : s.value >= 40 ? Palette.amber : Palette.coral
        return VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Финансовый пульс"), systemImage: "waveform.path.ecg").font(.footnote.weight(.semibold)).foregroundStyle(Palette.coral)
                .lineLimit(1).minimumScaleFactor(0.65)
                .explained(String(localized: "Пульс от 0 до 100 — четыре опоры ваших финансов в одном числе. Нажмите, чтобы увидеть опоры и главный рычаг."))
                .frame(height: 16)
            HStack(spacing: DS.s10) {
                ZStack {
                    DotRing(progress: Double(s.value) / 100, tint: tint, count: 20)
                    Text("\(s.value)").font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(tint)
                }
                .frame(width: DS.iconXXL, height: DS.iconXXL)
                Text(s.title).font(.subheadline.weight(.semibold)).lineLimit(3).minimumScaleFactor(0.7).fixedSize(horizontal: false, vertical: true)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(s.next).font(.caption).foregroundStyle(Palette.muted).lineLimit(3).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card(padding: 16, radius: 22)
        .onTapGesture { route = .hub(.score) }
    }

    private func upcomingCard(_ d: AppData) -> some View {
        let next = d.upcomingPayments(until: Cal.current.date(byAdding: .day, value: 30, to: Date()) ?? Date())
        return VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Платежи"), systemImage: "arrow.triangle.2.circlepath").font(.footnote.weight(.semibold)).foregroundStyle(Palette.violet)
                .lineLimit(1).minimumScaleFactor(0.65)
                .explained(String(localized: "Все подписки и регулярные платежи, приведённые к сумме за месяц, и ближайшее списание."))
                .frame(height: 16)
            if let first = next.first {
                Text(Money.short(d.subscriptionsMonthly, d.base) + String(localized: "/мес"))
                    .font(.system(.title, design: .rounded, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
                    .moneyPrivacy(store.hide)
                ForEach(Array(next.prefix(3).enumerated()), id: \.offset) { i, r in
                    HStack(spacing: DS.s6) {
                        Text(r.name).font(i == 0 ? .subheadline.weight(.semibold) : .caption).lineLimit(1)
                            .foregroundStyle(i == 0 ? Palette.ink : Palette.muted)
                        Spacer(minLength: 2)
                        Text(Countdown.text(r.nextDate)).font(.caption2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(i == 0 ? Palette.violet : Palette.faint).lineLimit(1)
                    }
                }
                Text(Money.format(first.amount, first.currency))
                    .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            } else {
                Text(String(localized: "Нет")).font(.system(.title, design: .rounded, weight: .bold))
                Text(String(localized: "Добавьте подписки и регулярные платежи")).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .card(padding: 16, radius: 22)
        .onTapGesture { route = .upcoming }
    }

    // MARK: Недавние

    private func recentCard(_ d: AppData) -> some View {
        let recent = d.txns.sorted { $0.date > $1.date }.prefix(6)
        let groups = DayGroup.make(Array(recent))
        return VStack(alignment: .leading, spacing: DS.s12) {
            SectionTitle(title: String(localized: "Недавние"), trailing: String(localized: "Все")) { route = .hub(.transactions) }
            ForEach(groups) { group in
                let day = group.day
                let items = group.items
                HStack {
                    Text(DayFormat.label(day)).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    Spacer()
                    let sum = items.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
                    if sum > 0 { Text("−" + Money.format(sum, d.base)).font(.footnote).foregroundStyle(Palette.muted).moneyPrivacy(store.hide) }
                }
                .padding(.top, DS.s4)
                ForEach(items) { t in
                    Button { route = .detail(t.id) } label: {
                        if d.settings.recentStyle == 1 {
                            HStack(spacing: DS.s10) {
                                CategoryIcon(symbol: d.symbol(of: t), color: Color(hex: d.color(of: t)), size: 26)
                                Text(d.title(of: t)).font(.subheadline).lineLimit(1)
                                Spacer()
                                Text((t.kind == .income ? "+" : t.kind == .expense ? "−" : "") + Money.format(t.amount, t.currency))
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(t.kind == .income ? Palette.income : Palette.ink)
                                    .moneyPrivacy(store.hide)
                            }
                            .padding(.vertical, DS.s2)
                        } else {
                            TxnRow(txn: t)
                        }
                    }
                    .buttonStyle(PressStyle())
                    .foregroundStyle(Palette.ink)
                    .txnMenu(t)
                    .transition(.asymmetric(insertion: .flyIn, removal: .opacity))
                }
            }
        }
        .card()
        // Сюда прилетает новая трата.
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { Flight.shared.target = $0 }
        .onDisappear { Flight.shared.target = nil }
    }

    // MARK: Трекер и цель

    private func trackerCard(_ t: AbstainTracker, _ d: AppData) -> some View {
        let days = t.days()
        let next = t.nextMilestone()
        return HStack(spacing: DS.s16) {
            ZStack {
                ProgressRing(progress: next.map { Double(days) / Double($0) } ?? 1, lineWidth: 7, tint: Color(hex: t.colorHex))
                Text("\(days)").font(.system(.title2, design: .rounded, weight: .bold))
            }
            .frame(width: DS.iconXXL, height: DS.iconXXL)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(String(localized: "\(t.name): \(days) \(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) без"))
                    .font(.system(.headline, design: .rounded))
                Text(String(localized: "Сэкономлено \(Money.format(t.saved(), t.currency))")).font(.subheadline).foregroundStyle(Color(hex: t.colorHex)).moneyPrivacy(store.hide)
                if let n = next { Text(String(localized: "До значка «\(AbstainTracker.title(for: n))»: \(n - days) дн.")).font(.caption).foregroundStyle(Palette.muted) }
            }
            Spacer()
        }
        .card()
        .onTapGesture { route = .hub(.trackers) }
    }

    private func goalCard(_ g: Goal) -> some View {
        HStack(spacing: DS.s16) {
            ZStack {
                ProgressRing(progress: g.progress, lineWidth: 7, tint: Color(hex: g.colorHex))
                Image(systemName: g.symbol).font(.system(.title3, weight: .semibold)).foregroundStyle(Color(hex: g.colorHex))
            }
            .frame(width: DS.iconXXL, height: DS.iconXXL)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(g.name).font(.system(.headline, design: .rounded))
                Text(String(localized: "\(Money.short(g.saved, g.currency)) из \(Money.short(g.target, g.currency))"))
                    .font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                Text("\(Int(g.progress * 100))%").font(.caption.weight(.bold)).foregroundStyle(Color(hex: g.colorHex))
            }
            Spacer()
        }
        .card()
        .onTapGesture { route = .hub(.goals) }
    }

    // MARK: Счета

    @ViewBuilder private func accountsCard(_ d: AppData) -> some View {
        if d.settings.accountsLayout == 0, !d.visibleAccounts.filter({ !d.settings.accountsHidden.contains($0.id) }).isEmpty {
            // Кошелёк: счета стопкой, свайп листает.
            VStack(alignment: .leading, spacing: DS.s12) {
                SectionTitle(title: String(localized: "Счета"), trailing: Money.short(d.netWorth, d.base)) { route = .hub(.accounts) }
                    .moneyPrivacy(store.hide)
                WalletDeck(accounts: d.visibleAccounts.filter { !d.settings.accountsHidden.contains($0.id) },
                           onOpen: { a in openAccount = AccountRef(id: a.id) }, onAdd: { newAccount = true })
            }
        } else {
            accountsList(d)
        }
    }

    private func accountsList(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            SectionTitle(title: String(localized: "Счета"), trailing: Money.short(d.netWorth, d.base)) { route = .hub(.accounts) }
                .moneyPrivacy(store.hide)
            let shown = d.visibleAccounts.filter { !d.settings.accountsHidden.contains($0.id) }
            if d.settings.accountsLayout == 1 {
                // Стопка как в Wallet: карты непрозрачные, у каждой видна шапка с названием и остатком,
                // последняя — целиком. Нажатие открывает сам счёт.
                VStack(spacing: -(StackAccountCard.height - StackAccountCard.peek)) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { i, a in
                        Button { openAccount = AccountRef(id: a.id) } label: {
                            StackAccountCard(account: a, d: d, neutral: d.settings.accountsStyle == 1, isLast: i == shown.count - 1)
                        }
                        .buttonStyle(PressStyle())
                        .zIndex(Double(i))
                    }
                }
                .padding(.bottom, DS.s4)
            } else {
            ScrollView(.horizontal) {
                HStack(spacing: DS.s12) {
                    ForEach(shown) { a in
                        AccountMiniCard(account: a, balance: d.balance(of: a), base: d.base, baseBalance: d.convert(d.balance(of: a), from: a.currency, to: d.base),
                                        neutral: d.settings.accountsStyle == 1)
                            .onTapGesture { route = .hub(.accounts) }
                    }
                    Button { route = .hub(.accounts) } label: {
                        Image(systemName: "plus").font(.title2.weight(.semibold)).foregroundStyle(Palette.muted)
                            .frame(width: 70, height: 108)
                            .background(RoundedRectangle(cornerRadius: DS.rXL).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [6])).foregroundStyle(Palette.faint))
                    }
                }
            }
            .scrollIndicators(.hidden)
            }
        }
        .card()
    }

    // MARK: Липкая полоса

    private func stickyBar(_ d: AppData) -> some View {
        let budget = d.budget
        let spent = d.spentThisMonth
        let value = budget.map { $0 - spent } ?? spent
        return HStack(spacing: DS.s12) {
            AvatarView(size: DS.iconM)
            if let b = budget {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Palette.ink.opacity(0.1))
                        Capsule().fill(value < 0 ? Palette.coral : Palette.accent).frame(width: g.size.width * min(1, spent / b)).growIn()
                    }
                }
                .frame(height: 6)
            } else {
                Text(String(localized: "За \(DayFormat.monthName(Date()))")).font(.subheadline).foregroundStyle(Palette.muted)
                Spacer()
            }
            BigAmount(value: abs(value), currency: d.base, size: 26, color: value < 0 ? Palette.coral : Palette.ink)
                .fixedSize()
                .moneyPrivacy(store.hide)
        }
        .padding(.horizontal, DS.s14)
        .frame(height: 58)
        .glass(Capsule())
        .padding(.horizontal, DS.s16)
        .onTapGesture { route = .hub(.analytics) }
    }
}

// MARK: - Мини-карта счёта

struct AccountMiniCard: View {
    @Environment(\.hideAmounts) private var hidden
    @Environment(SpendStore.self) private var store
    var account: Account
    var balance: Double
    var base: String
    var baseBalance: Double
    var neutral = false
    var wide = false

    var body: some View {
        let c = neutral ? Color(hex: 0x3F3F46) : Color(hex: account.colorHex)
        VStack(alignment: .leading, spacing: DS.s6) {
            HStack {
                Image(systemName: account.kind.symbol).font(.system(.subheadline, weight: .semibold))
                Spacer()
                if account.isDefault { Image(systemName: "star.fill").font(.caption2) }
            }
            .foregroundStyle(.white.opacity(0.9))
            Spacer(minLength: 0)
            Text(account.name).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.85)).lineLimit(1)
            Text(Money.format(balance, account.currency)).font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
            if account.currency != base {
                Text("≈ " + Money.short(baseBalance, base)).font(.caption2).foregroundStyle(.white.opacity(0.7)).moneyPrivacy(store.hide)
            }
        }
        .padding(DS.s14)
        .frame(width: wide ? nil : 168, height: 108)
        .frame(maxWidth: wide ? .infinity : nil)
        .background(
            RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                .fill(LinearGradient(colors: [c.opacity(0.85), c.opacity(0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.ink.opacity(0.15)))
    }
}

private struct Example: Identifiable {
    var title: String
    var category: String
    var amount: Double
    var id: String { category }

    static let all = [
        Example(title: String(localized: "☕️ Кофе").noEmoji, category: "cafe.coffee", amount: 4.5),
        Example(title: String(localized: "🛒 Продукты").noEmoji, category: "food", amount: 35),
        Example(title: String(localized: "🚕 Такси").noEmoji, category: "transport.taxi", amount: 12),
        Example(title: String(localized: "🍕 Обед").noEmoji, category: "cafe", amount: 15),
    ]
}

/// Едва заметная точечная сетка на фоне.
struct DotGrid: View {
    var body: some View {
        Canvas { ctx, size in
            let step: CGFloat = 22
            var y: CGFloat = 0
            while y < size.height {
                var x: CGFloat = 0
                while x < size.width {
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.6, height: 1.6)), with: .color(.white.opacity(0.045)))
                    x += step
                }
                y += step
            }
        }
    }
}


/// Ссылка на счёт для листов на главной.
struct AccountRef: Identifiable { var id: UUID }


// MARK: - Прокрутка главной без лишних пересчётов

@Observable final class HomeScroll {
    var scrolling = false
    var collapsed = false
    var scrolled = false
}

/// Ставит частицы на паузу; пересчитывается только этот модификатор, а не вся главная.
private struct ParticlesPauser: ViewModifier {
    let scroll: HomeScroll
    func body(content: Content) -> some View {
        content.environment(\.particlesPaused, scroll.scrolling || scroll.collapsed)
    }
}

/// Плавная тень под часами: без живого размытия, чтобы не нагружать прокрутку.
private struct HomeTopVeil: View {
    let scroll: HomeScroll
    var compact: Bool
    var body: some View {
        GeometryReader { g in
            LinearGradient(stops: [.init(color: Palette.bg.opacity(0.9), location: 0), .init(color: Palette.bg.opacity(0.6), location: 0.5), .init(color: Palette.bg.opacity(0), location: 1)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: g.safeAreaInsets.top + (scroll.collapsed && compact ? 44 : 14))
                .offset(y: -g.safeAreaInsets.top)
                .opacity(scroll.scrolled ? 1 : 0)
        }
        .allowsHitTesting(false)
    }
}

private struct HomeStickyHost<Bar: View>: View {
    let scroll: HomeScroll
    var enabled: Bool
    @ViewBuilder var bar: () -> Bar
    var body: some View {
        if scroll.collapsed && enabled { bar().transition(.move(edge: .top).combined(with: .opacity)) }
    }
}


/// Несколько трекеров на главной: листаются свайпом, точки снизу показывают, какой открыт.
private struct TrackerPager<Card: View>: View {
    var trackers: [AbstainTracker]
    @ViewBuilder var card: (AbstainTracker) -> Card
    @State private var page: UUID?

    var body: some View {
        VStack(spacing: DS.s8) {
            ScrollView(.horizontal) {
                LazyHStack(spacing: DS.s10) {
                    ForEach(trackers) { t in
                        card(t).containerRelativeFrame(.horizontal).id(t.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $page)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            HStack(spacing: 6) {
                ForEach(trackers) { t in
                    Capsule().fill((page ?? trackers.first?.id) == t.id ? Palette.ink : Palette.faint)
                        .frame(width: (page ?? trackers.first?.id) == t.id ? 16 : 6, height: 6)
                }
            }
            .animation(.snappy, value: page)
        }
        .sensoryFeedback(.selection, trigger: page)
    }
}
