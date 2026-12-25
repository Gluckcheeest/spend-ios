import SwiftUI
import TipKit

/// Все операции: список, плитки или календарь.
struct TransactionsView: View {
    @Environment(SpendStore.self) private var store
    @AppStorage("txnMode") private var mode: Mode = .list
    @State private var month = Date()
    @State private var kindFilter: TxKind?
    @State private var categoryFilter: String?
    @State private var accountFilter: UUID?
    @State private var tagFilter: String?
    @State private var query = ""
    @State private var selectedDay: Date?
    @State private var editing: Txn?

    enum Mode: String, CaseIterable {
        case list, grid, calendar
        var symbol: String {
            switch self {
            case .list: return "list.bullet"
            case .grid: return "square.grid.2x2"
            case .calendar: return "calendar"
            }
        }
        var title: String {
            switch self {
            case .list: return String(localized: "Список")
            case .grid: return String(localized: "Плитки")
            case .calendar: return String(localized: "Календарь")
            }
        }
    }

    private var interval: DateInterval { Period.month.interval(containing: month) }

    private func filtered(_ d: AppData) -> [Txn] {
        let rawQ = query.lowercased().trimmingCharacters(in: .whitespaces)
        let smart = SmartQuery.parse(rawQ)
        var q = rawQ
        if case .text = smart {} else { q = "" }
        return d.items(in: interval).filter { smart.match($0, d) ?? true }.filter { t in
            (kindFilter == nil || t.kind == kindFilter)
                && (categoryFilter == nil || t.categoryID == categoryFilter || d.topCategory(t.categoryID)?.id == categoryFilter)
                && (accountFilter == nil || t.accountID == accountFilter || t.toAccountID == accountFilter)
                && (tagFilter == nil || t.tags.contains(tagFilter ?? ""))
                && (q.isEmpty || d.title(of: t).lowercased().contains(q) || t.note.lowercased().contains(q) || t.merchant.lowercased().contains(q)
                    || t.tags.contains { $0.lowercased().contains(q) } || (d.category(t.categoryID)?.name.lowercased().contains(q) ?? false)
                    || (d.account(t.accountID)?.name.lowercased().contains(q) ?? false)
                    || String(format: "%.2f", t.amount).replacingOccurrences(of: ".", with: ",").hasPrefix(q.replacingOccurrences(of: ".", with: ","))
                    || String(format: "%.0f", t.amount) == q)
        }
    }

    private var hasFilter: Bool { kindFilter != nil || categoryFilter != nil || accountFilter != nil || tagFilter != nil }

    var body: some View {
        let d = store.data
        let list = filtered(d)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                header(d, list)
                if !list.isEmpty { TipView(RowActionsTip()).tipBackground(Palette.card) }
                switch mode {
                case .list: listView(d, list)
                case .grid: gridView(d, list)
                case .calendar: calendarView(d, list)
                }
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s32)
            .animation(.snappy(duration: 0.3), value: list.map(\.id))
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop(Palette.blue)
        .scrollDismissesKeyboard(.interactively)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .automatic), prompt: String(localized: "Сумма, магазин, категория, тег"))
        .searchSuggestions {
            if query.isEmpty {
                ForEach(SmartQuery.examples, id: \.self) { e in Label(e, systemImage: "sparkle.magnifyingglass").searchCompletion(e) }
            }
            if query.count < 2 {
                let names = Array((d.txns.suffix(300).map(\.merchant).filter { !$0.isEmpty } + d.categories.filter { $0.parentID == nil }.map(\.name)).uniqued().prefix(8))
                ForEach(names, id: \.self) { n in Label(n, systemImage: "magnifyingglass").searchCompletion(n) }
            }
        }
        .navigationTitle(String(localized: "Операции"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Picker(String(localized: "Вид"), selection: $mode) {
                        ForEach(Mode.allCases, id: \.self) { m in Label(m.title, systemImage: m.symbol).tag(m) }
                    }
                } label: { Image(systemName: mode.symbol).accessibilityLabel(Text("Вид")) }
                filterMenu(d)
            }
        }
        .sheet(item: $editing) { t in
            EntrySheet(config: EntryConfig(existing: t)).environment(store)
        }
        .haptic(.selection, trigger: month)
    }

    // MARK: Шапка месяца

    private func header(_ d: AppData, _ list: [Txn]) -> some View {
        let spent = list.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        let got = list.filter { $0.kind == .income }.reduce(0) { $0 + d.baseAmount($1) }
        return HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(DayFormat.month(month)).font(.system(.title, design: .rounded, weight: .bold))
                // Одна строка текста: на крупном шрифте переносится по словам, а не обрезает суммы.
                (Text(Money.format(spent, d.base)).foregroundStyle(Palette.ink)
                 + Text(" " + String(localized: "потрачено ·") + " ").foregroundStyle(Palette.muted)
                 + Text(Money.format(got, d.base)).foregroundStyle(Palette.income)
                 + Text(" " + String(localized: "получено")).foregroundStyle(Palette.muted))
                .font(.footnote.weight(.semibold))
                .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                .moneyPrivacy(store.hide)
                if hasFilter {
                    Button(String(localized: "Сбросить фильтры")) {
                        kindFilter = nil; categoryFilter = nil; accountFilter = nil; tagFilter = nil
                    }
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                }
            }
            Spacer()
            HStack(spacing: DS.s8) {
                GlassButton(symbol: "chevron.left", size: 40) { withAnimation { month = Period.month.shift(month, by: -1); selectedDay = nil } }
                GlassButton(symbol: "chevron.right", size: 40) { withAnimation { month = Period.month.shift(month, by: 1); selectedDay = nil } }
            }
        }
        .padding(.top, DS.s8)
    }

    private func filterMenu(_ d: AppData) -> some View {
        Menu {
            Picker(String(localized: "Тип"), selection: $kindFilter) {
                Label(String(localized: "Все операции"), systemImage: "square.grid.3x3").tag(TxKind?.none)
                ForEach(TxKind.allCases) { k in Label(k.title, systemImage: k.symbol).tag(TxKind?.some(k)) }
            }
            Menu {
                Picker(String(localized: "Категория"), selection: $categoryFilter) {
                    Label(String(localized: "Все"), systemImage: "square.grid.2x2").tag(String?.none)
                    ForEach(d.categories.filter { $0.parentID == nil }.sorted { ($0.kind.rawValue, $0.order) < ($1.kind.rawValue, $1.order) }) { c in
                        SymbolLabel(c.name, c.symbol).tag(String?.some(c.id))
                    }
                }
            } label: { Label(String(localized: "Категории"), systemImage: "square.grid.2x2") }
            Menu {
                Picker(String(localized: "Счёт"), selection: $accountFilter) {
                    Label(String(localized: "Все"), systemImage: "rectangle.stack.fill").tag(UUID?.none)
                    ForEach(d.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(UUID?.some(a.id)) }
                }
            } label: { Label(String(localized: "Счета"), systemImage: "building.columns") }
            let tags = Array(Set(d.txns.flatMap(\.tags))).sorted()
            if !tags.isEmpty {
                Menu {
                    Picker(String(localized: "Тег"), selection: $tagFilter) {
                        Label(String(localized: "Все"), systemImage: "tag").tag(String?.none)
                        ForEach(tags, id: \.self) { t in Label(t, systemImage: "number").tag(String?.some(t)) }
                    }
                } label: { Label(String(localized: "Теги"), systemImage: "tag") }
            }
        } label: {
            Image(systemName: hasFilter ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
        }
    }

    // MARK: Список

    @ViewBuilder
    private func listView(_ d: AppData, _ list: [Txn]) -> some View {
        if list.isEmpty {
            EmptyState(symbol: "tray", title: String(localized: "Нет операций"), subtitle: hasFilter || !query.isEmpty ? String(localized: "Попробуйте изменить фильтр.") : String(localized: "За этот месяц пока ничего не записано."))
        } else {
            let flat = true
            ForEach(DayGroup.make(list)) { g in
                VStack(alignment: .leading, spacing: flat ? DS.s16 : DS.s12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(DayFormat.label(g.day)).font(flat ? .system(.title3, design: .serif).weight(.semibold) : .subheadline.weight(.semibold))
                        Spacer()
                        let sum = g.items.reduce(0.0) { acc, t in
                            t.kind == .expense ? acc - d.baseAmount(t) : t.kind == .income ? acc + d.baseAmount(t) : acc
                        }
                        Text((sum > 0 ? "+" : "") + Money.format(sum, d.base))
                            .font(.subheadline).foregroundStyle(sum > 0 ? Palette.income : Palette.muted)
                            .moneyPrivacy(store.hide)
                    }
                    ForEach(g.items) { t in
                        NavigationLink(value: t.id) { TxnRow(txn: t) }
                            .buttonStyle(.plain)
                            .contextMenu { rowMenu(t) }
                            .swipeDelete { store.delete(t) }
                            .transition(.asymmetric(insertion: .flyIn, removal: .opacity))
                    }
                }
                .modifier(DayContainer(flat: flat))
                .edgeSoftening()
            }
        }
    }

    @ViewBuilder
    private func rowMenu(_ t: Txn) -> some View {
        Button { editing = t } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
        Button { store.duplicate(t) } label: { Label(String(localized: "Повторить сегодня"), systemImage: "plus.square.on.square") }
        Button(role: .destructive) { store.delete(t) } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
    }

    // MARK: Плитки

    @ViewBuilder
    private func gridView(_ d: AppData, _ list: [Txn]) -> some View {
        if list.isEmpty {
            EmptyState(symbol: "square.grid.2x2", title: String(localized: "Нет операций"), subtitle: String(localized: "За этот месяц пока ничего не записано."))
        } else {
            ForEach(DayGroup.make(list)) { g in
                VStack(alignment: .leading, spacing: DS.s10) {
                    Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s10), count: 3), spacing: DS.s10) {
                        ForEach(g.items) { t in
                            NavigationLink(value: t.id) { tile(d, t) }
                                .buttonStyle(PressStyle())
                                .contextMenu { rowMenu(t) }
                        }
                    }
                }
            }
        }
    }

    private func tile(_ d: AppData, _ t: Txn) -> some View {
        let c = Color(hex: d.color(of: t))
        return VStack(spacing: DS.s8) {
            CategoryIcon(symbol: d.symbol(of: t), color: c, size: 46, badge: t.source.isAutomatic ? t.source.symbol : nil)
            Text(Money.signed(t.amount, t.currency, kind: t.kind))
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(t.kind == .income ? Palette.income : Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
            Text(d.title(of: t)).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
            if !t.tags.isEmpty { Circle().fill(Palette.blue).frame(width: 5, height: 5) }
        }
        .padding(.vertical, DS.s14).padding(.horizontal, DS.s6)
        .frame(maxWidth: .infinity, minHeight: 130)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(c.opacity(0.13)))
    }

    // MARK: Календарь

    @ViewBuilder
    private func calendarView(_ d: AppData, _ list: [Txn]) -> some View {
        let cal = Cal.current
        let daily = Dictionary(grouping: list.filter { $0.kind == .expense }) { cal.startOfDay(for: $0.date) }
        let sums = daily.mapValues { $0.reduce(0) { $0 + d.baseAmount($1) } }
        let maxSum = sums.values.max() ?? 1
        let days = monthDays()

        VStack(spacing: DS.s8) {
            HStack {
                ForEach([String(localized: "Пн"), String(localized: "Вт"), String(localized: "Ср"), String(localized: "Чт"), String(localized: "Пт"), String(localized: "Сб"), String(localized: "Вс")], id: \.self) { w in
                    Text(w).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s6), count: 7), spacing: DS.s6) {
                ForEach(days.indices, id: \.self) { i in
                    if let day = days[i] {
                        let sum = sums[day] ?? 0
                        let items = daily[day] ?? []
                        Button { withAnimation(.snappy) { selectedDay = selectedDay == day ? nil : day } } label: {
                            VStack(alignment: .leading, spacing: DS.s4) {
                                Text("\(cal.component(.day, from: day))")
                                    .font(.system(.subheadline, design: .rounded).weight(cal.isDateInToday(day) ? .bold : .medium))
                                    .foregroundStyle(cal.isDateInToday(day) ? Palette.accent : Palette.ink)
                                Spacer(minLength: 0)
                                if sum > 0 {
                                    Text(Money.short(sum, d.base))
                                        .font(.caption2.weight(.bold)).monospacedDigit().dynamicTypeSize(...DynamicTypeSize.large)
                                        .foregroundStyle(Palette.ink.opacity(0.85)).lineLimit(1).minimumScaleFactor(0.6)
                                        .moneyPrivacy(store.hide)
                                }
                            }
                            .padding(DS.s6)
                            .frame(maxWidth: .infinity, minHeight: 58, alignment: .topLeading)
                            .background(
                                RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                                    .fill(sum > 0 ? Palette.coral.opacity(0.15 + 0.5 * sum / maxSum) : Palette.ink.opacity(0.05))
                            )
                            .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(selectedDay == day ? Color.white : .clear, lineWidth: 1.5))
                        }
                        .buttonStyle(PressStyle())
                    } else {
                        Color.clear.frame(minHeight: 58)
                    }
                }
            }
        }

        insightsStrip(d)

        if let day = selectedDay {
            let items = list.filter { cal.isDate($0.date, inSameDayAs: day) }.sorted { $0.date > $1.date }
            VStack(alignment: .leading, spacing: DS.s12) {
                Text(DayFormat.label(day)).font(.subheadline.weight(.semibold))
                if items.isEmpty {
                    Text(String(localized: "Тихий день — ни одной траты 🌿")).font(.subheadline).foregroundStyle(Palette.muted)
                }
                ForEach(items) { t in NavigationLink(value: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
            }
            .card()
        } else {
            topCategories(d)
            Text(String(localized: "Нажмите на день, чтобы увидеть операции")).font(.caption).foregroundStyle(Palette.muted)
        }
    }

    private func monthDays() -> [Date?] {
        let cal = Cal.current
        let start = interval.start
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        let weekday = cal.component(.weekday, from: start) // 1 = вс
        let lead = (weekday + 5) % 7
        var out: [Date?] = Array(repeating: nil, count: lead)
        for i in 0..<count { out.append(cal.date(byAdding: .day, value: i, to: start)) }
        return out
    }

    private func insightsStrip(_ d: AppData) -> some View {
        let s = d.insights(for: month)
        return ScrollView(.horizontal) {
            HStack(spacing: DS.s10) {
                if let m = s.maxDay {
                    insight(String(localized: "Самый дорогой день"), Money.format(m.sum, d.base), DayFormat.chip(m.day), "flame.fill", Palette.amber)
                }
                if let w = s.maxWeek {
                    insight(String(localized: "Самая дорогая неделя"), Money.format(w.sum, d.base), DayFormat.dayMonth(w.start), "calendar", Palette.coral)
                }
                insight(String(localized: "Средний день"), Money.format(s.averageDay, d.base), nil, "chart.bar.fill", Palette.blue)
                insight(String(localized: "Тихие дни"), "\(s.quietDays)", String(localized: "из \(s.daysCounted) дн."), "leaf.fill", Palette.accent)
            }
        }
        .scrollIndicators(.hidden)
    }

    private func insight(_ title: String, _ value: String, _ sub: String?, _ symbol: String, _ tint: Color) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: symbol).font(.system(.title3, weight: .semibold)).foregroundStyle(tint)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(title).font(.caption).foregroundStyle(Palette.muted)
                HStack(alignment: .firstTextBaseline, spacing: DS.s6) {
                    Text(value).font(.system(.headline, design: .rounded)).moneyPrivacy(store.hide)
                    if let sub { Text(sub).font(.caption).foregroundStyle(Palette.muted) }
                }
            }
        }
        .padding(.horizontal, DS.s16).padding(.vertical, DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.card))
    }

    private func topCategories(_ d: AppData) -> some View {
        let top = d.byCategory(in: interval).prefix(5)
        return VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "ЛУЧШИЕ КАТЕГОРИИ")).font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
            ForEach(Array(top)) { item in
                HStack(spacing: DS.s12) {
                    CategoryIcon(symbol: item.category.symbol, color: Color(hex: item.category.colorHex), size: DS.iconML)
                    Text(item.category.name)
                    Spacer()
                    Text(Money.format(item.sum, d.base)).font(.system(.body, design: .rounded).weight(.semibold)).moneyPrivacy(store.hide)
                }
            }
        }
        .card()
    }
}



/// Группа дня: карточкой (вариант A) или прямо на фоне с тонкой чертой (вариант B).
private struct DayContainer: ViewModifier {
    var flat: Bool
    func body(content: Content) -> some View {
        if flat {
            content
                .padding(.vertical, DS.s12)
                .overlay(alignment: .top) { Rectangle().fill(Palette.ink.opacity(0.1)).frame(height: 1) }
        } else {
            content.card(padding: DS.s16, radius: DS.r2XL)
        }
    }
}
