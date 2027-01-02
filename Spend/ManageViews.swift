import SwiftUI
import Charts

// MARK: - Счета

struct AccountsView: View {
    /// Строка счёта раскрывается в его экран из того места, где стояла.
    @Namespace private var zoom
    @Environment(SpendStore.self) private var store
    @State private var editing: AccountEdit? = DebugFlags.value("-form") == "account"
        ? AccountEdit(account: Account(name: String(localized: "Карта"), kind: .card, currency: "EUR", colorHex: 0x60A5FA), isNew: false, balance: 1240) : nil
    @State private var sharing: ShareURL?
    @State private var reordering = false

    struct AccountEdit: Identifiable {
        var account: Account
        var isNew: Bool
        var balance: Double?
        var id: UUID { account.id }
    }

    var body: some View {
        let d = store.data
        let custom = d.accounts.compactMap { $0.group?.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.uniqued()
        let groups: [AccountGroup] = custom.isEmpty
            ? AccountKind.allCases.compactMap { k -> AccountGroup? in
                let list = d.accounts.filter { $0.kind == k }
                return list.isEmpty ? nil : AccountGroup(title: k.title, list: list)
            }
            : (custom + [""]).compactMap { g -> AccountGroup? in
                let list = d.accounts.filter { ($0.group?.trimmingCharacters(in: .whitespaces) ?? "") == g }
                return list.isEmpty ? nil : AccountGroup(title: g.isEmpty ? String(localized: "Другие") : g, list: list)
            }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(String(localized: "Капитал")).font(.subheadline).foregroundStyle(Palette.muted)
                    BigAmount(value: d.netWorth, currency: d.base, size: 44)
                        .moneyPrivacy(store.hide)
                    Text(String(localized: "Сумма всех счетов в \(d.base) по текущему курсу")).font(.caption).foregroundStyle(Palette.faint)
                    MilestoneLine(value: d.netWorth, currency: d.base)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                // Сначала сами счета — ради них сюда и заходят; аналитика капитала ниже.
                ForEach(groups) { g in
                    let list = g.list
                    VStack(alignment: .leading, spacing: DS.s12) {
                        HStack {
                            Text(g.title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                            Spacer()
                            let sum = list.filter { !$0.excludeFromNetWorth }.reduce(0) { $0 + d.convert(d.balance(of: $1), from: $1.currency, to: d.base) }
                            Text(Money.format(sum, d.base)).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        }
                        ForEach(list) { a in
                            NavigationLink { AccountDetailView(accountID: a.id) } label: { row(d, a) }
                                .matchedTransitionSource(id: a.id, in: zoom)
                                .buttonStyle(.plain)
                                .contextMenu {
                                    Button { editing = AccountEdit(account: a, isNew: false, balance: d.balance(of: a)) } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                                    Button { pin(a) } label: {
                                        Label(d.pinnedAccountIDs.contains(a.id) ? String(localized: "Убрать с главной") : String(localized: "Закрепить на главной"), systemImage: "pin")
                                    }
                                    Button {
                                        var c = a; c.isDefault = true; store.saveAccount(c)
                                    } label: { Label(String(localized: "Сделать основным"), systemImage: "star") }
                                    Button {
                                        if let url = StatementPDF.make(a, d, interval: d.thisMonth) { sharing = ShareURL(url: url) }
                                    } label: { Label(String(localized: "Выписка за месяц (PDF)"), systemImage: "doc.richtext") }
                                }
                        }
                    }
                    .card()
                }

                Button {
                    editing = AccountEdit(account: Account(name: "", kind: .card, currency: d.base, colorHex: Palette.swatches.randomElement() ?? 0x60A5FA), isNew: true)
                } label: {
                    Label(String(localized: "Добавить счёт"), systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity).frame(height: DS.controlL)
                        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.ink.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                        .foregroundStyle(Palette.control)
                }
                .buttonStyle(PressStyle())

                CapitalInsightsCard()
                MonthChangeCard()
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.blue)
        .navigationTitle(String(localized: "Счета"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    ForEach(AccountKind.allCases, id: \.self) { k in
                        Button {
                            editing = AccountEdit(account: Account(name: "", kind: k, currency: store.data.base, colorHex: Palette.swatches.randomElement() ?? 0x60A5FA), isNew: true)
                        } label: { Label(k.title, systemImage: k.symbol) }
                    }
                } label: { Image(systemName: "plus").spokenSymbol("plus") }
                .accessibilityLabel(String(localized: "Добавить счёт"))
            }
            ToolbarItem(placement: .primaryAction) {
                Button { reordering = true } label: { Image(systemName: "arrow.up.arrow.down") }
                    .accessibilityLabel(String(localized: "Порядок"))
            }
        }
        .sheet(isPresented: $reordering) {
            let d = store.data
            ReorderSheet(title: String(localized: "Порядок счетов"),
                         items: d.accounts.map { a in ReorderItem(id: a.id.uuidString, title: a.name, symbol: a.kind.symbol, color: a.colorHex,
                                                                  trailing: store.hide ? nil : Money.short(d.balance(of: a), a.currency)) }) { ids in
                store.change { d in
                    d.accounts.sort { (ids.firstIndex(of: $0.id.uuidString) ?? .max) < (ids.firstIndex(of: $1.id.uuidString) ?? .max) }
                }
            }
        }
        .sheet(item: $sharing) { s in ShareSheet(items: [s.url]).presentationDetents([.medium, .large]) }
        .sheet(item: $editing) { e in
            LimitGate(kind: .accounts, count: store.data.accounts.count, isNew: e.isNew) {
                AccountEditor(account: e.account, isNew: e.isNew, balance: e.balance).environment(store)
            }
        }
    }

    private func pin(_ a: Account) {
        store.change { d in
            if let i = d.pinnedAccountIDs.firstIndex(of: a.id) { d.pinnedAccountIDs.remove(at: i) } else { d.pinnedAccountIDs.append(a.id) }
        }
    }

    private func row(_ d: AppData, _ a: Account) -> some View {
        let bal = d.balance(of: a)
        let monthItems = d.items(in: d.thisMonth).filter { $0.accountID == a.id }
        return HStack(spacing: DS.s14) {
            Group {
                if (a.kind == .card || a.kind == .credit), a.cardSystem != nil || a.last4 != nil {
                    CardFace(account: a)
                } else {
                    Image(systemName: a.kind.symbol)
                        .font(.system(.body, weight: .semibold))
                        .foregroundStyle(Color(hex: a.colorHex))
                }
            }
            .frame(width: DS.iconL, height: DS.iconL)
            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Color(hex: a.colorHex).opacity(0.16)))
            VStack(alignment: .leading, spacing: DS.s4) {
                HStack(spacing: DS.s6) {
                    Text(a.name).font(.system(.body, design: .rounded).weight(.semibold))
                    if a.isDefault { Image(systemName: "star.fill").font(.caption2).foregroundStyle(Palette.amber) }
                    if d.pinnedAccountIDs.contains(a.id) { Image(systemName: "pin.fill").font(.caption2).foregroundStyle(Palette.muted) }
                    if a.isHidden { Image(systemName: "eye.slash").font(.caption2).foregroundStyle(Palette.muted) }
                }
                Text(monthItems.isEmpty ? Currencies.name(a.currency) : String(localized: "\(monthItems.count) \(plural(monthItems.count, String(localized: "операция"), String(localized: "операции"), String(localized: "операций"))) в этом месяце"))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text(Money.format(bal, a.currency))
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(bal < 0 ? Palette.coral : Palette.ink)
                    .moneyPrivacy(store.hide)
                if let lim = a.creditLimit, lim > 0 {
                    Text(String(localized: "доступно \(Money.short(lim + bal, a.currency))")).font(.caption2).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                } else if let r = a.reserved, r > 0 {
                    Text(String(localized: "свободно \(Money.short(bal - r, a.currency))")).font(.caption2).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                } else if a.currency != d.base {
                    Text("≈ " + Money.short(d.convert(bal, from: a.currency, to: d.base), d.base)).font(.caption2).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
            }
        }
        .contentShape(Rectangle())
    }
}

struct AccountGroup: Identifiable {
    var title: String
    var list: [Account]
    var id: String { title }
}

// MARK: - Категории

struct CategoriesView: View {
    @Environment(SpendStore.self) private var store
    @State private var kind: TxKind = .expense
    @State private var editing: CategoryEdit?
    @State private var query = ""
    @State private var reordering = false

    private func matches(_ c: SpendCategory) -> Bool { query.isEmpty || c.name.localizedCaseInsensitiveContains(query) }

    struct CategoryEdit: Identifiable {
        var category: SpendCategory
        var isNew: Bool
        var id: String { category.id }
    }

    var body: some View {
        let d = store.data
        let month = d.thisMonth
        let expCount = d.categories.filter { $0.kind == .expense && $0.parentID == nil }.count
        let incCount = d.categories.filter { $0.kind == .income && $0.parentID == nil }.count
        GlassList {
            Section {
                VStack(spacing: DS.s14) {
                    Segments(selection: $kind.animation(.snappy), items: [(TxKind.expense, String(localized: "Расходы")), (TxKind.income, String(localized: "Доходы"))])
                    summary(d, month: month, expCount: expCount, incCount: incCount)
                }
                .padding(.top, DS.s4)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            ForEach(d.topCategories(kind).filter { t in matches(t) || d.children(of: t.id).contains(where: matches) }) { top in
                Section {
                    row(d, top, month: month, isTop: true)
                    ForEach(d.children(of: top.id).filter { matches(top) || matches($0) }) { c in row(d, c, month: month, isTop: false) }
                        .onMove { from, to in move(parent: top.id, from: from, to: to) }
                    Button {
                        editing = CategoryEdit(category: SpendCategory(id: UUID().uuidString, name: "", symbol: top.symbol, colorHex: top.colorHex, parentID: top.id, kind: kind, order: d.children(of: top.id).count), isNew: true)
                    } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "plus").font(.system(.footnote, weight: .bold)).foregroundStyle(Color(hex: top.colorHex))
                                .frame(width: 32, height: 32)
                                .background(Circle().strokeBorder(Color(hex: top.colorHex).opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3])))
                                .padding(.leading, 18)
                            Text(String(localized: "Подкатегория")).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                        }
                    }
                }
                .listRowBackground(
                    ZStack {
                        Rectangle().fill(.surface)
                        LinearGradient(colors: [Color(hex: top.colorHex).opacity(0.10), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
                    }
                )
            }
            Section {
                Button {
                    editing = CategoryEdit(category: SpendCategory(id: UUID().uuidString, name: "", symbol: "circle.dashed", colorHex: Palette.neutralSwatch, kind: kind, order: d.topCategories(kind).count), isNew: true)
                } label: {
                    Label(String(localized: "Новая категория"), systemImage: "plus.circle.fill").foregroundStyle(Palette.control)
                }
                let missing = DefaultData.categories.filter { c in !d.categories.contains { $0.id == c.id } && (c.parentID == nil || d.categories.contains { $0.id == c.parentID }) }
                if !missing.isEmpty {
                    Button {
                        store.change { $0.categories.append(contentsOf: missing) }
                        store.show(String(localized: "Добавлено категорий: \(missing.count)"))
                    } label: {
                        Label(String(localized: "Добавить стандартные категории · \(missing.count)"), systemImage: "square.stack.3d.down.right.fill").foregroundStyle(Palette.blue)
                    }
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .themedList(Palette.blue)
        .navigationTitle(String(localized: "Категории"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: String(localized: "Поиск категории"))
        // Сверху — быстрые действия: новая категория и порядок. «Новая категория» внизу списка остаётся.
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    editing = CategoryEdit(category: SpendCategory(id: UUID().uuidString, name: "", symbol: "circle.dashed", colorHex: Palette.neutralSwatch, kind: kind, order: store.data.topCategories(kind).count), isNew: true)
                } label: { Image(systemName: "plus") }
                .accessibilityLabel(String(localized: "Новая категория"))
                Button { reordering = true } label: { Image(systemName: "arrow.up.arrow.down") }
                    .accessibilityLabel(String(localized: "Порядок"))
            }
        }
        .sheet(isPresented: $reordering) {
            ReorderSheet(title: kind == .expense ? String(localized: "Порядок расходов") : String(localized: "Порядок доходов"),
                         items: store.data.topCategories(kind).map { ReorderItem(id: $0.id, title: $0.name, symbol: $0.symbol, color: $0.colorHex) }) { ids in
                store.change { d in
                    for (i, id) in ids.enumerated() {
                        if let idx = d.categories.firstIndex(where: { $0.id == id }) { d.categories[idx].order = i }
                    }
                }
            }
        }
        .sheet(item: $editing) { e in CategoryEditor(category: e.category, isNew: e.isNew).environment(store) }
        .task {
            if DebugFlags.value("-form") == "category", let c = store.data.topCategories(.expense).first {
                try? await Task.sleep(for: .milliseconds(700)) // шит не открывается во время анимации перехода
                editing = CategoryEdit(category: c, isNew: false)
            }
        }
    }

    private func row(_ d: AppData, _ c: SpendCategory, month: DateInterval, isTop: Bool) -> some View {
        let spent = d.items(in: month, kind: kind).filter { isTop ? d.topCategory($0.categoryID)?.id == c.id : $0.categoryID == c.id }.reduce(0) { $0 + d.baseAmount($1) }
        return Button { editing = CategoryEdit(category: c, isNew: false) } label: {
            HStack(spacing: DS.s12) {
                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: isTop ? 44 : 32)
                    .padding(.leading, isTop ? 0 : 18)
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(c.name).font(isTop ? .system(.body, design: .rounded).weight(.bold) : .subheadline).foregroundStyle(Palette.ink)
                    if isTop, spent > 0 {
                        let total = max(0.01, d.items(in: month, kind: kind).reduce(0) { $0 + d.baseAmount($1) })
                        GeometryReader { g in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.ink.opacity(0.07))
                                Capsule().fill(Color(hex: c.colorHex)).frame(width: max(DS.s4, g.size.width * min(1, spent / total))).growIn()
                            }
                        }
                        .frame(height: DS.s4)
                        .accessibilityHidden(true)
                    }
                }
                Spacer(minLength: DS.s8)
                if spent > 0 {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(Money.format(spent, d.base)).font(isTop ? .subheadline.weight(.medium) : .footnote).monospacedDigit()
                            .foregroundStyle(isTop ? Palette.ink : Palette.muted).moneyPrivacy(store.hide)
                        if isTop {
                            let total = max(0.01, d.items(in: month, kind: kind).reduce(0) { $0 + d.baseAmount($1) })
                            Text(verbatim: "\(Int((spent / total * 100).rounded()))%").font(.caption2.weight(.semibold)).monospacedDigit()
                                .foregroundStyle(Color(hex: c.colorHex))
                        }
                    }
                } else if !isTop {
                    Text(verbatim: "—").font(.footnote).foregroundStyle(Palette.faint)
                }
            }
        }
    }

    /// Сводка сверху: сколько ушло за месяц и полоса долей по категориям.
    private func summary(_ d: AppData, month: DateInterval, expCount: Int, incCount: Int) -> some View {
        let items = d.items(in: month, kind: kind)
        let total = items.reduce(0) { $0 + d.baseAmount($1) }
        let named: [(Color, Double, String)] = d.topCategories(kind).compactMap { c in
            let v = items.filter { d.topCategory($0.categoryID)?.id == c.id }.reduce(0) { $0 + d.baseAmount($1) }
            return v > 0 ? (Color(hex: c.colorHex), v, c.name) : nil
        }
        .sorted { $0.1 > $1.1 }
        let shares = named.map { ($0.0, $0.1) }
        let tint = kind == .income ? Palette.income : Palette.blue
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack(alignment: .center, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(String(localized: "За \(DayFormat.monthName(month.start))"))
                        .font(.caption.weight(.semibold)).foregroundStyle(tint)
                    Text(Money.format(total, d.base)).font(.system(.title, design: .rounded).weight(.bold))
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText()).moneyPrivacy(store.hide)
                    Text(String(localized: "Категорий: \(kind == .income ? incCount : expCount)")).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 0)
                // Кольцо долей: каждая категория — своей дугой, в центре доля самой крупной.
                ZStack {
                    Circle().stroke(Palette.ink.opacity(0.08), lineWidth: 8)
                    ForEach(shares.indices, id: \.self) { i in
                        let start = shares.prefix(i).reduce(0) { $0 + $1.1 } / max(total, 0.01)
                        let end = start + shares[i].1 / max(total, 0.01)
                        Circle().trim(from: start + 0.006, to: max(start + 0.008, end - 0.006))
                            .stroke(shares[i].0, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    if let first = shares.first {
                        Text(verbatim: "\(Int((first.1 / max(total, 0.01) * 100).rounded()))%")
                            .font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                    }
                }
                .frame(width: 66, height: 66)
                .padding(4)
                .animation(.snappy, value: kind)
            }
            // Топ-3 категории: точка цвета, название и доля.
            if named.isEmpty {
                Label(String(localized: "Расходных: \(expCount) · доходных: \(incCount)"), systemImage: "square.grid.2x2.fill")
                    .font(.caption).foregroundStyle(Palette.muted)
            } else {
                HStack(spacing: DS.s12) {
                    ForEach(Array(named.prefix(3).enumerated()), id: \.offset) { _, n in
                        HStack(spacing: DS.s4) {
                            Circle().fill(n.0).frame(width: 8, height: 8)
                            Text(n.2).lineLimit(1)
                            Text(verbatim: "\(Int((n.1 / max(total, 0.01) * 100).rounded()))%").foregroundStyle(Palette.muted).monospacedDigit()
                        }
                        .font(.caption.weight(.medium))
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(DS.s16)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
            .fill(LinearGradient(colors: [tint.opacity(0.18), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(tint.opacity(0.2)))
    }

    private func move(parent: String, from: IndexSet, to: Int) {
        store.change { d in
            var kids = d.children(of: parent)
            kids.move(fromOffsets: from, toOffset: to)
            for (i, k) in kids.enumerated() {
                if let idx = d.categories.firstIndex(where: { $0.id == k.id }) { d.categories[idx].order = i }
            }
        }
    }
}

// MARK: - История изменений

struct HistoryView: View {
    @Environment(SpendStore.self) private var store
    @State private var filter: HistoryEvent.Action?
    @State private var confirmClear = false

    private func activity(_ d: AppData) -> some View {
        let cal = Cal.current
        let today = cal.startOfDay(for: Date())
        let counts = (0..<30).reversed().map { i -> Int in
            let day = cal.date(byAdding: .day, value: -i, to: today) ?? today
            return d.history.filter { cal.isDate($0.date, inSameDayAs: day) }.count
        }
        let mx = max(1, counts.max() ?? 1)
        return VStack(alignment: .leading, spacing: DS.s8) {
            Text(String(localized: "Активность за 30 дней")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
            HStack(alignment: .bottom, spacing: DS.s4) {
                ForEach(Array(counts.enumerated()), id: \.offset) { _, c in
                    Capsule().fill(c == 0 ? Palette.ink.opacity(0.08) : Palette.violet)
                        .frame(maxWidth: .infinity).frame(height: max(4, CGFloat(c) / CGFloat(mx) * 54))
                }
            }
            .frame(height: 56, alignment: .bottom)
        }
        .card(padding: 14, radius: 20)
    }

    var body: some View {
        let d = store.data
        let events = d.history.filter { filter == nil || $0.action == filter }.sorted { $0.date > $1.date }
        let groups = Dictionary(grouping: events) { Cal.current.startOfDay(for: $0.date) }
            .map { HistoryDay(day: $0.key, items: $0.value) }
            .sorted { $0.day > $1.day }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s8) {
                        Button { filter = nil } label: { Chip(title: String(localized: "Все"), active: filter == nil) }
                        ForEach(HistoryEvent.Action.allCases, id: \.self) { a in
                            Button { filter = a } label: { Chip(title: a.title, active: filter == a) }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                if !d.history.isEmpty { activity(d) }
                if events.isEmpty {
                    EmptyState(symbol: "clock.arrow.circlepath", title: String(localized: "История пуста"), subtitle: String(localized: "Здесь появится каждое изменение: добавление, правка и удаление."))
                }
                ForEach(groups) { g in
                    VStack(alignment: .leading, spacing: DS.s12) {
                        Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                        ForEach(g.items) { e in
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: e.symbol, color: Color(hex: e.colorHex), size: DS.iconML)
                                VStack(alignment: .leading, spacing: DS.s2) {
                                    Text(e.title).lineLimit(1)
                                    Text("\(e.action.title) · \(e.objectType) · \(DayFormat.time(e.date))").font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer(minLength: DS.s8)
                                // Сумма и «Вернуть» друг под другом — подпись слева не сжимается в две строки.
                                VStack(alignment: .trailing, spacing: DS.s4) {
                                    if let a = e.amount, let c = e.currency {
                                        Text(Money.format(a, c)).font(.subheadline.weight(.semibold))
                                            .strikethrough(e.action == .deleted)
                                            .foregroundStyle(e.action == .deleted ? Palette.muted : Palette.ink)
                                            .moneyPrivacy(store.hide)
                                    }
                                    if e.action == .deleted, let t = e.txn, !d.txns.contains(where: { $0.id == t.id }) {
                                        Button(String(localized: "Вернуть")) { store.restore(t) }
                                            .font(.caption.weight(.bold)).buttonStyle(.bordered).controlSize(.mini).tint(Palette.control)
                                    }
                                }
                            }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "История"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !store.data.history.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button(role: .destructive) { confirmClear = true } label: { Image(systemName: "trash").spokenSymbol("trash") }
                        .accessibilityLabel(String(localized: "Очистить историю"))
                }
            }
        }
        .confirmationDialog(String(localized: "Очистить историю?"), isPresented: $confirmClear, titleVisibility: .visible) {
            Button(String(localized: "Очистить историю"), role: .destructive) { store.change { $0.history = [] } }
        } message: { Text(String(localized: "Операции не удалятся — только журнал изменений.")) }
    }
}

struct HistoryDay: Identifiable {
    var day: Date
    var items: [HistoryEvent]
    var id: Date { day }
}

// MARK: - Шаблоны

struct TemplatesView: View {
    @Environment(SpendStore.self) private var store
    @State private var entry: EntryConfig?
    @State private var editing: TxnTemplate?
    @State private var adding = false

    var body: some View {
        let d = store.data
        GlassList {
            if d.templates.isEmpty {
                EmptyState(symbol: "bookmark", title: String(localized: "Шаблонов пока нет"), subtitle: String(localized: "Сохраните частую трату как шаблон из экрана ввода или из карточки операции — потом её можно записать в одно касание."),
                           button: String(localized: "Создать шаблон")) { adding = true }
                    .listRowBackground(Color.clear)
            }
            if !d.templates.isEmpty {
                // Вступление — отдельной секцией: иначе первая строка прилипает к нему квадратным краем.
                Section {
                VStack(alignment: .leading, spacing: DS.s8) {
                    CardHeader(symbol: "bookmark.fill", title: String(localized: "Запись в одно касание"), tint: Palette.violet) {
                        StatusPill(text: "\(d.templates.count)", tint: Palette.violet)
                    }
                    Text(String(localized: "Плюс справа записывает сразу, касание строки открывает ввод с готовыми полями."))
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
                .card(padding: DS.s16, radius: DS.rCard, tint: Palette.violet)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            Section {
            ForEach(d.templates) { t in
                HStack(spacing: DS.s12) {
                    let c = d.category(t.categoryID)
                    CategoryIcon(symbol: c?.symbol ?? t.kind.symbol, color: Color(hex: c?.colorHex ?? 0x8B5CF6), size: DS.iconML)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(t.name)
                        Text(c?.name ?? t.kind.title).font(.caption).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Text(Money.signed(t.amount, t.currency, kind: t.kind)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                    Button {
                        let txn = Txn(kind: t.kind, amount: t.amount, currency: t.currency, accountID: t.accountID ?? d.defaultAccount?.id, categoryID: t.categoryID, note: t.note, source: .template)
                        store.save(txn, isNew: true)
                        store.show(String(localized: "Записано: \(t.name)"))
                    } label: {
                        Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Palette.control)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(Text(String(localized: "Записать")) + Text(" " + t.name))
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    entry = EntryConfig(kind: t.kind, amount: t.amount, currency: t.currency, categoryID: t.categoryID, accountID: t.accountID, note: t.note, source: .template)
                }
                .listRowBackground(Rectangle().fill(.surface))
                .contextMenu {
                    Button { editing = t } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                    Button(role: .destructive) { store.change { $0.templates.removeAll { $0.id == t.id } } } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                }
                .swipeActions(edge: .leading) {
                    Button { editing = t } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }.tint(Palette.violet)
                }
            }
            .onDelete { idx in store.change { $0.templates.remove(atOffsets: idx) } }
            .onMove { from, to in store.change { $0.templates.move(fromOffsets: from, toOffset: to) } }
            }
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.violet)
        .navigationTitle(String(localized: "Шаблоны"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !d.templates.isEmpty { ToolbarItem(placement: .primaryAction) { EditButton() } }
            ToolbarItem(placement: .primaryAction) {
                Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text(String(localized: "Новый шаблон"))) }
            }
        }
        .sheet(item: $entry) { c in EntrySheet(config: c).environment(store) }
        .sheet(isPresented: $adding) { TemplateEditor(template: nil, base: d.base).environment(store) }
        .sheet(item: $editing) { t in TemplateEditor(template: t, base: d.base).environment(store) }
    }
}

extension EntryConfig: Identifiable {}

// MARK: - Правила категорий

struct RulesView: View {
    @Environment(SpendStore.self) private var store
    @State private var newText = ""
    @State private var newCategory: String?
    @State private var picking = false

    private func ruleStat(_ value: String, _ title: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(tint)
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }

    var body: some View {
        let d = store.data
        GlassList {
            Section {
                let ignored = d.rules.filter(\.ignore).count
                VStack(alignment: .leading, spacing: DS.s10) {
                    CardHeader(symbol: "wand.and.stars", title: String(localized: "Категории ставятся сами"), tint: Palette.sky) {
                        StatusPill(text: String(localized: "Правил: \(d.rules.count)"), tint: Palette.sky)
                    }
                    HStack(spacing: DS.s8) {
                        ruleStat("\(d.rules.count - ignored)", String(localized: "С категорией"), Palette.income)
                        ruleStat("\(ignored)", String(localized: "Игнорируются"), Palette.coral)
                    }
                }
                .card(padding: DS.s16, radius: DS.rCard, tint: Palette.sky)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
            }
            Section(String(localized: "Новое правило")) {
                IconField(symbol: "storefront.fill") { TextField(String(localized: "Место содержит… (например, Lidl)"), text: $newText) }
                Button {
                    picking = true
                } label: {
                    IconField(symbol: "tag.fill") {
                        Text(String(localized: "Категория")).foregroundStyle(Palette.ink)
                        Spacer()
                        if let c = d.category(newCategory) {
                            CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: 24)
                            Text(c.name).foregroundStyle(Palette.ink)
                        } else {
                            Text(String(localized: "Выбрать")).foregroundStyle(Palette.muted)
                        }
                        Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint)
                    }
                }
                let probe = newText.trimmingCharacters(in: .whitespaces).lowercased()
                if probe.count >= 2 {
                    let hits = d.txns.filter { $0.merchant.lowercased().contains(probe) }.count
                    Text(String(localized: "Под правило попадают уже записанные операции: \(hits)"))
                        .font(.caption).foregroundStyle(Palette.muted)
                    if hits > 0, newCategory != nil {
                        Button(String(localized: "Добавить и применить к прошлым")) {
                            let cat = newCategory
                            store.change { dd in
                                dd.rules.insert(MerchantRule(contains: probe, categoryID: cat), at: 0)
                                for i in dd.txns.indices where dd.txns[i].kind == .expense && dd.txns[i].merchant.lowercased().contains(probe) { dd.txns[i].categoryID = cat }
                            }
                            newText = ""; newCategory = nil
                            store.show(String(localized: "Правило добавлено"), symbol: "wand.and.stars")
                        }
                    }
                }
                let ready = !newText.trimmingCharacters(in: .whitespaces).isEmpty && newCategory != nil
                Button {
                    let text = newText.trimmingCharacters(in: .whitespaces)
                    store.change { $0.rules.insert(MerchantRule(contains: text, categoryID: newCategory), at: 0) }
                    newText = ""; newCategory = nil
                    store.show(String(localized: "Правило добавлено"), symbol: "wand.and.stars")
                } label: {
                    Label(String(localized: "Добавить правило"), systemImage: "plus.circle.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(ready ? Palette.violet : Palette.faint)
                }
                .disabled(!ready)
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                if d.rules.isEmpty {
                    // Пустой список — пример того, как выглядит правило, вместо голого заголовка.
                    HStack(spacing: DS.s12) {
                        Text(verbatim: "«Lidl»").font(.body.weight(.semibold))
                            .padding(.horizontal, DS.s12).frame(height: 34).background(Capsule().fill(Palette.ink.opacity(0.07)))
                        Image(systemName: "arrow.right").font(.footnote.weight(.bold)).foregroundStyle(Palette.faint)
                        CategoryIcon(symbol: "cart.fill", color: Palette.income, size: 30)
                        Text(String(localized: "Продукты")).font(.body.weight(.medium))
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, DS.s4)
                    .opacity(0.75)
                }
                ForEach(d.rules) { r in
                    HStack(spacing: DS.s12) {
                        let c = d.category(r.categoryID)
                        CategoryIcon(symbol: r.ignore ? "nosign" : (c?.symbol ?? "questionmark"), color: r.ignore ? Palette.muted : Color(hex: c?.colorHex ?? 0x8E8E98), size: DS.iconM)
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text("«\(r.contains)»").font(.body.weight(.medium))
                            Text(r.ignore ? String(localized: "Не записывать") : String(localized: "→ \(c?.name ?? String(localized: "Без категории"))")).font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Toggle(isOn: Binding(get: { r.ignore }, set: { v in
                            store.change { d in if let i = d.rules.firstIndex(where: { $0.id == r.id }) { d.rules[i].ignore = v } }
                        })) {
                            Label(String(localized: "Игнор"), systemImage: "nosign").font(.caption.weight(.semibold))
                        }
                        .toggleStyle(.button)
                        .tint(Palette.coral)
                    }
                }
                .onDelete { idx in store.change { $0.rules.remove(atOffsets: idx) } }
            } header: {
                Text(String(localized: "Правила"))
            } footer: {
                Text(String(localized: "Правило создаётся само, когда вы меняете категорию у операции с местом покупки. Кнопка «Игнор» — такие покупки Apple Pay не записываются (например, пополнение своей же карты). Смахните влево, чтобы удалить."))
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.violet)
        .navigationTitle(String(localized: "Правила"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $picking) {
            CategoryPickerSheet(kind: .expense, selection: $newCategory).environment(store)
        }
    }
}

// MARK: - Валюта и курсы

struct CurrencyView: View {
    @Environment(SpendStore.self) private var store
    @State private var amount: Double? = 100
    @State private var from = "EUR"
    @State private var to = "RON"
    @State private var query = ""
    @State private var symbolFor: String?
    @State private var symbolText = ""
    @State private var choosingBase = false
    @State private var swapTurns = 0

    var body: some View {
        let d = store.data
        let favourites = Array((d.settings.favoriteCurrencies + d.accounts.map(\.currency) + d.txns.suffix(200).map(\.currency) + [d.base]).uniqued())
        GlassList {
            Section {
                converter(d)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                Button { choosingBase = true } label: {
                    HStack(spacing: DS.s12) {
                        CurrencyBadge(code: d.base, size: 30)
                            .frame(width: DS.iconML, height: DS.iconML)
                            .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(Palette.ink.opacity(0.07)))
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(String(localized: "Основная валюта")).font(.caption).foregroundStyle(Palette.muted)
                            Text(verbatim: "\(d.base) · \(Currencies.name(d.base))").font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                HStack(spacing: DS.s12) {
                    Image(systemName: store.ratesFailed ? "exclamationmark.arrow.triangle.2.circlepath" : "arrow.triangle.2.circlepath")
                        .font(.system(.subheadline, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: DS.iconML, height: DS.iconML)
                        .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(store.ratesFailed ? Palette.coral : Palette.cyan))
                        .symbolEffect(.rotate, isActive: store.isRefreshingRates)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(String(localized: "Курсы обновлены")).font(.body.weight(.semibold))
                        Text(d.rates.updatedAt.map { DayFormat.relative($0) } ?? String(localized: "используются примерные курсы"))
                            .font(.caption).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Button { Task { await store.refreshRates(force: true) } } label: {
                        Text(String(localized: "Обновить")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
                            .background(Capsule().fill(Palette.ink.opacity(0.08)))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(store.isRefreshingRates)
                }
            } footer: {
                Text(String(localized: "Смена основной валюты ничего не пересчитывает в записях: каждая операция хранит свою валюту, меняются только итоги.") + " " + String(localized: "Все суммы в отчётах пересчитываются в основную валюту. Курсы — Европейский центральный банк, обновляются раз в день."))
            }
            .listRowBackground(Rectangle().fill(.surface))

            if store.ratesFailed {
                Section {
                    ErrorNote(title: String(localized: "Курсы не обновились"),
                              text: String(localized: "Нет связи с сервисом курсов. Пока считаем по последним сохранённым.")) {
                        Task { await store.refreshRates(force: true) }
                    }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
            }

            Section(String(localized: "Курсы к \(d.base)")) {
                if store.isRefreshingRates && d.rates.updatedAt == nil {
                    SkeletonRows(count: 5).padding(.vertical, DS.s8)
                } else if query.isEmpty {
                    ForEach(favourites.filter { $0 != d.base }, id: \.self) { c in rateRow(d, c) }
                    ForEach(0..<5, id: \.self) { r in
                        let list = Currencies.all.filter { $0 != d.base && !favourites.contains($0) && Currencies.region($0) == r }
                        if !list.isEmpty {
                            DisclosureGroup {
                                ForEach(list, id: \.self) { c in rateRow(d, c) }
                            } label: {
                                HStack(spacing: DS.s12) {
                                    // Папка из флагов региона (у крипты — логотипы монет): сразу понятно, что внутри.
                                    CurrencyFolderIcon(codes: [["EUR", "GBP", "CHF", "PLN"], ["USD", "CAD", "BRL", "MXN"], ["JPY", "CNY", "KRW", "AUD"], ["AED", "SAR", "ZAR", "EGP"], ["BTC", "ETH", "USDT", "XAU"]][r],
                                                       tint: [Palette.blue, Palette.coral, Palette.violet, Palette.amber, Palette.lime][r])
                                    VStack(alignment: .leading, spacing: DS.s2) {
                                        Text(Currencies.regionTitle(r)).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                                        HStack(spacing: DS.s4) {
                                            ForEach(Array(list.prefix(5)), id: \.self) { CurrencyBadge(code: $0, size: 15) }
                                            Text(verbatim: "· \(list.count)").font(.caption).foregroundStyle(Palette.muted)
                                        }
                                    }
                                }
                            }
                            .tint(Palette.muted)
                        }
                    }
                } else {
                    ForEach(Currencies.all.filter { Currencies.matches($0, query) }, id: \.self) { c in rateRow(d, c) }
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .themedList(Palette.cyan)
        .sheet(isPresented: $choosingBase) {
            CurrencyChooser(selection: Binding(get: { store.data.base }, set: { v in store.updateSettings { $0.baseCurrency = v } }))
                .presentationDetents([.large])
                .themedSheet(Palette.cyan)
        }
        .navigationTitle(String(localized: "Валюта"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: String(localized: "Поиск валюты"))
        .alert(String(localized: "Свой символ"), isPresented: Binding(get: { symbolFor != nil }, set: { if !$0 { symbolFor = nil } })) {
            TextField(String(localized: "Например, лей"), text: $symbolText)
            Button(String(localized: "Сохранить")) { if let c = symbolFor { Money.setSymbol(symbolText.trimmingCharacters(in: .whitespaces), for: c) }; symbolFor = nil }
            Button(String(localized: "Сбросить"), role: .destructive) { if let c = symbolFor { Money.setSymbol(nil, for: c) }; symbolFor = nil }
        } message: { Text(String(localized: "Как показывать \(symbolFor ?? "") в суммах.")) }
        .onAppear {
            from = d.base
            to = d.accounts.map(\.currency).first { $0 != d.base } ?? (d.base == "EUR" ? "USD" : "EUR")
        }
        // Новая основная валюта сразу встаёт в верх конвертера; если она была внизу — нижнюю меняем на прежнюю.
        .onChange(of: d.base) { old, new in
            withAnimation(.snappy) {
                if to == new { to = old }
                from = new
            }
        }
    }

    @ViewBuilder private func picker(_ b: Binding<String>) -> some View {
        let fav = store.settings.favoriteCurrencies
        Picker(String(localized: "Валюта"), selection: b) {
            ForEach(fav, id: \.self) { c in Text("♥ \(c) · \(Currencies.name(c))").tag(c) }
            ForEach(Currencies.all.filter { !fav.contains($0) }, id: \.self) { c in Text("\(Currencies.flag(c)) \(c) · \(Currencies.name(c))").tag(c) }
        }
        Divider()
        ForEach([from, to].uniqued(), id: \.self) { c in
            Button { toggleFavorite(c) } label: {
                Label(fav.contains(c) ? String(localized: "Убрать \(c) из избранного") : String(localized: "\(c) в избранное"), systemImage: fav.contains(c) ? "heart.slash" : "heart")
            }
        }
    }

    private func toggleFavorite(_ c: String) {
        store.updateSettings { s in
            if let i = s.favoriteCurrencies.firstIndex(of: c) { s.favoriteCurrencies.remove(at: i) } else { s.favoriteCurrencies.append(c) }
        }
    }

    /// Конвертер: одна карточка «отдаю / получаю», кнопка обмена на стыке, быстрые суммы и избранные валюты.
    private func converter(_ d: AppData) -> some View {
        let result = d.convert(amount ?? 0, from: from, to: to)
        let rate = d.convert(1, from: from, to: to)
        let back = d.convert(1, from: to, to: from)
        let quickTo = Array((d.settings.favoriteCurrencies + d.accounts.map(\.currency) + ["EUR", "USD", "GBP"]).uniqued().filter { $0 != from }.prefix(6))
        return VStack(spacing: DS.s12) {
            VStack(spacing: 0) {
                // Отдаю
                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text(String(localized: "Отдаю")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                        Spacer()
                        Menu { picker($from) } label: { currencyChip(from) }
                    }
                    AmountField(placeholder: "0", value: $amount, currency: from)
                        .font(.system(size: DS.fixed(40), weight: .bold, design: .rounded))
                }
                .padding(DS.s16)
                ZStack {
                    Rectangle().fill(Palette.ink.opacity(0.08)).frame(height: 1)
                    Button {
                        withAnimation(.spring(duration: 0.4, bounce: 0.3)) { swap(&from, &to); swapTurns += 1 }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down").font(.headline.weight(.bold)).foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Circle().fill(LinearGradient(colors: [Palette.cyan, Palette.blue], startPoint: .top, endPoint: .bottom)))
                            .shadow(color: Palette.cyan.opacity(0.4), radius: 8, y: 3)
                            .rotationEffect(.degrees(Double(swapTurns) * 180))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(Text(String(localized: "Поменять местами")))
                }
                .frame(height: 44)
                // Получаю
                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text(String(localized: "Получаю")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                        Spacer()
                        Menu { picker($to) } label: { currencyChip(to) }
                    }
                    Text(Money.format(result, to))
                        .font(.system(size: DS.fixed(40), weight: .bold, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Palette.cyan.mix(with: .white, by: 0.25))
                        .lineLimit(1).minimumScaleFactor(0.5)
                        .contentTransition(.numericText(value: result))
                        .animation(.snappy, value: result)
                    HStack(spacing: DS.s6) {
                        Text(verbatim: "1 \(from) = \(Self.rateText(rate)) \(to)")
                        Text(verbatim: "·").foregroundStyle(Palette.faint)
                        Text(verbatim: "1 \(to) = \(Self.rateText(back)) \(from)")
                    }
                    .font(.caption.weight(.medium).monospacedDigit()).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
                }
                .padding(DS.s16)
            }
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                .fill(SurfaceGradient(colors: [Palette.cyan.opacity(0.16)], startPoint: .bottom, endPoint: .top)))
            .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Palette.cyan.opacity(0.22)))
            // Быстрые суммы
            HStack(spacing: DS.s8) {
                ForEach([10.0, 50, 100, 500, 1000], id: \.self) { v in
                    let on = amount == v
                    Button { withAnimation(.snappy) { amount = v } } label: {
                        Text(verbatim: v >= 1000 ? "1K" : String(Int(v)))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(on ? Palette.onInk : Palette.ink)
                            .frame(maxWidth: .infinity).frame(height: 36)
                            .background(Capsule().fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.08))))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            // Куда перевести — одним касанием
            ScrollView(.horizontal) {
                HStack(spacing: DS.s8) {
                    ForEach(quickTo, id: \.self) { c in
                        let on = c == to
                        Button { withAnimation(.snappy) { to = c } } label: {
                            HStack(spacing: DS.s6) {
                                CurrencyBadge(code: c, size: 18)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(c).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                                    Text(Money.short(d.convert(amount ?? 0, from: from, to: c), c)).font(.caption2.monospacedDigit()).foregroundStyle(Palette.muted)
                                        .moneyPrivacy(store.hide)
                                }
                            }
                            .padding(.horizontal, DS.s12).frame(height: 44)
                            .background(Capsule().fill(on ? Palette.cyan.opacity(0.22) : Palette.ink.opacity(0.06)))
                            .overlay(Capsule().strokeBorder(on ? Palette.cyan.opacity(0.5) : .clear))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .sensoryFeedback(.selection, trigger: swapTurns)
    }

    private func currencyChip(_ c: String) -> some View {
        HStack(spacing: DS.s6) {
            CurrencyBadge(code: c, size: 20)
            Text(c).font(.headline)
            Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, DS.s14).frame(height: 40)
        .background(Capsule().fill(Palette.ink.opacity(0.08)))
    }

    /// Число курса: крупные — без копеек, средние — два знака, мелкие — четыре; разделитель по языку.
    static func rateText(_ v: Double) -> String {
        let s = String(format: v >= 100 ? "%.0f" : (v >= 1 ? "%.2f" : "%.4f"), v)
        return s.replacingOccurrences(of: ".", with: AppLocale.decimalSeparator)
    }

    private func rateRow(_ d: AppData, _ c: String) -> some View {
        HStack(spacing: DS.s12) {
            CurrencyBadge(code: c, size: 26)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(c).font(.body.weight(.semibold))
                Text(Currencies.name(c)).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.85)
            }
            Spacer(minLength: DS.s8)
            // Курс — ровной колонкой справа: крупно число, под ним мелко, за что оно.
            let r = d.convert(1, from: d.base, to: c)
            let inverse = r < 0.01
            let v = inverse ? d.convert(1, from: c, to: d.base) : r
            VStack(alignment: .trailing, spacing: 1) {
                Text(Self.rateText(v)).font(.system(.body, design: .rounded).weight(.semibold).monospacedDigit()).foregroundStyle(Palette.ink)
                Text(inverse ? "\(d.base) · 1 \(c)" : "\(c) · 1 \(d.base)").font(.caption2.monospacedDigit()).foregroundStyle(Palette.muted)
            }
            .lineLimit(1)
            .layoutPriority(1)
            Button { toggleFavorite(c) } label: {
                Image(systemName: store.settings.favoriteCurrencies.contains(c) ? "heart.fill" : "heart").foregroundStyle(Palette.ink)
            }
            .buttonStyle(.plain)
        }
        .contentShape(Rectangle())
        .contextMenu {
            Button { symbolText = Money.customSymbols[c] ?? ""; symbolFor = c } label: { Label(String(localized: "Свой символ"), systemImage: "character.cursor.ibeam") }
        }
    }
}

// MARK: - Редактор шаблона

/// Новый шаблон с нуля: крупная сумма и знак категории сверху, ниже название, категория и счёт.
struct TemplateEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let original: TxnTemplate?
    @State private var t: TxnTemplate
    @State private var amountPad = false
    @State private var picking = false

    init(template: TxnTemplate?, base: String) {
        original = template
        _t = State(initialValue: template ?? TxnTemplate(name: "", kind: .expense, amount: 0, currency: base))
    }

    var body: some View {
        let d = store.data
        let c = d.category(t.categoryID)
        let tint = Color(hex: c?.colorHex ?? (t.kind == .income ? 0x34D399 : 0x8B5CF6))
        NavigationStack {
            SpendForm(tint: tint) {
                Section {
                    VStack(spacing: DS.s12) {
                        CategoryIcon(symbol: c?.symbol ?? t.kind.symbol, color: tint, size: 84)
                            .background(Circle().fill(tint.opacity(0.35)).blur(radius: 22).scaleEffect(1.15))
                            .padding(.top, DS.s24)
                        Button { amountPad = true } label: {
                            if t.amount > 0 {
                                Text(Money.signed(t.amount, t.currency, kind: t.kind))
                                    .font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).monospacedDigit()
                                    .foregroundStyle(Palette.ink).contentTransition(.numericText(value: t.amount))
                                    .lineLimit(1).minimumScaleFactor(0.5)
                            } else {
                                Label(String(localized: "Указать сумму"), systemImage: "plus")
                                    .font(.headline).foregroundStyle(Palette.ink)
                                    .padding(.horizontal, DS.s16).frame(height: 40).glass(Capsule())
                            }
                        }
                        .buttonStyle(PressStyle())
                    }
                    .frame(maxWidth: .infinity).padding(.bottom, DS.s4)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    .animation(.snappy, value: t.amount)
                }
                Section {
                    Segments(selection: $t.kind.animation(.snappy), items: [(TxKind.expense, TxKind.expense.title), (TxKind.income, TxKind.income.title)])
                        .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                }
                Section {
                    IconField(symbol: "bookmark.fill") { TextField(String(localized: "Название, например «Кофе»"), text: $t.name) }
                    Button { picking = true } label: {
                        IconField(symbol: "square.grid.2x2.fill") {
                            Text(String(localized: "Категория")).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(c?.name ?? String(localized: "Не выбрана")).foregroundStyle(Palette.muted).lineLimit(1)
                            Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint)
                        }
                    }
                    IconField(symbol: "creditcard.fill") {
                        Text(String(localized: "Счёт")).lineLimit(1)
                        Spacer(minLength: DS.s8)
                        Picker("", selection: $t.accountID) {
                            Text(String(localized: "Основной")).tag(UUID?.none)
                            ForEach(d.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(Optional(a.id)) }
                        }
                        .labelsHidden().pickerValueOnly().fixedSize()
                    }
                    IconField(symbol: "text.alignleft") { TextField(String(localized: "Заметка (необязательно)"), text: $t.note) }
                }
            }
            .navigationTitle(original == nil ? String(localized: "Новый шаблон") : String(localized: "Шаблон"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }
                        .disabled(t.amount <= 0 || (t.name.trimmingCharacters(in: .whitespaces).isEmpty && c == nil))
                }
            }
            .onChange(of: t.kind) { _, k in if let c, c.kind != k { t.categoryID = nil } }
            .sheet(isPresented: $amountPad) {
                SubAmountPad(amount: $t.amount, currency: $t.currency, rate: 0)
                    .environment(store)
                    .presentationDetents([.height(600), .large])
                    .themedSheet(tint)
            }
            .sheet(isPresented: $picking) { CategoryPickerSheet(kind: t.kind, selection: $t.categoryID).environment(store) }
        }
        .presentationDetents([.large])
    }

    private func save() {
        var x = t
        x.name = x.name.trimmingCharacters(in: .whitespaces)
        if x.name.isEmpty { x.name = store.data.category(x.categoryID)?.name ?? x.kind.title }
        store.change { d in
            if let i = d.templates.firstIndex(where: { $0.id == x.id }) { d.templates[i] = x } else { d.templates.append(x) }
        }
        store.show(original == nil ? String(localized: "Шаблон сохранён") : String(localized: "Шаблон обновлён"))
        dismiss()
    }
}
