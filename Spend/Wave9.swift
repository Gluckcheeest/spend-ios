import SwiftUI
import UIKit

// MARK: - Теги

extension AppData {
    func tagColor(_ tag: String) -> UInt32 {
        if let c = settings.tagColors[tag] { return c }
        let sw = Palette.swatches
        return sw[abs(tag.hashValue) % sw.count]
    }
    var allTags: [String] { Array(Set(txns.flatMap(\.tags))).sorted() }
}

struct TagsView: View {
    @Environment(SpendStore.self) private var store
    @AppStorage("tagsGrid") private var grid = true
    @State private var debugOpen = false

    var body: some View {
        let d = store.data
        let year = Cal.current.dateInterval(of: .year, for: Date()) ?? d.thisMonth
        let stats: [(String, Int, Double)] = d.allTags.map { tag in
            let all = d.items(in: year).filter { $0.tags.contains(tag) }
            let exp = all.filter { $0.kind == .expense }
            // Тег только на доходах (например, «бизнес») — показываем доход.
            let list = exp.isEmpty ? all.filter { $0.kind == .income } : exp
            return (tag, all.count, list.reduce(0) { $0 + d.baseAmount($1) })
        }.sorted { $0.2 > $1.2 }
        ScrollView {
            if stats.isEmpty {
                EmptyState(symbol: "tag.fill", title: String(localized: "Тегов пока нет"),
                           subtitle: String(localized: "Добавляйте теги на экране ввода — например #отпуск или #ремонт. Здесь появится, сколько ушло на каждый."))
                    .padding(.top, DS.s40)
            } else if grid {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                    ForEach(stats, id: \.0) { s in
                        NavigationLink { TagDetailView(tag: s.0) } label: {
                            VStack(alignment: .leading, spacing: DS.s8) {
                                Circle().fill(Color(hex: d.tagColor(s.0))).frame(width: 14, height: 14)
                                Text("#\(s.0)").font(.headline).foregroundStyle(Palette.ink).lineLimit(1)
                                Text(Money.short(s.2, d.base)).font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                                Text(String(localized: "\(s.1) операций за год")).font(.caption).foregroundStyle(Palette.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(DS.s16)
                            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Color(hex: d.tagColor(s.0)).opacity(0.12)))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(DS.s16)
            } else {
                VStack(spacing: 0) {
                    ForEach(stats, id: \.0) { s in
                        NavigationLink { TagDetailView(tag: s.0) } label: {
                            HStack {
                                Circle().fill(Color(hex: d.tagColor(s.0))).frame(width: 10, height: 10)
                                Text("#\(s.0)").foregroundStyle(Palette.ink)
                                Spacer()
                                Text("\(s.1)").foregroundStyle(Palette.muted)
                                Text(Money.short(s.2, d.base)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                            }
                            .padding(.vertical, DS.s14)
                        }
                        Divider().opacity(0.3)
                    }
                }
                .card()
                .padding(DS.s16)
            }
        }
        .navigationTitle(String(localized: "Теги"))
        .navigationDestination(isPresented: $debugOpen) { TagDetailView(tag: DebugFlags.value("-open") ?? "") }
        .task {
            // Второй переход сразу вместе с первым SwiftUI иногда теряет — открываем после анимации.
            guard DebugFlags.value("-open") != nil, !debugOpen else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation { debugOpen = true }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { grid.toggle() } label: { Image(systemName: grid ? "list.bullet" : "square.grid.2x2").accessibilityLabel(Text("Вид")) }
            }
        }
    }
}

struct TagDetailView: View {
    @Environment(SpendStore.self) private var store
    let tag: String
    @State private var detail: Txn?

    var body: some View {
        let d = store.data
        let list = d.txns.filter { $0.tags.contains(tag) }.sorted { $0.date > $1.date }
        let yearAgo = Cal.current.date(byAdding: .year, value: -1, to: Date()) ?? Date()
        let recent = list.filter { $0.date >= yearAgo }
        let lastYear = recent.contains { $0.kind == .expense } ? recent.filter { $0.kind == .expense } : recent.filter { $0.kind == .income }
        let total = lastYear.reduce(0) { $0 + d.baseAmount($1) }
        let color = d.tagColor(tag)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(String(localized: "За последний год")).font(.subheadline).foregroundStyle(Palette.muted)
                    BigAmount(value: total, currency: d.base, size: 40).moneyPrivacy(store.hide)
                    Text(String(localized: "\(lastYear.count) операций · в среднем \(Money.short(lastYear.isEmpty ? 0 : total / Double(lastYear.count), d.base))"))
                        .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()
                TagProjectCard(tag: tag)
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Цвет тега")).font(.subheadline.weight(.semibold))
                    SwatchRow(hex: Binding(get: { color }, set: { v in store.updateSettings { $0.tagColors[tag] = v } }))
                }
                .card()
                VStack(spacing: 0) {
                    ForEach(list.prefix(100)) { t in
                        Button { detail = t } label: { TxnRow(txn: t) }.buttonStyle(.plain)
                    }
                }
                .card(padding: 10)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle("#\(tag)")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $detail) { t in NavigationStack { TransactionDetailView(id: t.id) }.environment(store) }
    }
}

// MARK: - Экран счёта

struct AccountDetailView: View {
    @Environment(SpendStore.self) private var store
    let accountID: UUID
    @State private var period = 1
    @State private var editing = false
    @State private var detail: Txn?

    var body: some View {
        let d = store.data
        if let a = d.account(accountID) {
            let cal = Cal.current
            let start: Date? = [nil, d.thisMonth.start, cal.date(byAdding: .month, value: -3, to: Date()), cal.date(byAdding: .year, value: -1, to: Date()), nil][period]
            let list = d.txns.filter { ($0.accountID == a.id || $0.toAccountID == a.id) && (period == 0 ? true : period == 4 ? true : $0.date >= (start ?? .distantPast)) }
                .sorted { $0.date > $1.date }
            let shown = period == 0 ? Array(list.prefix(20)) : list
            let bal = d.balance(of: a)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s14) {
                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                            .fill(LinearGradient(colors: [Color(hex: a.colorHex), Color(hex: a.colorHex).opacity(0.45)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        VStack(alignment: .leading, spacing: DS.s6) {
                            HStack {
                                Text(a.name).font(.headline)
                                Spacer()
                                Text(CardSystem.label(a.cardSystem)).font(.system(.subheadline, weight: .heavy))
                            }
                            Spacer()
                            Text(Money.format(bal, a.currency)).font(.system(.largeTitle, design: Prefs.fontDesign, weight: .bold)).moneyPrivacy(store.hide)
                            HStack {
                                if a.currency != d.base { Text("≈ " + Money.short(d.convert(bal, from: a.currency, to: d.base), d.base)).moneyPrivacy(store.hide) }
                                Spacer()
                                if let l4 = a.last4 { Text("•••• \(l4)").font(.system(.subheadline, design: .monospaced)) }
                            }
                            .font(.subheadline)
                        }
                        .foregroundStyle(.white)
                        .padding(DS.s20)
                    }
                    .frame(height: 190)
                    if let note = a.note, !note.isEmpty {
                        Text(note).font(.subheadline).foregroundStyle(Palette.muted).padding(.horizontal, DS.s4)
                    }
                    Picker("", selection: $period) {
                        Text(String(localized: "Недавние")).tag(0)
                        Text(String(localized: "Месяц")).tag(1)
                        Text(String(localized: "3 мес")).tag(2)
                        Text(String(localized: "Год")).tag(3)
                        Text(String(localized: "Всё")).tag(4)
                    }
                    .pickerStyle(.segmented)
                    let inSum = list.filter { $0.kind == .income || $0.toAccountID == a.id }.reduce(0) { $0 + d.baseAmount($1) }
                    let outSum = list.filter { $0.kind == .expense || ($0.kind == .transfer && $0.accountID == a.id) }.reduce(0) { $0 + d.baseAmount($1) }
                    HStack {
                        Label(Money.short(inSum, d.base), systemImage: "arrow.down.left").foregroundStyle(Palette.income)
                        Spacer()
                        Label(Money.short(outSum, d.base), systemImage: "arrow.up.right").foregroundStyle(Palette.coral)
                    }
                    .font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                    .padding(.horizontal, DS.s4)
                    VStack(spacing: 0) {
                        if shown.isEmpty { Text(String(localized: "Нет операций за период")).foregroundStyle(Palette.muted).padding() }
                        ForEach(shown) { t in Button { detail = t } label: { TxnRow(txn: t) }.buttonStyle(.plain) }
                    }
                    .card(padding: 10)
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .navigationTitle(a.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .primaryAction) { Button(String(localized: "Изменить")) { editing = true } } }
            .sheet(isPresented: $editing) { AccountEditor(account: a, isNew: false, balance: bal).environment(store) }
            .sheet(item: $detail) { t in NavigationStack { TransactionDetailView(id: t.id) }.environment(store) }
        }
    }
}

// MARK: - Свои бюджеты

extension AppData {
    func span(for b: CustomBudget) -> DateInterval {
        guard let p = b.period else { return budgetSpan }
        return span(containing: Date(), period: p, startDay: b.startDay ?? 1)
    }

    func spent(on b: CustomBudget) -> Double {
        let cats = Set(b.categoryIDs)
        return items(in: span(for: b), kind: .expense).filter { t in
            (cats.isEmpty || cats.contains(t.categoryID ?? "") || cats.contains(topCategory(t.categoryID)?.id ?? ""))
                && (b.accountID == nil || t.accountID == b.accountID)
        }.reduce(0) { $0 + baseAmount($1) }
    }
}

struct CustomBudgetsSection: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: CustomBudget?

    var body: some View {
        let d = store.data
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Text(String(localized: "Свои бюджеты")).font(.headline)
                Spacer()
                Button { editing = CustomBudget(name: "", amount: 0) } label: { Image(systemName: "plus.circle.fill").accessibilityLabel(Text("Добавить")).font(.title3) }
                    .foregroundStyle(Palette.control)
            }
            if d.settings.customBudgets.isEmpty {
                Text(String(localized: "Например, «Ребёнок» из нескольких категорий или «Кафе с карты»."))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            ForEach(d.settings.customBudgets) { b in
                let spent = d.spent(on: b)
                let p = b.amount > 0 ? spent / b.amount : 0
                Button { editing = b } label: {
                    HStack(spacing: DS.s12) {
                        ZStack {
                            ProgressRing(progress: p, lineWidth: 5, tint: p > 1 ? Palette.coral : Color(hex: b.colorHex))
                            Image(systemName: b.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Color(hex: b.colorHex))
                        }
                        .frame(width: DS.iconL, height: DS.iconL)
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(b.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            Text(String(localized: "\(Money.short(spent, d.base)) из \(Money.short(b.amount, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        }
                        Spacer()
                        Text(b.amount - spent >= 0 ? String(localized: "осталось \(Money.short(b.amount - spent, d.base))") : String(localized: "сверх \(Money.short(spent - b.amount, d.base))"))
                            .font(.caption.weight(.semibold)).foregroundStyle(b.amount - spent >= 0 ? Palette.income : Palette.coral).moneyPrivacy(store.hide)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card()
        .sheet(item: $editing) { b in CustomBudgetEditor(budget: b).environment(store) }
    }
}

struct CustomBudgetEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var budget: CustomBudget
    @State private var amount: Double?

    var body: some View {
        let d = store.data
        let isNew = !d.settings.customBudgets.contains { $0.id == budget.id }
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: "chart.pie.fill", color: Palette.accent, title: budget.name, amount: amount, currency: store.data.base)
                Section {
                    TextField(String(localized: "Название, например Ребёнок"), text: $budget.name)
                    AmountField(placeholder: String(localized: "Сумма на период"), value: $amount, currency: d.base)
                    Picker(String(localized: "Счёт"), selection: $budget.accountID) {
                        Text(String(localized: "Все счета")).tag(UUID?.none)
                        ForEach(d.accounts) { a in Text(a.name).tag(Optional(a.id)) }
                    }
                    Picker(String(localized: "Период"), selection: $budget.period) {
                        Text(String(localized: "Как общий бюджет")).tag(BudgetPeriod?.none)
                        ForEach(BudgetPeriod.allCases) { p in Text(p.title).tag(Optional(p)) }
                    }
                    if budget.period == .month {
                        Stepper(value: Binding(get: { budget.startDay ?? 1 }, set: { budget.startDay = $0 }), in: 1...28) {
                            HStack {
                                Text(String(localized: "Начало месяца"))
                                Spacer()
                                Text(String(localized: "\(budget.startDay ?? 1)-е число")).foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                Section(String(localized: "Категории")) {
                    ForEach(d.topCategories(.expense)) { c in
                        Button {
                            if budget.categoryIDs.contains(c.id) { budget.categoryIDs.removeAll { $0 == c.id } } else { budget.categoryIDs.append(c.id) }
                        } label: {
                            HStack {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconS)
                                Text(c.name).foregroundStyle(Palette.ink)
                                Spacer()
                                if budget.categoryIDs.contains(c.id) { Image(systemName: "checkmark").foregroundStyle(Palette.control) }
                            }
                        }
                    }
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $budget.colorHex) }
                Section(String(localized: "Иконка")) { SymbolGrid(symbol: $budget.symbol, color: Color(hex: budget.colorHex)) }
                if !isNew {
                    Section {
                        Button(String(localized: "Удалить бюджет"), role: .destructive) {
                            store.updateSettings { $0.customBudgets.removeAll { $0.id == budget.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новый бюджет") : budget.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        var b = budget
                        b.amount = amount ?? 0
                        store.updateSettings { s in
                            if let i = s.customBudgets.firstIndex(where: { $0.id == b.id }) { s.customBudgets[i] = b } else { s.customBudgets.append(b) }
                        }
                        dismiss()
                    }
                    .bold().disabled(budget.name.trimmingCharacters(in: .whitespaces).isEmpty || (amount ?? 0) <= 0)
                }
            }
            .onAppear { amount = budget.amount > 0 ? budget.amount : nil }
        }
    }
}

// MARK: - Показатели на главной

enum HomeMetric: String, CaseIterable, Identifiable {
    case avgDay, count, quiet, topCat, savedRate, today, perDay, biggest, budgetPct, runway
    var id: String { rawValue }
    var title: String {
        switch self {
        case .avgDay: return String(localized: "Средний день")
        case .count: return String(localized: "Операций")
        case .quiet: return String(localized: "Дней без трат")
        case .topCat: return String(localized: "Топ категория")
        case .savedRate: return String(localized: "Сбережено")
        case .today: return String(localized: "Потрачено сегодня")
        case .perDay: return String(localized: "Можно в день")
        case .biggest: return String(localized: "Крупнейшая трата")
        case .budgetPct: return String(localized: "Бюджет")
        case .runway: return String(localized: "Хватит на")
        }
    }
    var symbol: String {
        switch self {
        case .avgDay: return "sun.max.fill"
        case .count: return "number"
        case .quiet: return "leaf.fill"
        case .topCat: return "crown.fill"
        case .savedRate: return "banknote.fill"
        case .today: return "clock.fill"
        case .perDay: return "calendar"
        case .biggest: return "flame.fill"
        case .budgetPct: return "chart.pie.fill"
        case .runway: return "hourglass"
        }
    }
}

struct MetricsEditor: View {
    @Environment(SpendStore.self) private var store
    @State private var on: [String] = []

    var body: some View {
        List {
            Section {
                ForEach(on, id: \.self) { id in
                    if let m = HomeMetric(rawValue: id) {
                        HStack {
                            Label(m.title, systemImage: m.symbol)
                            Spacer()
                            Button { on.removeAll { $0 == id }; save() } label: { Image(systemName: "minus.circle.fill").accessibilityLabel(Text("Убрать")).foregroundStyle(Palette.coral) }.buttonStyle(.plain)
                        }
                    }
                }
                .onMove { on.move(fromOffsets: $0, toOffset: $1); save() }
            } header: { Text(String(localized: "Показываются")) }
            .listRowBackground(Palette.card)
            Section {
                ForEach(HomeMetric.allCases.filter { !on.contains($0.rawValue) }) { m in
                    HStack {
                        Label(m.title, systemImage: m.symbol)
                        Spacer()
                        Button { on.append(m.rawValue); save() } label: { Image(systemName: "plus.circle.fill").accessibilityLabel(Text("Добавить")).foregroundStyle(Palette.control) }.buttonStyle(.plain)
                    }
                }
            } header: { Text(String(localized: "Можно добавить")) }
            .listRowBackground(Palette.card)
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .navigationTitle(String(localized: "Пузыри показателей"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { on = store.settings.metrics }
    }

    private func save() { let o = on; store.updateSettings { $0.metrics = o } }
}

// MARK: - Чек одной операции в PDF

enum TxnReceipt {
    static func make(_ t: Txn, _ d: AppData) -> URL? {
        let page = CGRect(x: 0, y: 0, width: 420, height: 560)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Spend-\(DayFormat.dayMonth(t.date))-\(t.id.uuidString.prefix(6)).pdf")
        let r = UIGraphicsPDFRenderer(bounds: page)
        let rows: [(String, String)] = [
            (String(localized: "Сумма"), Money.signed(t.amount, t.currency, kind: t.kind)),
            (String(localized: "Дата"), DayFormat.full(t.date)),
            (String(localized: "Категория"), d.category(t.categoryID)?.name ?? "—"),
            (String(localized: "Счёт"), d.account(t.accountID)?.name ?? "—"),
            (String(localized: "Где"), t.merchant.isEmpty ? "—" : t.merchant),
            (String(localized: "Заметка"), t.note.isEmpty ? "—" : t.note),
            (String(localized: "Теги"), t.tags.isEmpty ? "—" : t.tags.map { "#\($0)" }.joined(separator: " ")),
        ]
        do {
            try r.writePDF(to: url) { ctx in
                ctx.beginPage()
                ("Spend" as NSString).draw(at: CGPoint(x: 32, y: 30), withAttributes: [.font: UIFont.systemFont(ofSize: 22, weight: .heavy)])
                (d.title(of: t) as NSString).draw(at: CGPoint(x: 32, y: 70), withAttributes: [.font: UIFont.systemFont(ofSize: 16, weight: .semibold)])
                var y: CGFloat = 112
                for (k, v) in rows {
                    (k as NSString).draw(at: CGPoint(x: 32, y: y), withAttributes: [.font: UIFont.systemFont(ofSize: 12), .foregroundColor: UIColor.gray])
                    (v as NSString).draw(in: CGRect(x: 150, y: y, width: 240, height: 40), withAttributes: [.font: UIFont.systemFont(ofSize: 13)])
                    y += 34
                }
                if let img = ReceiptPhotos.image(t.photo) {
                    let h: CGFloat = min(page.height - y - 30, 200)
                    let w = h * img.size.width / max(img.size.height, 1)
                    img.draw(in: CGRect(x: 32, y: y + 10, width: min(w, page.width - 64), height: h))
                }
            }
            return url
        } catch { return nil }
    }
}

// MARK: - Список «что купить»

struct ShoppingListCard: View {
    @Environment(SpendStore.self) private var store
    @State private var text = ""
    @State private var done: Set<String> = []

    var body: some View {
        let list = store.settings.shoppingList
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Что купить"), systemImage: "checklist").font(.headline)
            ForEach(list, id: \.self) { item in
                HStack {
                    Button { if done.contains(item) { done.remove(item) } else { done.insert(item) } } label: {
                        Image(systemName: done.contains(item) ? "checkmark.circle.fill" : "circle").foregroundStyle(done.contains(item) ? Palette.control : Palette.muted)
                    }
                    .buttonStyle(.plain)
                    Text(item).strikethrough(done.contains(item)).foregroundStyle(done.contains(item) ? Palette.muted : Palette.ink)
                    Spacer()
                    Button { store.updateSettings { $0.shoppingList.removeAll { $0 == item } } } label: { Image(systemName: "xmark").accessibilityLabel(Text("Удалить")).font(.caption).foregroundStyle(Palette.faint) }
                        .buttonStyle(.plain)
                }
            }
            HStack {
                TextField(String(localized: "Молоко, хлеб…"), text: $text).onSubmit(add)
                Button(action: add) { Image(systemName: "plus.circle.fill").font(.title3) }.disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            if !done.isEmpty {
                Button(String(localized: "Убрать купленное")) {
                    let d = done
                    store.updateSettings { $0.shoppingList.removeAll { d.contains($0) } }
                    done = []
                }
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
            }
        }
        .card()
    }

    private func add() {
        let parts = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !parts.isEmpty else { return }
        store.updateSettings { s in for p in parts where !s.shoppingList.contains(p) { s.shoppingList.append(p) } }
        text = ""
    }
}

// MARK: - Семья на главной

struct FamilyHomeCard: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let byPerson = d.familyByPerson()
        let total = byPerson.values.reduce(0, +)
        if d.family.enabled && total > 0 {
            let fair = total / Double(max(1, byPerson.count))
            VStack(alignment: .leading, spacing: DS.s10) {
                Label(String(localized: "Кто что платит"), systemImage: "person.2.fill").font(.headline)
                ForEach(byPerson.sorted { $0.value > $1.value }, id: \.key) { p in
                    HStack {
                        Text(p.key).font(.subheadline)
                        Spacer()
                        Text(Money.short(p.value, d.base)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                        Text("\(Int((p.value / total * 100).rounded()))%").font(.caption).foregroundStyle(Palette.muted).frame(width: 40, alignment: .trailing)
                    }
                    GeometryReader { g in
                        Capsule().fill(Palette.violet).frame(width: g.size.width * p.value / total).growIn()
                    }
                    .frame(height: 5)
                }
                let moves = FairShare.settle(byPerson.map { ($0.key, $0.value - fair) })
                if let m = moves.first {
                    Text(String(localized: "Справедливая доля: \(m.from) → \(m.to) \(Money.short(m.amount, d.base))"))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber).moneyPrivacy(store.hide)
                }
            }
            .card()
        }
    }
}

extension AppData {
    /// Общие траты семьи за месяц по людям.
    func familyByPerson() -> [String: Double] {
        let start = thisMonth.start
        let me = family.myName.isEmpty ? String(localized: "Я") : family.myName
        var m: [String: Double] = [:]
        for t in txns where t.shared == true && t.kind == .expense && t.date >= start { m[me, default: 0] += baseAmount(t) }
        for t in familyFeed where t.kind == .expense && t.date >= start { m[t.author.isEmpty ? "?" : t.author, default: 0] += convert(t.amount, from: t.currency, to: base) }
        return m
    }

    /// Траты месяца для главной в семейном режиме: 0 — вместе, 1 — оплатил я, 2 — моя доля.
    func familySpent(mode: Int) -> Double {
        let mine = spentThisMonth
        guard family.enabled else { return mine }
        let start = thisMonth.start
        let others = familyFeed.filter { $0.kind == .expense && $0.date >= start }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) }
        switch mode {
        case 0: return mine + others
        case 2:
            let sharedMine = txns.filter { $0.shared == true && $0.kind == .expense && $0.date >= start }.reduce(0) { $0 + baseAmount($1) }
            let people = Double(max(1, familyByPerson().count))
            return (mine - sharedMine) + (sharedMine + others) / people
        default: return mine
        }
    }
}

extension AppData {
    /// Сколько прошлых выходных подряд уложились в бюджет выходных.
    var weekendStreak: Int {
        guard let b = settings.weekendBudget, b > 0 else { return 0 }
        let cal = Cal.current
        var n = 0
        var w = weekendInterval
        if w.contains(Date()) || w.start > Date() { w = DateInterval(start: cal.date(byAdding: .day, value: -7, to: w.start) ?? w.start, end: cal.date(byAdding: .day, value: -7, to: w.end) ?? w.end) }
        for _ in 0..<52 {
            guard txns.contains(where: { $0.date < w.start }) else { break }
            if spent(in: w) <= b { n += 1 } else { break }
            w = DateInterval(start: cal.date(byAdding: .day, value: -7, to: w.start) ?? w.start, end: cal.date(byAdding: .day, value: -7, to: w.end) ?? w.end)
        }
        return n
    }
}
