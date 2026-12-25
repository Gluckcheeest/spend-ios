import SwiftUI

// MARK: - Цели накоплений

struct GoalsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: GoalEdit?
    @State private var debugOpen: GoalRoute?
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
                               subtitle: String(localized: "Отпуск, подушка безопасности, новый телефон. Embera посчитает, сколько откладывать в месяц, чтобы успеть."),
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
                    let active = d.goals.filter { $0.completedAt == nil }.sorted { ($0.isReached ? 0 : 1, $0.createdAt) < ($1.isReached ? 0 : 1, $1.createdAt) }
                    let done = d.goals.filter { $0.completedAt != nil }.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(active) { g in
                            NavigationLink(value: GoalRoute(id: g.id)) { tile(d, g) }.buttonStyle(PressStyle())
                                .matchedTransitionSource(id: g.id, in: zoom)
                        }
                    }
                    if !done.isEmpty {
                        VStack(alignment: .leading, spacing: DS.s10) {
                            Text(String(localized: "Завершённые")).font(.headline)
                            ForEach(done) { g in
                                NavigationLink(value: GoalRoute(id: g.id)) { doneRow(g) }.buttonStyle(PressStyle())
                            }
                        }
                        .card()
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
        .navigationDestination(item: $debugOpen) { r in GoalDetailView(id: r.id) }
        .task {
            if DebugFlags.value("-form") == "goal", let g = store.data.goals.first { editing = GoalEdit(goal: g, isNew: false) }
            if DebugFlags.value("-form") == "goalnew" {
                editing = newGoal(store.data)
                editing?.goal.name = String(localized: "Отпуск")
                if let gg = GoalIconGuess.guess(String(localized: "Отпуск")) { editing?.goal.symbol = gg.symbol; editing?.goal.colorHex = gg.color }
            }
            // Снимки: состояние цели по флагу -goal (detail, pad, reached, celebrate, done).
            if let mode = DebugFlags.value("-goal"), let g = store.data.goals.first {
                if mode == "reached" || mode == "celebrate" || mode == "done" {
                    store.change { d in
                        guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
                        let left = d.goals[i].target - d.goals[i].saved
                        if left > 0 { d.goals[i].contributions.append(GoalContribution(amount: left)) }
                        if mode == "done" { d.goals[i].completedAt = Date() }
                    }
                }
                if mode != "done" { debugOpen = GoalRoute(id: g.id) }
            }
        }
        .sheet(item: $editing) { e in LimitGate(kind: .goals, count: store.data.goals.count, isNew: e.isNew) { GoalEditor(goal: e.goal, isNew: e.isNew).environment(store) } }
    }

    private func newGoal(_ d: AppData, name: String = "", symbol: String = "target", color: UInt32 = 0xFF6B5E) -> GoalEdit {
        GoalEdit(goal: Goal(name: name, symbol: symbol, colorHex: color, target: 0, currency: d.base), isNew: true)
    }

    private func doneRow(_ g: Goal) -> some View {
        HStack(spacing: DS.s12) {
            GoalBadge(symbol: g.symbol, letter: GoalIconGuess.letter(g.name), color: Color(hex: g.colorHex), size: 30)
                .frame(width: DS.iconML, height: DS.iconML)
            VStack(alignment: .leading, spacing: 2) {
                Text(g.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(String(localized: "Завершена \(DayFormat.dayMonth(g.completedAt ?? Date()))")).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(Money.format(g.saved, g.currency)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.income)
                .moneyPrivacy(store.hide)
        }
        .contentShape(Rectangle())
    }

    private func ideas(_ d: AppData) -> some View {
        let list = GoalIdeas.list.map { ($0.name, $0.symbol, $0.color) }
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
        .task {
            switch DebugFlags.value("-goal") {
            case "pad": adding = true
            case "celebrate": celebrate = true
            default: break
            }
        }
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

                if let done = g.completedAt {
                    VStack(spacing: DS.s10) {
                        Label(String(localized: "Завершена \(DayFormat.dayMonth(done))"), systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
                        Button(String(localized: "Вернуть в работу")) { reopen(g) }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                    }
                } else if g.isReached {
                    VStack(spacing: DS.s10) {
                        Text(String(localized: "Собрано — цель была \(Money.format(g.target, g.currency))"))
                            .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        HoldToConfirm(title: String(localized: "Удерживайте, чтобы завершить")) { complete(g) }
                    }
                }
                if g.completedAt == nil {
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
            GoalPad(goal: g, onSave: { v, date in contribute(g, v, date: date) }, deposit: mode.deposit)
        }
        .fullScreenCover(isPresented: $celebrate) {
            CelebrationView(symbol: g.symbol, tint: tint, title: String(localized: "Цель достигнута!"),
                            subtitle: String(localized: "«\(g.name)» — \(Money.format(g.saved, g.currency)). Вы молодец."),
                            shareText: String(localized: "Я накопил(а) на «\(g.name)» с помощью Embera 🎉"))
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

    private func contribute(_ g: Goal, _ amount: Double, date: Date = Date()) {
        let wasReached = g.isReached
        var reachedNow = false
        store.change { d in
            guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
            d.goals[i].contributions.append(GoalContribution(amount: amount, date: date))
            let from = d.defaultAccount
            let note = String(localized: "Цель «\(g.name)»")
            if g.countsAsExpense == true, amount > 0 {
                var t = Txn(kind: .expense, amount: amount, currency: g.currency, accountID: g.accountID ?? from?.id, note: note, source: .manual)
                t.date = date
                d.add(t)
            } else if let goalAcc = g.accountID, let from, from.id != goalAcc {
                var t = Txn(kind: .transfer, amount: abs(amount), currency: g.currency, accountID: amount > 0 ? from.id : goalAcc, note: note, source: .manual)
                t.toAccountID = amount > 0 ? goalAcc : from.id
                t.date = date
                d.add(t)
            }
            reachedNow = !wasReached && d.goals[i].isReached
        }
        // Собрали — не празднуем сразу: цель завершают удержанием кнопки, как точку в конце.
        if reachedNow { Haptic.success(); store.show(String(localized: "Цель собрана — удерживайте «Завершить»"), symbol: "checkmark.seal.fill") }
        else { store.show(amount >= 0 ? String(localized: "Отложено") : String(localized: "Снято"), symbol: amount >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill") }
    }

    private func complete(_ g: Goal) {
        store.change { d in
            guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
            d.goals[i].completedAt = Date()
            d.log(.completed, type: String(localized: "Цель"), title: g.name, amount: g.saved, currency: g.currency, symbol: g.symbol, color: g.colorHex)
        }
        celebrate = true
    }

    private func reopen(_ g: Goal) {
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) { d.goals[i].completedAt = nil }
        }
        store.show(String(localized: "Цель снова в работе"), symbol: "arrow.uturn.backward")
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
    @State private var targetPad = false
    /// Значок подбирается по названию, пока его не выбрали руками.
    @State private var autoIcon: Bool

    init(goal: Goal, isNew: Bool) {
        _goal = State(initialValue: goal)
        _hasDeadline = State(initialValue: goal.deadline != nil)
        _autoIcon = State(initialValue: isNew && goal.symbol == "target")
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            SpendForm(tint: Color(hex: goal.colorHex)) {
                VStack(spacing: DS.s8) {
                    GoalBadge(symbol: goal.symbol, letter: GoalIconGuess.letter(goal.name), color: Color(hex: goal.colorHex))
                    Text(goal.name.isEmpty ? String(localized: "Название цели") : goal.name)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(goal.name.isEmpty ? Palette.muted : Palette.ink)
                        .lineLimit(2).multilineTextAlignment(.center)
                    if goal.target > 0 {
                        Text(Money.format(goal.target, goal.currency)).font(.system(.headline, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Palette.muted).contentTransition(.numericText(value: goal.target))
                    }
                }
                .frame(maxWidth: .infinity)
                // Запас сверху под свечение значка: строка формы обрезает всё, что за её краем.
                .padding(.top, DS.s32)
                .padding(.bottom, DS.s4)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .animation(.snappy, value: goal.target)
                Section {
                    TextField(String(localized: "Название"), text: $goal.name)
                        .onChange(of: goal.name) { _, n in applyGuess(n) }
                    if isNew && goal.name.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: DS.s8) {
                                ForEach(GoalIdeas.list, id: \.name) { idea in
                                    Button {
                                        goal.name = idea.name; goal.symbol = idea.symbol; goal.colorHex = idea.color; autoIcon = true
                                    } label: {
                                        Label(idea.name, systemImage: idea.symbol).font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, DS.s12).frame(minHeight: 34)
                                            .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: DS.s8, leading: DS.s12, bottom: DS.s8, trailing: DS.s12))
                    }
                    Button { targetPad = true } label: {
                        HStack {
                            Text(String(localized: "Сколько нужно")).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(goal.target > 0 ? Money.format(goal.target, goal.currency) : String(localized: "Указать"))
                                .monospacedDigit().foregroundStyle(goal.target > 0 ? Palette.ink : Palette.muted)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.faint)
                        }
                    }
                    CurrencyMenu(code: $goal.currency)
                }
                Section {
                    Toggle(String(localized: "Срок"), isOn: $hasDeadline.animation())
                    if hasDeadline {
                        HStack(spacing: DS.s8) {
                            ForEach([3, 6, 12, 24], id: \.self) { m in
                                let date = Cal.current.date(byAdding: .month, value: m, to: Date()) ?? Date()
                                let on = goal.deadline.map { Cal.current.isDate($0, equalTo: date, toGranularity: .day) } ?? false
                                Button { goal.deadline = date } label: {
                                    Text(m < 12 ? String(localized: "\(m) мес.") : String(localized: "\(m / 12) г."))
                                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 34)
                                        .background(Capsule().fill(on ? Palette.control : Palette.ink.opacity(0.08)))
                                        .foregroundStyle(on ? Palette.onControl : Palette.ink)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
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
                        ForEach(store.data.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(Optional(a.id)) }
                    }
                    Toggle(String(localized: "Пополнения — это расход"), isOn: Binding(get: { goal.countsAsExpense == true }, set: { goal.countsAsExpense = $0 ? true : nil }))
                } footer: {
                    Text(String(localized: "Со счётом цели пополнение станет переводом с основного счёта. Если пополнения — расход, они попадут в траты месяца."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $goal.colorHex) }
                Section(String(localized: "Иконка")) {
                    SymbolGrid(symbol: Binding(get: { goal.symbol }, set: { goal.symbol = $0; autoIcon = false }), color: Color(hex: goal.colorHex))
                }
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
            .sheet(isPresented: $targetPad) {
                GoalTargetPad(title: String(localized: "Сколько нужно"), value: goal.target, currency: goal.currency, hint: { v in
                    guard v > 0 else { return nil }
                    var g = withDeadline(goal); g.target = v
                    if hasDeadline, let m = GoalMath.perMonth(g) { return String(localized: "≈ \(Money.format(m, goal.currency)) в месяц") }
                    return store.data.workHours(v, goal.currency)
                }) { v in goal.target = v }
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

    private func applyGuess(_ name: String) {
        guard autoIcon else { return }
        withAnimation(.spring(duration: 0.45)) {
            if let g = GoalIconGuess.guess(name) { goal.symbol = g.symbol; goal.colorHex = g.color }
            else if !GoalIdeas.list.contains(where: { $0.symbol == goal.symbol && $0.name == name }) { goal.symbol = "target" }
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
