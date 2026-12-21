import SwiftUI

// MARK: - Цели накоплений

struct GoalsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: GoalEdit?
    /// Плитка цели раскрывается в свой экран из того места, где стояла.
    @Namespace private var zoom

    struct GoalEdit: Identifiable {
        var goal: Goal
        var isNew: Bool
        var id: UUID { goal.id }
    }

    var body: some View {
        let d = store.data
        let total = d.goals.reduce(0) { $0 + d.convert($1.saved, from: $1.currency, to: d.base) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if d.goals.isEmpty {
                    EmptyState(symbol: "target", title: String(localized: "Копите на мечту"),
                               subtitle: String(localized: "Отпуск, подушка безопасности, новый телефон. Spend посчитает, сколько откладывать в месяц, чтобы успеть."),
                               tint: Palette.coral, button: String(localized: "Создать цель")) { editing = newGoal(d) }
                    ideas(d)
                } else {
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(String(localized: "Отложено на цели")).font(.subheadline).foregroundStyle(Palette.muted)
                            .explained(String(localized: "Сколько уже отложено на все цели вместе, в основной валюте. Под каждой целью — сколько откладывать в месяц, чтобы успеть к сроку."))
                        BigAmount(value: total, currency: d.base, size: 38).moneyPrivacy(store.hide)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card()
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(d.goals.sorted { ($0.isReached ? 1 : 0, $0.createdAt) < ($1.isReached ? 1 : 0, $1.createdAt) }) { g in
                            NavigationLink(value: GoalRoute(id: g.id)) { tile(d, g) }.buttonStyle(PressStyle())
                                .matchedTransitionSource(id: g.id, in: zoom)
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Цели"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: GoalRoute.self) { r in GoalDetailView(id: r.id).navigationTransition(.zoom(sourceID: r.id, in: zoom)) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { editing = newGoal(d) } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } }
        }
        .task { if DebugFlags.value("-form") == "goal", let g = store.data.goals.first { editing = GoalEdit(goal: g, isNew: false) } }
        .sheet(item: $editing) { e in LimitGate(kind: .goals, count: store.data.goals.count, isNew: e.isNew) { GoalEditor(goal: e.goal, isNew: e.isNew).environment(store) } }
    }

    private func newGoal(_ d: AppData, name: String = "", symbol: String = "target", color: UInt32 = 0xFF6B5E) -> GoalEdit {
        GoalEdit(goal: Goal(name: name, symbol: symbol, colorHex: color, target: 0, currency: d.base), isNew: true)
    }

    private func ideas(_ d: AppData) -> some View {
        let list: [(String, String, UInt32)] = [
            (String(localized: "Подушка безопасности"), "shield.fill", 0x34D399),
            (String(localized: "Отпуск"), "beach.umbrella.fill", 0x38BDF8),
            (String(localized: "Новый телефон"), "iphone", 0xA78BFA),
            (String(localized: "Подарки на праздники"), "gift.fill", 0xFF6B5E),
        ]
        return VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Идеи")).font(.headline)
            ForEach(list.indices, id: \.self) { i in
                let item = list[i]
                Button { editing = newGoal(d, name: item.0, symbol: item.1, color: item.2) } label: {
                    HStack(spacing: DS.s12) {
                        CategoryIcon(symbol: item.1, color: Color(hex: item.2), size: DS.iconML)
                        Text(item.0).foregroundStyle(Palette.ink)
                        Spacer()
                        Image(systemName: "plus.circle.fill").foregroundStyle(Palette.control)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func tile(_ d: AppData, _ g: Goal) -> some View {
        let tint = Color(hex: g.colorHex)
        return VStack(alignment: .leading, spacing: DS.s12) {
            ZStack {
                ProgressRing(progress: g.progress, lineWidth: 9, tint: tint)
                Image(systemName: g.isReached ? "checkmark" : g.symbol).font(.system(.title2, weight: .bold)).foregroundStyle(tint)
            }
            .frame(width: DS.iconXXL, height: DS.iconXXL)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(g.name).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).lineLimit(2)
                Text(String(localized: "\(Money.short(g.saved, g.currency)) из \(Money.short(g.target, g.currency))"))
                    .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                if !g.isReached, let h = d.workHours(g.target, g.currency) {
                    Text(h).font(.caption2).foregroundStyle(Palette.amber)
                }
                if g.isReached {
                    Text(String(localized: "Цель достигнута 🎉")).font(.caption.weight(.semibold)).foregroundStyle(Palette.income)
                } else if let m = GoalMath.perMonth(g) {
                    Text(String(localized: "\(Money.short(m, g.currency)) / мес")).font(.caption.weight(.semibold)).foregroundStyle(tint).moneyPrivacy(store.hide)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 170, alignment: .topLeading)
        .card(padding: DS.s16, radius: DS.rCard, tint: tint)
    }
}

struct GoalRoute: Hashable { var id: UUID }

enum GoalMath {
    /// Сколько откладывать в месяц, чтобы успеть к дедлайну.
    static func perMonth(_ g: Goal, now: Date = Date()) -> Double? {
        guard let dl = g.deadline, !g.isReached else { return nil }
        let months = max(1, Cal.current.dateComponents([.month], from: now, to: dl).month ?? 1)
        return max(0, g.target - g.saved) / Double(months)
    }

    /// Когда закончим при текущем темпе (по последним 90 дням).
    static func eta(_ g: Goal, now: Date = Date()) -> Date? {
        guard !g.isReached else { return nil }
        let from = Cal.current.date(byAdding: .day, value: -90, to: now) ?? now
        let recent = g.contributions.filter { $0.date >= from }.reduce(0) { $0 + $1.amount }
        let perDay = recent / 90
        guard perDay > 0 else { return nil }
        let days = (g.target - g.saved) / perDay
        return Cal.current.date(byAdding: .day, value: Int(days.rounded(.up)), to: now)
    }
}

// MARK: - Цель подробно

struct GoalDetailView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var adding: Bool?
    @State private var editing = false
    @State private var celebrate = false

    var body: some View {
        let d = store.data
        Group {
            if let g = d.goals.first(where: { $0.id == id }) {
                content(d, g)
            } else {
                EmptyState(symbol: "target", title: String(localized: "Цель удалена"), subtitle: "")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ d: AppData, _ g: Goal) -> some View {
        let tint = Color(hex: g.colorHex)
        return ScrollView {
            VStack(spacing: DS.s20) {
                ZStack {
                    TickRing(progress: g.progress, ticks: 72, tint: tint, length: 20)
                    VStack(spacing: DS.s4) {
                        Image(systemName: g.symbol).font(.system(.title, weight: .bold)).foregroundStyle(tint)
                        Text("\(Int((g.progress * 100).rounded()))%").font(.system(size: DS.fixed(40), weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                        Text(String(localized: "\(Money.format(g.saved, g.currency)) из \(Money.format(g.target, g.currency))"))
                            .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                }
                .frame(width: 230, height: 230)
                .padding(.top, DS.s10)
                .animation(.spring(duration: 0.6), value: g.saved)

                Text(g.name).font(.system(.title2, design: .rounded).weight(.bold))
                if let h = d.workHours(max(0, g.target - g.saved), g.currency), !g.isReached {
                    Label(String(localized: "осталось \(h.replacingOccurrences(of: "≈ ", with: "≈\u{00A0}"))"), systemImage: "clock.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.amber)
                }

                HStack(spacing: DS.s10) {
                    infoTile(String(localized: "Осталось"), Money.format(max(0, g.target - g.saved), g.currency))
                    if let m = GoalMath.perMonth(g) {
                        infoTile(String(localized: "В месяц"), Money.format(m, g.currency))
                    }
                    if let dl = g.deadline {
                        infoTile(String(localized: "Срок"), DayFormat.dayMonth(dl))
                    } else if let eta = GoalMath.eta(g) {
                        infoTile(String(localized: "При текущем темпе"), DayFormat.chip(eta))
                    }
                }
                GoalPaceLine(goal: g)
                GoalPathCard(goal: g)

                HStack(spacing: DS.s12) {
                    PrimaryButton(title: String(localized: "Пополнить")) { adding = true }
                    Button { adding = false } label: {
                        Image(systemName: "minus").font(.headline).foregroundStyle(Palette.ink)
                            .frame(width: DS.iconXL, height: DS.iconXL)
                            .background(Circle().fill(Palette.ink.opacity(0.08)))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(g.saved <= 0)
                }

                if !g.contributions.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s12) {
                        Text(String(localized: "История")).font(.headline)
                        ForEach(g.contributions.sorted { $0.date > $1.date }) { c in
                            HStack {
                                Image(systemName: c.amount >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                    .foregroundStyle(c.amount >= 0 ? Palette.income : Palette.coral)
                                Text(DayFormat.label(c.date))
                                Spacer()
                                Text((c.amount >= 0 ? "+" : "−") + Money.format(abs(c.amount), g.currency))
                                    .font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                            }
                            .contextMenu {
                                Button(role: .destructive) { removeContribution(g, c) } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                            }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .background(RadialGradient(colors: [tint.opacity(0.22), .clear], center: .top, startRadius: 0, endRadius: 380).ignoresSafeArea())
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { editing = true } label: { Image(systemName: "pencil").accessibilityLabel(Text("Изменить")) } }
        }
        .sheet(isPresented: $editing) { GoalEditor(goal: g, isNew: false).environment(store) }
        .sheet(item: Binding(get: { adding.map { ContributionMode(deposit: $0) } }, set: { adding = $0?.deposit })) { mode in
            AmountPromptSheet(title: mode.deposit ? String(localized: "Пополнить «\(g.name)»") : String(localized: "Снять с «\(g.name)»"),
                              subtitle: mode.deposit ? String(localized: "Сколько отложили сейчас?") : String(localized: "Сколько забираете из накоплений?"),
                              value: nil, currency: g.currency,
                              preview: { v in
                                  let after = mode.deposit ? g.saved + v : max(0, g.saved - v)
                                  return String(localized: "Станет: \(Money.format(after, g.currency)) из \(Money.format(g.target, g.currency))")
                              }) { v in
                guard let v, v > 0 else { return }
                contribute(g, mode.deposit ? v : -min(v, g.saved))
            }
            .presentationDetents([.medium])
        }
        .fullScreenCover(isPresented: $celebrate) {
            CelebrationView(symbol: g.symbol, tint: tint, title: String(localized: "Цель достигнута!"),
                            subtitle: String(localized: "«\(g.name)» — \(Money.format(g.target, g.currency)). Вы молодец."),
                            shareText: String(localized: "Я накопил(а) на «\(g.name)» с помощью Spend 🎉"))
        }
    }

    private func infoTile(_ title: String, _ value: String) -> some View {
        VStack(spacing: DS.s4) {
            Text(value).font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity).padding(.vertical, DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.card))
    }

    private func contribute(_ g: Goal, _ amount: Double) {
        let wasReached = g.isReached
        var reachedNow = false
        store.change { d in
            guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
            d.goals[i].contributions.append(GoalContribution(amount: amount))
            let from = d.defaultAccount
            let note = String(localized: "Цель «\(g.name)»")
            if g.countsAsExpense == true, amount > 0 {
                d.add(Txn(kind: .expense, amount: amount, currency: g.currency, accountID: g.accountID ?? from?.id, note: note, source: .manual))
            } else if let goalAcc = g.accountID, let from, from.id != goalAcc {
                var t = Txn(kind: .transfer, amount: abs(amount), currency: g.currency, accountID: amount > 0 ? from.id : goalAcc, note: note, source: .manual)
                t.toAccountID = amount > 0 ? goalAcc : from.id
                d.add(t)
            }
            reachedNow = !wasReached && d.goals[i].isReached
            if reachedNow { d.log(.completed, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex) }
        }
        if reachedNow { celebrate = true } else { store.show(amount >= 0 ? String(localized: "Отложено") : String(localized: "Снято"), symbol: amount >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill") }
    }

    private func removeContribution(_ g: Goal, _ c: GoalContribution) {
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) { d.goals[i].contributions.removeAll { $0.id == c.id } }
        }
    }
}

struct ContributionMode: Identifiable {
    var deposit: Bool
    var id: Bool { deposit }
}

// MARK: - Редактор цели

struct GoalEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    var isNew: Bool
    @State private var hasDeadline: Bool
    @State private var confirmDelete = false

    init(goal: Goal, isNew: Bool) {
        _goal = State(initialValue: goal)
        _hasDeadline = State(initialValue: goal.deadline != nil)
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: goal.symbol, color: Color(hex: goal.colorHex), title: goal.name, amount: goal.target, currency: goal.currency)
                Section {
                    TextField(String(localized: "Название"), text: $goal.name)
                    AmountField(placeholder: String(localized: "Сколько нужно"), value: $goal.target.optional, currency: goal.currency)
                    CurrencyMenu(code: $goal.currency)
                }
                Section {
                    Toggle(String(localized: "Срок"), isOn: $hasDeadline.animation())
                    if hasDeadline {
                        DatePicker(String(localized: "К какому числу"), selection: Binding(get: { goal.deadline ?? Cal.current.date(byAdding: .month, value: 6, to: Date()) ?? Date() },
                                                                       set: { goal.deadline = $0 }),
                                   in: Date()..., displayedComponents: .date)
                    }
                } footer: {
                    if hasDeadline, goal.target > 0, let m = GoalMath.perMonth(withDeadline(goal)) {
                        Text(String(localized: "Нужно откладывать примерно \(Money.format(m, goal.currency)) в месяц."))
                    }
                }
                Section {
                    Picker(String(localized: "Счёт цели"), selection: $goal.accountID) {
                        Text(String(localized: "Без счёта")).tag(UUID?.none)
                        ForEach(store.data.accounts) { a in Text(a.name).tag(Optional(a.id)) }
                    }
                    Toggle(String(localized: "Пополнения — это расход"), isOn: Binding(get: { goal.countsAsExpense == true }, set: { goal.countsAsExpense = $0 ? true : nil }))
                } footer: {
                    Text(String(localized: "Со счётом цели пополнение станет переводом с основного счёта. Если пополнения — расход, они попадут в траты месяца."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $goal.colorHex) }
                Section(String(localized: "Иконка")) { SymbolGrid(symbol: $goal.symbol, color: Color(hex: goal.colorHex)) }
                if !isNew {
                    Section { Button(String(localized: "Удалить цель"), role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новая цель") : String(localized: "Цель"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }
                        .disabled(goal.name.trimmingCharacters(in: .whitespaces).isEmpty || goal.target <= 0)
                }
            }
            .confirmationDialog(String(localized: "Удалить «\(goal.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    let g = goal
                    store.change { d in
                        d.goals.removeAll { $0.id == g.id }
                        d.log(.deleted, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
                    }
                    dismiss()
                }
            }
        }
    }

    private func withDeadline(_ g: Goal) -> Goal {
        var g = g
        if g.deadline == nil { g.deadline = Cal.current.date(byAdding: .month, value: 6, to: Date()) }
        return g
    }

    private func save() {
        var g = goal
        g.name = g.name.trimmingCharacters(in: .whitespaces)
        if !hasDeadline { g.deadline = nil } else if g.deadline == nil { g.deadline = Cal.current.date(byAdding: .month, value: 6, to: Date()) }
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) {
                d.goals[i] = g
                d.log(.edited, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
            } else {
                d.goals.append(g)
                d.log(.added, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
            }
        }
        store.show(isNew ? String(localized: "Цель создана") : String(localized: "Сохранено"), symbol: "target")
        dismiss()
    }
}
