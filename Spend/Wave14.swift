import SwiftUI

// MARK: - Память цен в походах

enum PriceBook {
    static func norm(_ s: String) -> String { s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Последняя известная цена товара; походы идут от нового к старому.
    static func last(_ name: String, in trips: [ShopTrip]) -> Double? {
        let k = norm(name)
        guard k.count >= 2 else { return nil }
        for t in trips { if let it = t.items.first(where: { norm($0.name) == k }) { return it.price } }
        return nil
    }

    static func estimate(_ names: [String], in trips: [ShopTrip]) -> (sum: Double, known: Int) {
        var sum = 0.0, known = 0
        for n in names { if let p = last(n, in: trips) { sum += p; known += 1 } }
        return (sum, known)
    }

    static func typical(_ trips: [ShopTrip]) -> Double? {
        trips.count >= 3 ? Stats.median(trips.map(\.total)) : nil
    }
}

// MARK: - Похоже на регулярный платёж

struct RecurringGuessCard: View {
    @Environment(SpendStore.self) private var store
    let guess: AppData.RecurringGuess
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Похоже на регулярный платёж"), systemImage: "sparkle.magnifyingglass")
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
            HStack(alignment: .firstTextBaseline) {
                Text(guess.title).font(.headline).lineLimit(1)
                Spacer()
                Text(Money.format(guess.amount, guess.currency)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
            }
            Text(String(localized: "Три месяца подряд около \(guess.day)-го числа. Следующий: \(DayFormat.chip(guess.next))"))
                .font(.subheadline).foregroundStyle(Palette.muted)
            AdaptiveRow {
                Button {
                    store.change { d in
                        d.recurring.append(RecurringPayment(name: guess.title, amount: guess.amount, currency: guess.currency,
                                                            categoryID: guess.categoryID, accountID: guess.accountID, nextDate: guess.next))
                    }
                    store.show(String(localized: "Добавлено в платежи"), symbol: "arrow.triangle.2.circlepath")
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Добавить в платежи")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Palette.control).foregroundStyle(Palette.onControl)
                Button {
                    AppData.dismissGuess(guess.key)
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Это не платёж")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.bordered).tint(Palette.muted)
            }
        }
        .card()
    }
}

// MARK: - Взаимозачёт долгов

struct DebtNetCard: View {
    @Environment(SpendStore.self) private var store
    let nets: [AppData.DebtNet]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "С учётом встречных долгов")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                .explained(String(localized: "С этим человеком есть долги в обе стороны. Здесь они вычтены друг из друга — видно, кто кому должен в итоге."))
            ForEach(nets) { n in
                HStack {
                    Text(n.person).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(abs(n.net) < 0.01 ? String(localized: "вы в расчёте")
                         : n.net > 0 ? String(localized: "в итоге должен вам \(Money.format(n.net, n.currency))")
                         : String(localized: "в итоге вы должны \(Money.format(-n.net, n.currency))"))
                        .font(.subheadline).foregroundStyle(abs(n.net) < 0.01 ? Palette.muted : n.net > 0 ? Palette.income : Palette.coral)
                        .moneyPrivacy(store.hide)
                }
            }
        }
        .card(padding: 14, radius: 22)
    }
}

// MARK: - Объединение категорий

extension SpendStore {
    /// Все операции, платежи и правила категории переходят в другую; сама категория исчезает.
    func mergeCategory(_ c: SpendCategory, into target: SpendCategory) {
        change { d in
            let ids = Set([c.id] + d.children(of: c.id).map(\.id))
            guard !ids.contains(target.id) else { return }
            for i in d.txns.indices where ids.contains(d.txns[i].categoryID ?? "") { d.txns[i].categoryID = target.id }
            for i in d.recurring.indices where ids.contains(d.recurring[i].categoryID ?? "") { d.recurring[i].categoryID = target.id }
            for i in d.rules.indices where ids.contains(d.rules[i].categoryID ?? "") { d.rules[i].categoryID = target.id }
            d.categories.removeAll { ids.contains($0.id) }
            for i in d.templates.indices where ids.contains(d.templates[i].categoryID ?? "") { d.templates[i].categoryID = target.id }
            for i in d.settings.customBudgets.indices where d.settings.customBudgets[i].categoryIDs.contains(where: ids.contains) {
                d.settings.customBudgets[i].categoryIDs.removeAll { ids.contains($0) }
                if !d.settings.customBudgets[i].categoryIDs.contains(target.id) { d.settings.customBudgets[i].categoryIDs.append(target.id) }
            }
            // Лимит переходит к новой категории, если у неё своего нет.
            if d.settings.categoryLimits[target.id] == nil, let l = d.settings.categoryLimits[c.id] { d.settings.categoryLimits[target.id] = l }
            for id in ids { d.settings.categoryLimits[id] = nil }
            d.log(.deleted, type: String(localized: "Категория"), title: "\(c.name) → \(target.name)", symbol: c.symbol, color: c.colorHex)
        }
    }
}

// MARK: - Капсула текущего дела на главной

struct HomeCapsule: View {
    @Environment(SpendStore.self) private var store
    let matter: AppData.Matter
    var open: (HubPage) -> Void
    var dismiss: () -> Void

    private var page: HubPage {
        switch matter {
        case .overBudget: return .budgets
        case .payment: return .recurring
        case .overdueDebt: return .debts
        }
    }
    private var symbol: String {
        switch matter {
        case .overBudget: return "exclamationmark.circle.fill"
        case .payment: return "arrow.triangle.2.circlepath"
        case .overdueDebt: return "clock.badge.exclamationmark"
        }
    }
    private var tint: Color {
        switch matter {
        case .overBudget: return Palette.coral
        case .payment: return Palette.accent
        case .overdueDebt: return Palette.amber
        }
    }
    private var text: String {
        switch matter {
        case .overBudget(let over):
            return String(localized: "Бюджет превышен на \(Money.format(over, store.data.base))")
        case .payment(let name, let amount, let currency, let today):
            return today ? String(localized: "Сегодня спишется \(name) · \(Money.format(amount, currency))")
                         : String(localized: "Завтра спишется \(name) · \(Money.format(amount, currency))")
        case .overdueDebt(let person, let amount, let currency):
            return String(localized: "Просрочен долг: \(person) · \(Money.format(amount, currency))")
        }
    }

    var body: some View {
        HStack(spacing: DS.s10) {
            Button { open(page) } label: {
                HStack(spacing: DS.s10) {
                    Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                    Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading).monospacedDigit().moneyPrivacy(store.hide)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                    .frame(width: DS.iconL, height: DS.iconL).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Скрыть до завтра"))
        }
        .padding(.leading, DS.s16).padding(.trailing, DS.s2)
        .frame(minHeight: 48)
        .glass(Capsule())
        .padding(.horizontal, DS.s16).padding(.bottom, DS.s6)
    }
}

// MARK: - Платёж без автозаписи: прошёл ли он

struct UnconfirmedPaymentCard: View {
    @Environment(SpendStore.self) private var store
    let payment: RecurringPayment
    /// Плавающая сумма: что вписал человек.
    @State private var typed = ""
    @FocusState private var focused: Bool

    private var typedAmount: Double? { AmountParser.parse(typed).flatMap { $0 > 0 ? $0 : nil } }

    private func update(_ f: @escaping (inout RecurringPayment) -> Void, record: Double? = nil) {
        let r = payment
        withAnimation(.snappy) {
            store.change { d in
                let day = r.unconfirmed ?? Date()
                if let value = record {
                    d.add(Txn(kind: r.kind, amount: value, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                              categoryID: r.categoryID, note: r.name, date: day, source: .recurring))
                }
                if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                    if let value = record, r.isVariable { d.recurring[i].recordPaid(value, on: day) }
                    f(&d.recurring[i])
                }
            }
        }
    }

    var body: some View {
        let r = payment
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(r.isVariable ? String(localized: "Сколько пришло?") : String(localized: "Прошёл ли платёж?"),
                  systemImage: r.isVariable ? "doc.text.magnifyingglass" : "questionmark.circle")
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
            HStack(alignment: .firstTextBaseline) {
                Text(r.name).font(.headline).lineLimit(2)
                Spacer()
                if !r.isVariable {
                    Text(Money.format(r.amount, r.currency)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
                }
            }
            if let day = r.unconfirmed {
                Text(r.isVariable ? String(localized: "Счёт за \(DayFormat.chip(day)) — впишите сумму из квитанции")
                                  : String(localized: "Ожидался \(DayFormat.chip(day)) — записи о нём нет"))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
            if r.isVariable {
                HStack(spacing: DS.s10) {
                    TextField(Money.format(r.estimate, r.currency), text: $typed)
                        .keyboardType(.decimalPad).focused($focused)
                        .font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
                        .padding(.horizontal, DS.s14).frame(height: 52)
                        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink.opacity(0.07)))
                    Text(r.currency).font(.headline).foregroundStyle(Palette.muted)
                }
                VariableHint(payment: r)
            }
            Button {
                let value = r.isVariable ? (typedAmount ?? r.estimate) : r.amount
                update({ $0.unconfirmed = nil }, record: value)
                focused = false
                store.show(String(localized: "Платёж записан"))
            } label: {
                Text(r.isVariable ? (typedAmount == nil ? String(localized: "Записать примерно \(Money.format(r.estimate, r.currency))") : String(localized: "Записать"))
                                  : String(localized: "Оплачено — записать"))
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent).tint(Palette.control).foregroundStyle(Palette.onControl)
            AdaptiveRow {
                Button { update({ $0.unconfirmed = nil }) } label: {
                    Text(String(localized: "В этот раз не было")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Palette.muted)
                Button { update({ $0.unconfirmed = nil; $0.isActive = false }) } label: {
                    Text(String(localized: "Отменил совсем")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Palette.coral)
            }
        }
        .card()
    }
}

/// «В среднем ~X · в прошлый раз Y» — подсказка у плавающего платежа.
struct VariableHint: View {
    @Environment(SpendStore.self) private var store
    let payment: RecurringPayment
    var body: some View {
        let r = payment
        HStack(spacing: DS.s6) {
            Image(systemName: "waveform.path.ecg").font(.caption)
            if let last = r.lastPaid {
                Text(String(localized: "В среднем ~\(Money.format(r.estimate, r.currency)) · в прошлый раз \(Money.format(last.amount, r.currency))"))
            } else {
                Text(String(localized: "Сумма меняется — первое значение станет основой для среднего"))
            }
        }
        .font(.caption).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
    }
}

// MARK: - Волна 17

extension SpendStore {
    func addWarranty(for t: Txn) {
        let title = data.title(of: t)
        guard !data.warranties.contains(where: { $0.name == title && Cal.current.isDate($0.purchased, inSameDayAs: t.date) }) else {
            show(String(localized: "Гарантия уже добавлена"), symbol: "checkmark.seal")
            return
        }
        change { d in
            d.warranties.insert(Warranty(name: title, store: t.merchant, purchased: t.date, price: t.amount, currency: t.currency), at: 0)
        }
        show(String(localized: "Гарантия на 2 года добавлена"), symbol: "checkmark.seal")
    }
}

extension AppData {
    private func niceStep(_ x: Double) -> Double {
        guard x > 1 else { return 1 }
        let p = pow(10, floor(log10(x)))
        return max(1, (x / p).rounded() * p)
    }

    /// Один выполнимый шаг и сколько он даст баллу.
    var scoreBoost: String? {
        let n = scoreDetail.areas.filter { $0.progress != nil }.count
        guard n > 0 else { return nil }
        let months: [DateInterval] = (1...3).map { Period.month.interval(containing: Period.month.shift(Date(), by: -$0)) }
        let usual = months.reduce(0) { $0 + spent(in: $1) } / 3
        if usual > 0, max(0, netWorth) / usual < 3 {
            let delta = niceStep(usual * 0.3)
            let pts = Int((delta / (3 * usual) / Double(n) * 100).rounded())
            if pts >= 1 { return String(localized: "+\(pts) к пульсу, если отложить ещё \(Money.format(delta, base))") }
        }
        let open = goals.filter { $0.target > 0 }
        if let g = open.filter({ !$0.isReached }).min(by: { ($0.target - $0.saved) < ($1.target - $1.saved) }) {
            let delta = min(g.target - g.saved, niceStep(g.target * 0.1))
            let pts = Int((delta / g.target / Double(open.count) / Double(n) * 100).rounded())
            if pts >= 1 { return String(localized: "+\(pts) к пульсу, если пополнить «\(g.name)» на \(Money.format(delta, g.currency))") }
        }
        return nil
    }
}

struct TagProjectCard: View {
    @Environment(SpendStore.self) private var store
    let tag: String

    var body: some View {
        let d = store.data
        let plan = d.tagPlans[tag] ?? TagPlan()
        let spent = d.txns.filter { $0.tags.contains(tag) && $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Проект")).font(.subheadline.weight(.semibold))
                .explained(String(localized: "Дайте тегу бюджет и срок — получится маленький проект: ремонт, свадьба, отпуск. Считаются все расходы с этим тегом."))
            AmountField(placeholder: String(localized: "Бюджет проекта"),
                        value: Binding(get: { plan.budget }, set: { v in store.change { $0.tagPlans[tag, default: TagPlan()].budget = v } }),
                        currency: d.base)
            Toggle(String(localized: "Срок"), isOn: Binding(get: { plan.deadline != nil }, set: { on in
                store.change { $0.tagPlans[tag, default: TagPlan()].deadline = on ? (Cal.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()) : nil }
            }))
            if let dl = plan.deadline {
                DatePicker(String(localized: "Закончить до"), selection: Binding(get: { dl }, set: { v in store.change { $0.tagPlans[tag, default: TagPlan()].deadline = v } }),
                           displayedComponents: .date)
            }
            if let b = plan.budget, b > 0 {
                RulerBar(fraction: (min(spent, b)) / max(b, 0.0001)).tint(spent > b ? Palette.coral : Palette.accent)
                Text(spent > b ? String(localized: "Потрачено \(Money.format(spent, d.base)) — на \(Money.format(spent - b, d.base)) больше бюджета")
                     : String(localized: "Потрачено \(Money.format(spent, d.base)), осталось \(Money.format(b - spent, d.base))"))
                    .font(.caption).foregroundStyle(spent > b ? Palette.coral : Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                if let dl = plan.deadline, spent < b {
                    let days = max(1, Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: dl)).day ?? 1)
                    Text(String(localized: "Можно в день: \(Money.format((b - spent) / Double(days), d.base))"))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control).moneyPrivacy(store.hide)
                }
            }
        }
        .card()
    }
}

struct TrackerExtras: View {
    @Environment(SpendStore.self) private var store
    let tracker: AbstainTracker

    private func update(_ f: @escaping (inout AbstainTracker) -> Void) {
        store.change { d in if let i = d.trackers.firstIndex(where: { $0.id == tracker.id }) { f(&d.trackers[i]) } }
    }

    var body: some View {
        let d = store.data
        let excused = Set(tracker.excused ?? [])
        let slips = d.trackerMatches(tracker, from: tracker.startDate).filter { !excused.contains($0.id) }.sorted { $0.date > $1.date }
        let free = tracker.saved() - (tracker.movedToGoal ?? 0)
        if let s = slips.first {
            VStack(alignment: .leading, spacing: DS.s10) {
                Label(String(localized: "Срыв или исключение?"), systemImage: "questionmark.circle")
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
                Text(String(localized: "После старта есть похожая трата: \(d.title(of: s)) · \(Money.format(s.amount, s.currency)) · \(DayFormat.chip(s.date))"))
                    .font(.subheadline).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                AdaptiveRow {
                    Button {
                        let ids = slips.map(\.id)
                        withAnimation(.snappy) { update { $0.excused = ($0.excused ?? []) + ids } }
                    } label: { Text(String(localized: "Исключение")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered).tint(Palette.control)
                    Button {
                        let days = tracker.days()
                        let ids = slips.map(\.id)
                        withAnimation(.snappy) {
                            update { $0.bestStreak = max($0.bestStreak, days); $0.startDate = Date(); $0.movedToGoal = nil; $0.excused = ($0.excused ?? []) + ids }
                        }
                    } label: { Text(String(localized: "Срыв — начать заново")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity) }
                        .buttonStyle(.bordered).tint(Palette.muted)
                }
                Text(String(localized: "Лучшая серия сохранится в любом случае.")).font(.caption).foregroundStyle(Palette.muted)
            }
            .card()
        }
        if free >= 1, !d.goals.isEmpty {
            Menu {
                ForEach(d.goals.filter { !$0.isReached }) { g in
                    Button {
                        let amount = (d.convert(free, from: tracker.currency, to: g.currency) * 100).rounded() / 100
                        store.change { dd in
                            if let i = dd.goals.firstIndex(where: { $0.id == g.id }) { dd.goals[i].contributions.append(GoalContribution(amount: amount)) }
                            if let j = dd.trackers.firstIndex(where: { $0.id == tracker.id }) { dd.trackers[j].movedToGoal = (dd.trackers[j].movedToGoal ?? 0) + free }
                        }
                        store.show(String(localized: "Отложено в цель"), symbol: "target")
                    } label: { Label(g.name, systemImage: g.symbol) }
                }
            } label: {
                Label(String(localized: "Отложить сбережённое в цель · \(Money.format(free, tracker.currency))"), systemImage: "target")
                    .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(minHeight: 48)
                    .background(Capsule().fill(Palette.ink.opacity(0.08)))
            }
        }
    }
}

struct TrackerCostHint: View {
    @Environment(SpendStore.self) private var store
    @Binding var tracker: AbstainTracker

    var body: some View {
        let d = store.data
        let from = Cal.current.date(byAdding: .day, value: -90, to: tracker.startDate) ?? tracker.startDate
        let past = d.trackerMatches(tracker, from: from).filter { $0.date < tracker.startDate }
        let perDay = past.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: tracker.currency) } / 90
        if perDay >= 0.01, abs(perDay - tracker.dailyCost) > 0.01 {
            Button {
                tracker.dailyCost = (perDay * 100).rounded() / 100
            } label: {
                Label(String(localized: "По вашим тратам за 90 дней — \(Money.format(perDay, tracker.currency)) в день"), systemImage: "clock.arrow.circlepath")
                    .font(.subheadline)
            }
        }
    }
}

struct MonthChangeCard: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let inc = d.earned(in: d.thisMonth), out = d.spent(in: d.thisMonth)
        if inc > 0 || out > 0 {
            VStack(alignment: .leading, spacing: DS.s8) {
                Text(String(localized: "Что изменило сумму в этом месяце")).font(.subheadline.weight(.semibold))
                    .explained(String(localized: "Доходы и расходы этого месяца в вашей валюте. Переводы между счетами сумму не меняют. Изменение курса валют здесь не показано."))
                line(String(localized: "Доходы"), "+" + Money.format(inc, d.base), Palette.income)
                line(String(localized: "Расходы"), "−" + Money.format(out, d.base), Palette.ink)
                Divider().opacity(0.3)
                line(String(localized: "Итог"), (inc - out >= 0 ? "+" : "−") + Money.format(abs(inc - out), d.base), inc - out >= 0 ? Palette.income : Palette.coral)
            }
            .card()
        }
    }

    private func line(_ title: String, _ value: String, _ color: Color) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(Palette.muted)
            Spacer()
            Text(value).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(color).moneyPrivacy(store.hide)
        }
    }
}

struct AnomalyCards: View {
    @Environment(SpendStore.self) private var store
    @State private var tick = 0

    var body: some View {
        let d = store.data
        ForEach(d.anomalies.prefix(2)) { a in
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack(spacing: DS.s10) {
                    CategoryIcon(symbol: a.symbol, color: Color(hex: a.colorHex), size: DS.iconM)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(String(localized: "\(a.name): больше обычного")).font(.subheadline.weight(.semibold))
                        Text(String(localized: "Сейчас \(Money.format(a.now, d.base)), обычно \(Money.format(a.usual, d.base)) за месяц"))
                            .font(.caption).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                    }
                }
                AdaptiveRow {
                    if d.settings.categoryLimits[a.categoryID] == nil {
                        Button {
                            store.updateSettings { $0.categoryLimits[a.categoryID] = a.usual.rounded() }
                            store.show(String(localized: "Лимит поставлен"), symbol: "chart.pie.fill")
                        } label: { Text(String(localized: "Поставить лимит \(Money.short(a.usual.rounded(), d.base))")).font(.caption.weight(.bold)) }
                            .buttonStyle(.bordered).tint(Palette.control)
                    }
                    Button {
                        AppData.markOnce(a.categoryID)
                        withAnimation(.snappy) { tick += 1 }
                    } label: { Text(String(localized: "Это разовое")).font(.caption.weight(.bold)) }
                        .buttonStyle(.bordered).tint(Palette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        .id(tick)
    }
}

struct LooksSection: View {
    @Environment(SpendStore.self) private var store

    private struct Look: Identifiable {
        var id: String
        var title: String
        var accent: UInt32
        var hero: HeroStyle
    }
    private var looks: [Look] {
        [Look(id: "graphite", title: String(localized: "Графит"), accent: Palette.defaultAccent, hero: .number),
         Look(id: "dawn", title: String(localized: "Рассвет"), accent: 0xFFB27A, hero: .ring),
         Look(id: "neon", title: String(localized: "Неон"), accent: 0x34D399, hero: .ring),
         Look(id: "sunset", title: String(localized: "Закат"), accent: 0xFB923C, hero: .aura),
         Look(id: "ocean", title: String(localized: "Океан"), accent: 0x38BDF8, hero: .orbit)]
    }

    var body: some View {
        let s = store.settings
        Section {
            HStack(spacing: DS.s10) {
                ForEach(looks) { l in
                    let on = s.accentHex == l.accent && s.heroStyle == l.hero
                    Button {
                        Palette.setAccent(l.accent)
                        store.updateSettings { $0.accentHex = l.accent; $0.heroStyle = l.hero }
                    } label: {
                        VStack(spacing: DS.s6) {
                            Circle().fill(Palette.swatch(l.accent)).frame(width: DS.iconM, height: DS.iconM)
                                .overlay(Circle().strokeBorder(Palette.ink.opacity(on ? 0.9 : 0), lineWidth: 2).padding(-4))
                            Text(l.title).font(.caption.weight(on ? .bold : .regular)).foregroundStyle(on ? Palette.ink : Palette.muted)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, DS.s6)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        } header: {
            Text(String(localized: "Готовые облики"))
        } footer: {
            Text(String(localized: "Облик меняет акцентный цвет и вид главного показателя разом. Ниже всё можно настроить по отдельности."))
        }
        .listRowBackground(Rectangle().fill(.surface))
    }
}

// MARK: - Волна 18

extension PriceBook {
    /// Личная инфляция: первая и последняя цена товаров, купленных хотя бы дважды.
    static func inflation(_ trips: [ShopTrip]) -> (pct: Int, count: Int)? {
        var seen: [String: (new: Double, old: Double, n: Int)] = [:]
        for t in trips {
            var inTrip = Set<String>()
            for it in t.items {
                let k = norm(it.name)
                guard k.count >= 2, it.price > 0, !inTrip.contains(k) else { continue }
                inTrip.insert(k)
                if var e = seen[k] { e.old = it.price; e.n += 1; seen[k] = e } else { seen[k] = (it.price, it.price, 1) }
            }
        }
        let changes = seen.values.filter { $0.n >= 2 && $0.old > 0 }.map { $0.new / $0.old - 1 }
        guard !changes.isEmpty else { return nil }
        let pct = Int((changes.reduce(0, +) / Double(changes.count) * 100).rounded())
        return pct == 0 ? nil : (pct, changes.count)
    }
}

struct GoalPaceLine: View {
    @Environment(SpendStore.self) private var store
    let goal: Goal

    var body: some View {
        if let dl = goal.deadline, !goal.isReached, goal.target > 0, dl.timeIntervalSince(goal.createdAt) > 86_400 {
            let total = dl.timeIntervalSince(goal.createdAt)
            let elapsed = min(max(0, Date().timeIntervalSince(goal.createdAt)), total)
            let diff = goal.saved - goal.target * elapsed / total
            HStack(spacing: DS.s8) {
                Image(systemName: diff >= 0 ? "checkmark.circle.fill" : "arrow.up.circle.fill")
                    .foregroundStyle(diff >= 0 ? Palette.income : Palette.amber)
                Text(diff >= 0 ? String(localized: "В графике: на \(Money.format(diff, goal.currency)) впереди плана")
                     : String(localized: "Отстаёте от плана на \(Money.format(-diff, goal.currency)) — пополните, чтобы вернуться"))
                    .font(.subheadline).foregroundStyle(Palette.ink).monospacedDigit().moneyPrivacy(store.hide)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .explained(String(localized: "План — равномерное накопление от дня создания цели до срока. Сравнивается с тем, что уже отложено."))
        }
    }
}

struct TripSummaryCard: View {
    @Environment(SpendStore.self) private var store
    let trip: Trip
    var showHeader = true
    @State private var stamped = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func dayCount(_ t: Trip) -> Int {
        max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: t.start), to: Cal.current.startOfDay(for: t.end)).day ?? 0) + 1)
    }

    var body: some View {
        let d = store.data
        let spent = d.spent(on: trip)
        let days = dayCount(trip)
        let perDay = spent / Double(days)
        let topPair = Dictionary(grouping: d.txns(of: trip).filter { $0.kind == .expense }) { d.topCategory($0.categoryID)?.id ?? "" }
            .mapValues { $0.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: trip.currency) } }
            .filter { !$0.key.isEmpty }.max { $0.value < $1.value }
        let topCat = topPair.flatMap { d.category($0.key) }
        let prev = d.trips.filter { $0.id != trip.id && $0.end < trip.start }.max { $0.end < $1.end }
        let prevPerDay = prev.map { d.convert(d.spent(on: $0), from: $0.currency, to: trip.currency) / Double(dayCount($0)) }
        let over = (trip.budget ?? 0) > 0 && spent > (trip.budget ?? 0)
        let share = [
            "\(trip.country.map(Countries.flag) ?? trip.emoji) \(trip.name)",
            String(localized: "Дней: \(days)"),
            String(localized: "Всего: \(Money.format(spent, trip.currency))"),
            String(localized: "В день: \(Money.format(perDay, trip.currency))")
        ].joined(separator: "\n")
        VStack(alignment: .leading, spacing: DS.s16) {
            // Шапка: штамп в паспорте и главное число.
            if showHeader { HStack(alignment: .center, spacing: DS.s16) {
                stamp
                VStack(alignment: .leading, spacing: DS.s4) {
                    Eyebrow(String(localized: "Поездка завершена"), tint: Palette.cyan)
                    Text(trip.name).font(.title3.weight(.bold)).foregroundStyle(Palette.ink).lineLimit(1)
                    Text("\(DayFormat.dayMonth(trip.start)) – \(DayFormat.dayMonth(trip.end))").font(.subheadline).foregroundStyle(Palette.muted)
                }
                Spacer(minLength: 0)
            } } else {
                HStack { Eyebrow(String(localized: "Поездка завершена"), tint: Palette.cyan); Spacer(); stamp.scaleEffect(0.6).frame(width: 48, height: 48) }
            }
            VStack(alignment: .leading, spacing: DS.s4) {
                Eyebrow(String(localized: "Потрачено за поездку"))
                BigAmount(value: spent, currency: trip.currency, size: 44).moneyPrivacy(store.hide)
            }
            HStack(spacing: DS.s10) {
                tile(String(localized: "Дней"), "\(days)", "calendar")
                tile(String(localized: "В день"), Money.short(perDay, trip.currency), "sun.max")
                if let b = trip.budget, b > 0 {
                    tile(over ? String(localized: "Сверх бюджета") : String(localized: "Сэкономлено"),
                         Money.short(abs(b - spent), trip.currency), over ? "exclamationmark.triangle" : "leaf", tint: over ? Palette.coral : Palette.income)
                }
            }
            if let b = trip.budget, b > 0 {
                RulerBar(fraction: min(spent, b) / max(b, 0.0001)).tint(over ? Palette.coral : Palette.cyan).frame(height: 6)
            }
            if let topCat, let v = topPair?.value {
                HStack(spacing: DS.s12) {
                    CategoryIcon(symbol: topCat.symbol, color: Color(hex: topCat.colorHex), size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Больше всего ушло")).font(.caption).foregroundStyle(Palette.muted)
                        Text(topCat.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    }
                    Spacer()
                    Text(Money.format(v, trip.currency)).font(.subheadline.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
                }
            }
            if let prev, let p = prevPerDay, p > 0, perDay > 0 {
                let pct = Int(((perDay / p - 1) * 100).rounded())
                if pct != 0 {
                    StatusPill(text: pct < 0 ? String(localized: "В день дешевле, чем «\(prev.name)», на \(DebtHero.pct(Double(-pct) / 100))")
                                             : String(localized: "В день дороже, чем «\(prev.name)», на \(DebtHero.pct(Double(pct) / 100))"),
                               tint: pct < 0 ? Palette.income : Palette.amber)
                }
            }
            ShareLink(item: share) {
                Label(String(localized: "Поделиться итогом"), systemImage: "square.and.arrow.up")
                    .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onInk)
                    .frame(maxWidth: .infinity).frame(height: DS.controlL)
                    .primaryFill(Palette.ink)
            }
            .buttonStyle(PressStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: over ? Palette.coral : Palette.cyan)
        .onAppear { stamped = true }
    }

    /// Штамп: двойной пунктирный круг с флагом и датой — «отметка в паспорте» за поездку.
    private var stamp: some View {
        ZStack {
            Circle().strokeBorder(Palette.cyan.opacity(0.7), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            Circle().strokeBorder(Palette.cyan.opacity(0.35), lineWidth: 1).padding(6)
            VStack(spacing: 0) {
                Text(trip.country.map(Countries.flag) ?? trip.emoji).font(.system(size: 28))
                Text(trip.end.formatted(.dateTime.month(.abbreviated).year(.twoDigits))).font(.system(size: 9, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.cyan).textCase(.uppercase)
            }
        }
        .frame(width: 76, height: 76)
        .rotationEffect(.degrees(-10))
        .scaleEffect(stamped || reduceMotion ? 1 : 1.6)
        .opacity(stamped || reduceMotion ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.45).delay(0.15), value: stamped)
        .sensoryFeedback(.impact(weight: .medium), trigger: stamped)
        .accessibilityHidden(true)
    }

    private func tile(_ title: String, _ value: String, _ symbol: String, tint: Color = Palette.ink) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(tint == Palette.ink ? Palette.muted : tint)
            Text(value).font(.system(.headline, design: .rounded)).monospacedDigit().foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }
}

struct MilestoneLine: View {
    @Environment(SpendStore.self) private var store
    let value: Double
    let currency: String
    @AppStorage("capitalGoal") private var goal = 0.0

    var body: some View {
        if goal > value, value >= 0 {
            VStack(alignment: .leading, spacing: DS.s4) {
                RulerBar(fraction: (value) / max(goal, 0.0001)).tint(Palette.accent)
                Text(String(localized: "До цели \(Money.short(goal, currency)) осталось \(Money.format(goal - value, currency))"))
                    .font(.caption).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
            }
            .padding(.top, DS.s4)
        } else if value >= 100 {
            let step = pow(10, floor(log10(value))) / 2
            let next = (floor(value / step) + 1) * step
            let prev = next - step
            VStack(alignment: .leading, spacing: DS.s4) {
                RulerBar(fraction: (value - prev) / max(step, 0.0001)).tint(Palette.accent)
                Text(String(localized: "До \(Money.short(next, currency)) осталось \(Money.format(next - value, currency))"))
                    .font(.caption).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                    // Новая строка при каждом изменении суммы: без этого подпись могла остаться от прежнего капитала.
                    .id(value)
            }
            .padding(.top, DS.s4)
        }
    }
}

struct TimeZoneTripPrompt: ViewModifier {
    @Environment(SpendStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("lastTimeZone") private var last = ""
    @State private var ask = false
    @State private var city = ""

    func body(content: Content) -> some View {
        content
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                let id = TimeZone.current.identifier
                if last.isEmpty { last = id; return }
                guard last != id else { return }
                last = id
                guard store.data.activeTrip == nil else { return }
                city = (id.split(separator: "/").last.map(String.init) ?? id).replacingOccurrences(of: "_", with: " ")
                ask = true
            }
            .alert(String(localized: "Вы в другом часовом поясе"), isPresented: $ask) {
                Button(String(localized: "Начать поездку")) {
                    let name = city
                    store.change { d in
                        d.trips.append(Trip(name: name, start: Date(), end: Cal.current.date(byAdding: .day, value: 7, to: Date()) ?? Date(), currency: d.base))
                    }
                    store.show(String(localized: "Поездка начата. Срок и бюджет — в разделе «Поездки»"), symbol: "airplane")
                }
                Button(String(localized: "Не сейчас"), role: .cancel) {}
            } message: {
                Text(String(localized: "Похоже, вы в поездке: \(city). Начать её, чтобы траты собирались отдельно?"))
            }
    }
}

// MARK: - Волна 19

/// Поиск понимает «больше 100», «меньше 10» и «подписки», остальное ищется как текст.
enum SmartQuery {
    case over(Double), under(Double), subscriptions, text

    static var overWord: String { String(localized: "больше") }
    static var underWord: String { String(localized: "меньше") }
    static var subsWord: String { String(localized: "подписки") }
    static var examples: [String] { ["\(overWord) 100", "\(underWord) 10", subsWord] }

    private static func number(_ s: Substring) -> Double? {
        Double(s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".").filter { $0.isNumber || $0 == "." })
    }

    static func parse(_ q: String) -> SmartQuery {
        let over = overWord.lowercased(), under = underWord.lowercased()
        if q == subsWord.lowercased() { return .subscriptions }
        if q.hasPrefix(">"), let n = number(q.dropFirst()) { return .over(n) }
        if q.hasPrefix("<"), let n = number(q.dropFirst()) { return .under(n) }
        if q.hasPrefix(over + " "), let n = number(q.dropFirst(over.count)) { return .over(n) }
        if q.hasPrefix(under + " "), let n = number(q.dropFirst(under.count)) { return .under(n) }
        return .text
    }

    /// nil — обычный текстовый поиск.
    func match(_ t: Txn, _ d: AppData) -> Bool? {
        switch self {
        case .over(let n): return d.baseAmount(t) > n
        case .under(let n): return d.baseAmount(t) < n
        case .subscriptions: return t.source == .recurring
        case .text: return nil
        }
    }
}

extension SpendStore {
    func makeRecurring(_ t: Txn) {
        let name = data.title(of: t)
        guard !data.recurring.contains(where: { $0.name == name && abs($0.amount - t.amount) < 0.01 }) else {
            show(String(localized: "Такой платёж уже есть"), symbol: "arrow.triangle.2.circlepath")
            return
        }
        let next = Cal.current.date(byAdding: .month, value: 1, to: t.date) ?? Date()
        change { d in
            d.recurring.append(RecurringPayment(name: name, kind: t.kind, amount: t.amount, currency: t.currency,
                                                categoryID: t.categoryID, accountID: t.accountID, nextDate: max(next, Date())))
        }
        show(String(localized: "Будет повторяться каждый месяц"), symbol: "arrow.triangle.2.circlepath")
    }
}

// MARK: - Волна 20

struct PriceChangeCard: View {
    @Environment(SpendStore.self) private var store
    let change: AppData.PriceChange
    var onDone: () -> Void

    var body: some View {
        let up = change.new > change.old
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(up ? String(localized: "Платёж подорожал") : String(localized: "Платёж подешевел"), systemImage: up ? "arrow.up.right.circle" : "arrow.down.right.circle")
                .font(.caption.weight(.semibold)).foregroundStyle(up ? Palette.coral : Palette.income)
            Text(change.name).font(.headline).lineLimit(1)
            Text(String(localized: "Было \(Money.format(change.old, change.currency)), последнее списание — \(Money.format(change.new, change.currency))"))
                .font(.subheadline).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
            if up {
                Text(String(localized: "За год это на \(Money.format((change.new - change.old) * 12, change.currency)) больше"))
                    .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            }
            AdaptiveRow {
                Button {
                    store.change { d in if let i = d.recurring.firstIndex(where: { $0.id == change.id }) { d.recurring[i].amount = change.new } }
                    store.show(String(localized: "Сумма платежа обновлена"), symbol: "arrow.triangle.2.circlepath")
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Обновить сумму")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Palette.control).foregroundStyle(Palette.onControl)
                Button {
                    AppData.keepPrice(change)
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Оставить как было")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.bordered).tint(Palette.muted)
            }
        }
        .card()
    }
}

/// Живой мини-экран на карточке знакомства: фраза печатается сама, кольцо заполняется.
struct OnboardingDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let index: Int
    let color: Color
    let active: Bool
    @State private var typed = 0
    @State private var fill = 0.0

    private var phrase: String { String(localized: "кофе 4,50") }

    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.12)).frame(width: 190, height: 190)
            switch index {
            case 0:
                VStack(spacing: DS.s10) {
                    HStack(spacing: DS.s2) {
                        Text(String(phrase.prefix(typed))).font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink)
                        Rectangle().fill(color).frame(width: 2, height: 22).opacity(typed < phrase.count ? 1 : 0)
                    }
                    .frame(minWidth: 150, minHeight: 44)
                    .padding(.horizontal, DS.s14)
                    .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(.surface))
                    HStack(spacing: DS.s6) {
                        demoChip("cup.and.saucer.fill", String(localized: "Кофе"))
                        demoChip("eurosign", "4,50")
                    }
                    .opacity(typed >= phrase.count ? 1 : 0)
                    .scaleEffect(typed >= phrase.count ? 1 : 0.8)
                    .animation(.spring(duration: 0.35), value: typed)
                }
            case 1:
                ZStack {
                    Circle().stroke(Palette.ink.opacity(0.1), lineWidth: 14).frame(width: 120, height: 120)
                    Circle().trim(from: 0, to: fill).stroke(color, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        .rotationEffect(.degrees(-90)).frame(width: 120, height: 120)
                    Text("\(Int((fill * 100).rounded()))%").font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit()
                        .contentTransition(.numericText())
                }
            default:
                Circle().fill(color.opacity(0.2)).frame(width: 128, height: 128)
                Image(systemName: "lock.shield.fill").font(.system(size: DS.fixed(54), weight: .semibold)).foregroundStyle(color)
                    .symbolEffect(.breathe, options: .repeat(.continuous))
            }
        }
        .accessibilityHidden(true)
        .task(id: active) {
            guard active else { return }
            if reduceMotion { typed = phrase.count; fill = 0.68; return }
            typed = 0; fill = 0
            if index == 0 {
                for i in 1...phrase.count {
                    try? await Task.sleep(nanoseconds: 110_000_000)
                    if Task.isCancelled { return }
                    typed = i
                }
            } else if index == 1 {
                try? await Task.sleep(nanoseconds: 200_000_000)
                withAnimation(.easeOut(duration: 1.1)) { fill = 0.68 }
            }
        }
    }

    private func demoChip(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
            .lineLimit(1).fixedSize()
            .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
            .background(Capsule().fill(color.opacity(0.25)))
    }
}

enum Countdown {
    static func text(_ date: Date) -> String {
        let n = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: date)).day ?? 0
        if n <= 0 { return String(localized: "сегодня") }
        if n == 1 { return String(localized: "завтра") }
        return String(localized: "через \(n) дн.")
    }
}


// MARK: - Крупный шрифт

/// Кнопки в ряд, а если при крупном шрифте не помещаются — столбиком.
struct AdaptiveRow<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: DS.s10) { content() }
            VStack(alignment: .leading, spacing: DS.s8) { content() }
        }
    }
}

/// Отладочный флаг -large: весь интерфейс с крупным шрифтом для снимков.
struct DebugTypeSize: ViewModifier {
    func body(content: Content) -> some View {
        if DebugFlags.args.contains("-large") { content.dynamicTypeSize(.accessibility1) } else { content }
    }
}


/// Живой образец главной: меняешь облик — кольцо и свет перекрашиваются на глазах.
/// Живое превью главной суммы: текущий вид (кольцо, орбита, частицы…) и акцентный цвет.
/// Меняется сразу, как только выбираете цвет или вид, — не нужно выходить на главную.
struct LookPreview: View {
    var accent: UInt32
    @Environment(SpendStore.self) private var store

    var body: some View {
        let tint = Palette.swatch(accent)
        let style = store.settings.heroStyle
        let glow = store.settings.glowStyle
        let balance = store.settings.heroValue == 1
        HStack(spacing: DS.s16) {
            ZStack {
                // То же свечение, что на главной, только уменьшенное — смена стиля видна сразу.
                HeroGlow(style: glow, tint: tint)
                    .scaleEffect(0.42)
                    .frame(width: 96, height: 96)
                    .id("glow\(glow)")
                    .transition(.opacity)
                if style == .number {
                    Image(systemName: "textformat.123").font(.title.weight(.bold)).foregroundStyle(tint)
                } else if style == .ring {
                    ProgressRing(progress: 0.62, lineWidth: 9, tint: tint, tint2: Color(uiColor: Palette.shift(accent, hue: 0.05, sat: 0.95, bri: 1)))
                        .padding(DS.s6)
                } else {
                    HeroVisual(style: style, progress: 0.62, tint: tint, tint2: Color(uiColor: Palette.shift(accent, hue: 0.05, sat: 0.95, bri: 1)))
                }
            }
            .frame(width: 96, height: 96)
            .id(style)
            .transition(.scale(scale: 0.8).combined(with: .opacity))
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(balance ? String(localized: "доступный баланс") : String(localized: "Осталось")).font(.caption).foregroundStyle(Palette.muted)
                    .contentTransition(.opacity)
                Text(Money.format(balance ? 3860 : 1240, store.data.base))
                    .contentTransition(.numericText()).font(.system(.title2, design: Prefs.fontDesign, weight: .bold)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.7)
                Text(style.title).font(.caption.weight(.semibold)).foregroundStyle(tint)
                    .contentTransition(.opacity)
            }
            Spacer(minLength: 0)
        }
        .padding(DS.s14)
        .background(
            RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                .fill(EllipticalGradient(colors: [tint.opacity(0.3), Palette.card], center: .topTrailing, startRadiusFraction: 0, endRadiusFraction: 1))
        )
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(tint.opacity(0.25)))
        .animation(DS.Motion.move, value: accent)
        .animation(.spring(duration: 0.4, bounce: 0.2), value: style)
        .animation(.snappy, value: glow)
        .animation(.snappy, value: balance)
        .accessibilityHidden(true)
    }
}
