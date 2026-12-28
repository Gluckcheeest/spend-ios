import Foundation

// MARK: - Поиск

extension AppData {
    var base: String { settings.baseCurrency }

    func category(_ id: String?) -> SpendCategory? {
        guard let id else { return nil }
        return categories.first { $0.id == id }
    }

    /// Категория верхнего уровня (для подкатегории — её родитель).
    func topCategory(_ id: String?) -> SpendCategory? {
        guard let c = category(id) else { return nil }
        if let p = c.parentID { return category(p) ?? c }
        return c
    }

    func account(_ id: UUID?) -> Account? {
        guard let id else { return nil }
        return accounts.first { $0.id == id }
    }

    var defaultAccount: Account? {
        accounts.first { $0.isDefault && !$0.isHidden } ?? accounts.first { !$0.isHidden } ?? accounts.first
    }

    var visibleAccounts: [Account] { accounts.filter { !$0.isHidden } }

    func topCategories(_ kind: TxKind) -> [SpendCategory] {
        categories.filter { $0.parentID == nil && $0.kind == kind }.sorted { $0.order < $1.order }
    }

    func children(of id: String) -> [SpendCategory] {
        categories.filter { $0.parentID == id }.sorted { $0.order < $1.order }
    }

    /// Ищет категорию по id или названию (для Siri и импорта).
    func matchCategory(_ text: String, kind: TxKind = .expense) -> SpendCategory? {
        let q = text.lowercased().trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return nil }
        if let c = categories.first(where: { $0.id == q }) { return c }
        let pool = categories.filter { $0.kind == kind }
        return pool.first { $0.name.lowercased() == q }
            ?? pool.first { $0.name.lowercased().hasPrefix(q) || q.hasPrefix($0.name.lowercased()) }
            ?? pool.first { $0.name.lowercased().contains(q) }
            ?? Keywords.category(for: q).flatMap { id in categories.first { $0.id == id } }
    }

    func title(of t: Txn) -> String {
        if t.kind == .transfer {
            return String(localized: "\(account(t.accountID)?.name ?? String(localized: "Счёт")) → \(account(t.toAccountID)?.name ?? String(localized: "Счёт"))")
        }
        if !t.merchant.isEmpty { return t.merchant }
        if let c = category(t.categoryID) { return c.name }
        if !t.note.isEmpty { return t.note }
        return String(localized: "Без категории")
    }

    func symbol(of t: Txn) -> String {
        if t.kind == .transfer { return "arrow.left.arrow.right" }
        return category(t.categoryID)?.symbol ?? "questionmark"
    }

    func color(of t: Txn) -> UInt32 {
        if t.kind == .transfer { return 0x94A3B8 }
        return category(t.categoryID)?.colorHex ?? 0x6B7280
    }
}

// MARK: - Деньги и балансы

extension AppData {
    func convert(_ amount: Double, from: String, to: String) -> Double {
        rates.convert(amount, from: from, to: to)
    }

    /// Сумма операции в основной валюте.
    func baseAmount(_ t: Txn) -> Double { convert(t.amount, from: t.currency, to: base) }

    func balance(of account: Account) -> Double {
        var b = account.initialBalance
        for t in txns {
            if t.accountID == account.id {
                let v = convert(t.amount, from: t.currency, to: account.currency)
                switch t.kind {
                case .income: b += v
                case .expense, .transfer: b -= v
                }
            }
            if t.kind == .transfer, t.toAccountID == account.id {
                b += t.toAmount ?? convert(t.amount, from: t.currency, to: account.currency)
            }
        }
        return b
    }

    /// «≈ 3,5 ч работы» для суммы в валюте code.
    func workHours(_ amount: Double, _ code: String) -> String? {
        guard let rate = settings.hourlyRate, rate > 0 else { return nil }
        let h = convert(amount, from: code, to: base) / rate
        if h < 1 { return String(localized: "≈ \(max(1, Int((h * 60).rounded()))) мин работы") }
        if h < 10 { return String(localized: "≈ \(String(format: "%.1f", h).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator)) ч работы") }
        let days = h / 8
        if days < 10 { return String(localized: "≈ \(Int(h.rounded())) ч работы") }
        return String(localized: "≈ \(Int(days.rounded())) раб. \(plural(Int(days.rounded()), String(localized: "день"), String(localized: "дня"), String(localized: "дней")))")
    }

    var netWorth: Double {
        accounts.filter { !$0.excludeFromNetWorth }.reduce(0) { $0 + convert(balance(of: $1), from: $1.currency, to: base) }
    }
}

// MARK: - Изменения (с записью в историю)

extension AppData {
    mutating func log(_ action: HistoryEvent.Action, type: String, title: String, amount: Double? = nil, currency: String? = nil, symbol: String, color: UInt32) {
        history.insert(HistoryEvent(action: action, objectType: type, title: title, amount: amount, currency: currency, symbol: symbol, colorHex: color), at: 0)
        if history.count > 1500 { history.removeLast(history.count - 1500) }
    }

    mutating func add(_ t: Txn) {
        var t = t
        applyRules(to: &t)
        // Идёт поездка с автопривязкой — трата попадает в неё.
        if t.tripID == nil, t.kind != .transfer, let trip = trips.first(where: { $0.autoAssign && $0.isActive && $0.paused != true }) { t.tripID = trip.id }
        if t.shared == nil, family.enabled, family.shareByDefault, t.kind != .transfer { t.shared = true }
        txns.append(t)
        log(.added, type: String(localized: "Транзакция"), title: title(of: t), amount: t.amount, currency: t.currency, symbol: symbol(of: t), color: color(of: t))
    }

    mutating func update(_ t: Txn) {
        guard let i = txns.firstIndex(where: { $0.id == t.id }) else { return add(t) }
        let old = txns[i]
        txns[i] = t
        // Ручная смена категории у продавца → правило на будущее.
        if !t.merchant.isEmpty, old.categoryID != t.categoryID, let cat = t.categoryID {
            learnRule(merchant: t.merchant, categoryID: cat)
        }
        log(.edited, type: String(localized: "Транзакция"), title: title(of: t), amount: t.amount, currency: t.currency, symbol: symbol(of: t), color: color(of: t))
    }

    mutating func deleteTxn(_ id: UUID) {
        guard let i = txns.firstIndex(where: { $0.id == id }) else { return }
        let t = txns.remove(at: i)
        log(.deleted, type: String(localized: "Транзакция"), title: title(of: t), amount: t.amount, currency: t.currency, symbol: symbol(of: t), color: color(of: t))
        if !history.isEmpty { history[0].txn = t }
    }

    mutating func learnRule(merchant: String, categoryID: String) {
        let key = merchant.lowercased().trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return }
        if let i = rules.firstIndex(where: { $0.contains.lowercased() == key }) {
            rules[i].categoryID = categoryID
        } else {
            rules.append(MerchantRule(contains: merchant, categoryID: categoryID))
        }
    }

    /// Подставляет категорию и счёт по правилам продавца, если они не заданы.
    func rule(for merchant: String) -> MerchantRule? {
        let m = merchant.lowercased()
        guard !m.isEmpty else { return nil }
        return rules.first { !$0.contains.isEmpty && m.contains($0.contains.lowercased()) }
    }

    mutating func applyRules(to t: inout Txn) {
        guard let r = rule(for: t.merchant) else { return }
        if t.categoryID == nil { t.categoryID = r.categoryID }
        if let a = r.accountID, account(a) != nil { t.accountID = a }
    }

    /// Записывает повторяющиеся платежи, день которых наступил. Возвращает число новых записей.
    @discardableResult
    mutating func postDueRecurring(now: Date = Date()) -> Int {
        var count = 0
        for i in recurring.indices where recurring[i].isActive {
            var guardCounter = 0
            while recurring[i].nextDate <= now && guardCounter < 60 {
                let r = recurring[i]
                // Плавающую сумму не угадываем: ждём, пока человек впишет, сколько пришло.
                if r.autoRecord && !r.isVariable {
                    add(Txn(kind: r.kind, amount: r.amount, currency: r.currency, accountID: r.accountID ?? defaultAccount?.id,
                            categoryID: r.categoryID, note: r.name, date: r.nextDate, source: .recurring))
                    count += 1
                } else {
                    recurring[i].unconfirmed = r.nextDate
                }
                addSplitDebts(for: r, charge: r.nextDate)
                recurring[i].nextDate = r.nextAfter(r.nextDate)
                // Разовый платёж и подписка с датой конца заканчиваются сами.
                if r.oneTime == true { recurring[i].isActive = false; break }
                if let end = r.endDate, recurring[i].nextDate > end { recurring[i].isActive = false; break }
                if r.isInstallment {
                    recurring[i].paidCount = (r.paidCount ?? 0) + 1
                    if (recurring[i].paymentsLeft ?? 1) == 0 { recurring[i].isActive = false; break }
                }
                guardCounter += 1
            }
        }
        return count
    }

    // MARK: Цены из чеков

    /// Запомнить позиции чека. Одна и та же позиция в тот же день в том же магазине не дублируется.
    mutating func logPrices(_ items: [(name: String, price: Double)], merchant: String, currency: String, date: Date) {
        let day = Cal.current.startOfDay(for: date)
        let shop = merchant.trimmingCharacters(in: .whitespaces)
        for it in items where it.price > 0 && it.name.count >= 2 {
            let key = PricePoint.key(it.name)
            guard !key.isEmpty, !key.allSatisfy(\.isNumber) else { continue }
            if prices.contains(where: { $0.key == key && $0.merchant == shop && Cal.current.isDate($0.date, inSameDayAs: day) }) { continue }
            prices.append(PricePoint(name: it.name.trimmingCharacters(in: .whitespaces), key: key, price: it.price, currency: currency, merchant: shop, date: date))
        }
        // Храним разумный объём: последние 5000 цен.
        if prices.count > 5000 { prices.removeFirst(prices.count - 5000) }
    }

    // MARK: Общая подписка

    /// Доля каждого: своя сумма или поровну на всех вместе со мной.
    func splitShare(_ r: RecurringPayment, _ p: SubShare) -> Double {
        if let a = p.amount, a > 0 { return a }
        let people = r.splitWith ?? []
        let fixed = people.compactMap { $0.amount }.filter { $0 > 0 }.reduce(0, +)
        let equal = people.filter { ($0.amount ?? 0) <= 0 }.count
        return max(0, (r.amount - fixed) / Double(equal + 1))
    }

    /// Моя доля после вычета остальных.
    func myShare(_ r: RecurringPayment) -> Double {
        guard let people = r.splitWith, !people.isEmpty else { return r.amount }
        return max(0, r.amount - people.reduce(0) { $0 + splitShare(r, $1) })
    }

    /// Долги участников за одно списание; повторно не создаются.
    mutating func addSplitDebts(for r: RecurringPayment, charge: Date) {
        guard let people = r.splitWith, !people.isEmpty, charge >= (r.splitSince ?? .distantFuture) else { return }
        let day = Cal.current.startOfDay(for: charge)
        for p in people {
            let exists = debts.contains { $0.subscriptionID == r.id && $0.period == day && $0.person == p.name }
            guard !exists else { continue }
            let share = (splitShare(r, p) * 100).rounded() / 100
            guard share > 0 else { continue }
            var debt = Debt(person: p.name, iOwe: false, amount: share, currency: r.currency, note: r.name, date: charge,
                            due: Cal.current.date(byAdding: .day, value: 7, to: charge))
            debt.subscriptionID = r.id
            debt.period = day
            debts.append(debt)
        }
    }

    /// Последнее списание подписки (начало текущего периода).
    func lastCharge(_ r: RecurringPayment) -> Date { r.previousBefore(r.nextDate) }

    /// Кто уже оплатил свою долю за последнее списание.
    func splitStatus(_ r: RecurringPayment) -> (paid: Int, total: Int, debts: [Debt]) {
        let day = Cal.current.startOfDay(for: lastCharge(r))
        let list = debts.filter { $0.subscriptionID == r.id && $0.period == day }
        return (list.filter { $0.closed || $0.left <= 0.005 }.count, list.count, list)
    }

    /// Включили делёж: доли за текущий период появляются сразу.
    mutating func syncSplit(_ id: UUID) {
        guard let i = recurring.firstIndex(where: { $0.id == id }) else { return }
        if recurring[i].splitWith?.isEmpty ?? true { recurring[i].splitSince = nil; return }
        let last = lastCharge(recurring[i])
        if recurring[i].splitSince == nil { recurring[i].splitSince = Cal.current.startOfDay(for: last) }
        if last <= Date() { addSplitDebts(for: recurring[i], charge: last) }
    }
}

// MARK: - Статистика

struct DaySum: Identifiable, Hashable {
    var day: Date
    var sum: Double
    var id: Date { day }
}

struct CategorySum: Identifiable, Hashable {
    var category: SpendCategory
    var sum: Double
    var id: String { category.id }
}

struct DayGroup: Identifiable, Hashable {
    var day: Date
    var items: [Txn]
    var id: Date { day }

    /// Операции по дням, свежие сверху.
    static func make(_ txns: [Txn]) -> [DayGroup] {
        let cal = Cal.current
        return Dictionary(grouping: txns) { cal.startOfDay(for: $0.date) }
            .map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }
}

enum Period: String, CaseIterable, Identifiable, Hashable {
    case day, week, last7, twoWeeks, month, last30, year, all, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .day: return String(localized: "День")
        case .week: return String(localized: "Неделя")
        case .last7: return String(localized: "7 дней")
        case .twoWeeks: return String(localized: "2 недели")
        case .month: return String(localized: "Месяц")
        case .last30: return String(localized: "30 дней")
        case .year: return String(localized: "Год")
        case .all: return String(localized: "Всё время")
        case .custom: return String(localized: "Свой период")
        }
    }
    /// Короткая подпись для сегмента.
    var short: String {
        switch self {
        case .day: return String(localized: "День")
        case .week: return String(localized: "Нед.")
        case .last7: return String(localized: "7 дн.")
        case .twoWeeks: return String(localized: "2 нед.")
        case .month: return String(localized: "Мес.")
        case .last30: return String(localized: "30 дн.")
        case .year: return String(localized: "Год")
        case .all: return String(localized: "Всё")
        case .custom: return String(localized: "Свой")
        }
    }
    /// Можно ли листать стрелками.
    var shiftable: Bool { self != .all && self != .custom }

    func interval(containing date: Date) -> DateInterval {
        let cal = Cal.current
        switch self {
        case .day: return cal.dateInterval(of: .day, for: date) ?? DateInterval(start: date, duration: 86_400)
        case .week: return cal.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: date, duration: 7 * 86_400)
        case .twoWeeks:
            let w = cal.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: date, duration: 7 * 86_400)
            return DateInterval(start: cal.date(byAdding: .day, value: -7, to: w.start) ?? w.start, end: w.end)
        case .month: return cal.dateInterval(of: .month, for: date) ?? DateInterval(start: date, duration: 30 * 86_400)
        case .last30, .last7:
            let end = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: date)) ?? date
            return DateInterval(start: cal.date(byAdding: .day, value: self == .last7 ? -7 : -30, to: end) ?? date, end: end)
        case .year: return cal.dateInterval(of: .year, for: date) ?? DateInterval(start: date, duration: 365 * 86_400)
        case .all, .custom:
            return DateInterval(start: Date(timeIntervalSince1970: 946_684_800), end: cal.date(byAdding: .year, value: 1, to: Date()) ?? Date())
        }
    }

    func shift(_ date: Date, by n: Int) -> Date {
        let cal = Cal.current
        switch self {
        case .day: return cal.date(byAdding: .day, value: n, to: date) ?? date
        case .week: return cal.date(byAdding: .weekOfYear, value: n, to: date) ?? date
        case .twoWeeks: return cal.date(byAdding: .weekOfYear, value: 2 * n, to: date) ?? date
        case .month: return cal.date(byAdding: .month, value: n, to: date) ?? date
        case .last30: return cal.date(byAdding: .day, value: 30 * n, to: date) ?? date
        case .last7: return cal.date(byAdding: .day, value: 7 * n, to: date) ?? date
        case .year: return cal.date(byAdding: .year, value: n, to: date) ?? date
        case .all, .custom: return date
        }
    }

    /// Единица столбиков на графике.
    var bucket: Calendar.Component {
        switch self {
        case .year, .all: return .month
        case .day: return .hour
        default: return .day
        }
    }

    func label(_ date: Date) -> String {
        switch self {
        case .day: return DayFormat.label(date)
        case .week, .twoWeeks, .last30, .last7:
            let i = interval(containing: date)
            return "\(DayFormat.dayMonth(i.start)) – \(DayFormat.dayMonth(i.end.addingTimeInterval(-1)))"
        case .month: return DayFormat.month(date)
        case .year: return "\(Cal.current.component(.year, from: date))"
        case .all: return String(localized: "Всё время")
        case .custom: return String(localized: "Свой период")
        }
    }
}

extension AppData {
    func items(in interval: DateInterval, kind: TxKind? = nil) -> [Txn] {
        txns.filter { t in
            guard interval.contains(t.date), t.date < interval.end, t.excluded != true else { return false }
            if let kind, t.kind != kind {
                // Перевод на счёт вне капитала — как расход, если так настроено.
                return kind == .expense && t.kind == .transfer && settings.transfersAsExpense && isOutflow(t)
            }
            return true
        }
    }

    /// Перевод уходит со счёта капитала на счёт вне капитала (или в никуда).
    func isOutflow(_ t: Txn) -> Bool {
        guard t.kind == .transfer else { return false }
        let from = account(t.accountID), to = account(t.toAccountID)
        return (from.map { !$0.excludeFromNetWorth } ?? true) && (to?.excludeFromNetWorth ?? true)
    }

    func total(_ kind: TxKind, in interval: DateInterval) -> Double {
        items(in: interval, kind: kind).reduce(0) { $0 + baseAmount($1) }
    }

    func spent(in interval: DateInterval) -> Double { total(.expense, in: interval) }
    func earned(in interval: DateInterval) -> Double { total(.income, in: interval) }

    var thisMonth: DateInterval { Period.month.interval(containing: Date()) }
    var today: DateInterval { Cal.current.dateInterval(of: .day, for: Date()) ?? DateInterval(start: Date(), duration: 86_400) }

    var spentToday: Double { spent(in: today) }
    /// Потрачено за текущий бюджетный период (по умолчанию — календарный месяц).
    var spentThisMonth: Double {
        let ex = Set(settings.budgetExcluded)
        if ex.isEmpty { return spent(in: budgetSpan) }
        return items(in: budgetSpan, kind: .expense).filter { !ex.contains(topCategory($0.categoryID)?.id ?? "") }.reduce(0) { $0 + baseAmount($1) }
    }

    /// Бюджетный период с учётом настроек: неделя, 2 недели или месяц с выбранного числа.
    func budgetSpan(containing date: Date) -> DateInterval {
        span(containing: date, period: settings.budgetPeriod, startDay: settings.budgetStartDay)
    }

    func span(containing date: Date, period: BudgetPeriod, startDay: Int) -> DateInterval {
        let cal = Cal.current
        switch period {
        case .week:
            return Period.week.interval(containing: date)
        case .twoWeeks:
            let w = Period.week.interval(containing: date)
            let ref = Period.week.interval(containing: Date(timeIntervalSince1970: 1_704_067_200)).start
            let n = cal.dateComponents([.weekOfYear], from: ref, to: w.start).weekOfYear ?? 0
            let start = n % 2 == 0 ? w.start : (cal.date(byAdding: .day, value: -7, to: w.start) ?? w.start)
            return DateInterval(start: start, end: cal.date(byAdding: .day, value: 14, to: start) ?? w.end)
        case .month:
            let day = min(max(startDay, 1), 28)
            if day == 1 { return Period.month.interval(containing: date) }
            var c = cal.dateComponents([.year, .month], from: date)
            c.day = day
            var start = cal.startOfDay(for: cal.date(from: c) ?? date)
            if date < start { start = cal.date(byAdding: .month, value: -1, to: start) ?? start }
            return DateInterval(start: start, end: cal.date(byAdding: .month, value: 1, to: start) ?? start)
        case .payday:
            // От зарплаты до зарплаты: дни поступлений в категории «Зарплата».
            let days = Array(Set(txns.filter { $0.kind == .income && ($0.categoryID == "in.salary" || $0.categoryID?.hasPrefix("in.salary.") == true) }
                .map { cal.startOfDay(for: $0.date) })).sorted()
            guard let start = days.last(where: { $0 <= date }) else {
                return span(containing: date, period: .month, startDay: startDay)
            }
            if let next = days.first(where: { $0 > start }) { return DateInterval(start: start, end: next) }
            // Следующей зарплаты ещё нет: средний промежуток между прошлыми, иначе месяц.
            let gaps = zip(days.dropFirst(), days).map { $0.timeIntervalSince($1) }.suffix(6)
            let avg = gaps.isEmpty ? nil : gaps.reduce(0, +) / Double(gaps.count)
            var end = avg.map { start.addingTimeInterval(max(7 * 86_400, $0)) } ?? (cal.date(byAdding: .month, value: 1, to: start) ?? start)
            while end <= date { end = cal.date(byAdding: .day, value: 1, to: end) ?? date.addingTimeInterval(86_400) }
            return DateInterval(start: start, end: end)
        }
    }
    var budgetSpan: DateInterval { budgetSpan(containing: Date()) }

    /// Расходы по категориям верхнего уровня, по убыванию.
    func byCategory(_ kind: TxKind = .expense, in interval: DateInterval) -> [CategorySum] {
        var sums: [String: Double] = [:]
        for t in items(in: interval, kind: kind) {
            let key = topCategory(t.categoryID)?.id ?? "__none"
            sums[key, default: 0] += baseAmount(t)
        }
        let uncategorized = SpendCategory(id: "__none", name: String(localized: "Без категории"), symbol: "questionmark", colorHex: 0x6B7280)
        return sums.map { CategorySum(category: category($0.key) ?? uncategorized, sum: $0.value) }.sorted { $0.sum > $1.sum }
    }

    /// Траты по дням в интервале: день → сумма.
    func dailyExpenses(in interval: DateInterval) -> [Date: Double] {
        var d: [Date: Double] = [:]
        let cal = Cal.current
        for t in items(in: interval, kind: .expense) { d[cal.startOfDay(for: t.date), default: 0] += baseAmount(t) }
        return d
    }

    /// Последние 7 дней (включая сегодня): (день, сумма).
    var lastWeek: [DaySum] {
        let cal = Cal.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let daily = dailyExpenses(in: DateInterval(start: start, end: cal.date(byAdding: .day, value: 1, to: today) ?? today))
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            return DaySum(day: d, sum: daily[d] ?? 0)
        }
    }

    // MARK: Бюджет

    /// Бюджет на текущий период: с переносом остатка и за вычетом ближайших платежей, если включено.
    var budget: Double? {
        guard let b = settings.monthlyBudget, b > 0 else { return nil }
        var e = b
        let span = budgetSpan
        if settings.budgetRollover {
            let prev = budgetSpan(containing: span.start.addingTimeInterval(-1))
            if txns.contains(where: { $0.date < span.start }) { e += b - spent(in: prev) }
        }
        if settings.budgetIncludePlanned {
            e -= upcomingPayments(until: span.end).filter { $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) }
        }
        return e
    }

    var daysLeftInMonth: Int {
        let cal = Cal.current
        let end = budgetSpan.end
        return max(1, cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: end).day ?? 1)
    }

    /// Сколько можно тратить в день до конца периода: остаток бюджета минус счета, которые ещё придут,
    /// и минус то, что по плану надо отложить на цели с датой. Сегодняшние траты не вычитаются.
    var perDayAllowance: Double? { safeToSpend.map { max(0, $0.perDay) } }

    struct SafeSpend: Hashable {
        var left: Double
        var bills: Double
        var goals: Double
        var days: Int
        var perDay: Double { (left - bills - goals) / Double(max(1, days)) }
    }

    var safeToSpend: SafeSpend? {
        guard let b = budget else { return nil }
        let span = budgetSpan
        let left = b - (spentThisMonth - spentToday)
        // Если бюджет уже уменьшен на будущие платежи (настройка), второй раз не вычитаем.
        let bills = settings.budgetIncludePlanned ? 0 : upcomingPayments(until: span.end)
            .filter { $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) }
        var goals = 0.0
        let cal = Cal.current
        for g in self.goals where g.completedAt == nil && !g.isReached {
            guard let deadline = g.deadline, deadline > Date() else { continue }
            let before = g.contributions.filter { $0.date < span.start }.reduce(0) { $0 + $1.amount }
            let inSpan = g.contributions.filter { span.contains($0.date) }.reduce(0) { $0 + $1.amount }
            let months = max(1, (cal.dateComponents([.month], from: span.start, to: deadline).month ?? 0) + 1)
            let need = max(0, (g.target - before) / Double(months) - inSpan)
            goals += convert(need, from: g.currency, to: base)
        }
        return SafeSpend(left: left, bills: bills, goals: goals, days: daysLeftInMonth)
    }

    func limitSpent(_ categoryID: String, in interval: DateInterval) -> Double {
        items(in: interval, kind: .expense).filter { topCategory($0.categoryID)?.id == categoryID }.reduce(0) { $0 + baseAmount($1) }
    }

    /// Предупреждение после новой траты: лимит категории или бюджет месяца почти исчерпан.
    func limitWarning(after t: Txn) -> String? {
        guard t.kind == .expense else { return nil }
        let month = budgetSpan
        guard month.contains(t.date) else { return nil }
        let amount = baseAmount(t)
        if let top = topCategory(t.categoryID), let limit = settings.categoryLimits[top.id], limit > 0 {
            let now = limitSpent(top.id, in: month)
            let before = now - amount
            if before <= limit, now > limit { return String(localized: "Лимит «\(top.name)» превышен на \(Money.format(now - limit, base))") }
            if before < limit * 0.85, now >= limit * 0.85 { return String(localized: "«\(top.name)»: осталось \(Money.format(max(0, limit - now), base)) до лимита") }
        }
        if let b = budget {
            let now = spentThisMonth
            let before = now - amount
            if before <= b, now > b { return String(localized: "Бюджет месяца превышен") }
            if before < b * 0.9, now >= b * 0.9 { return String(localized: "Осталось \(Money.format(max(0, b - now), base)) до конца бюджета") }
        }
        return nil
    }

    // MARK: Выходные

    /// Пятница 18:00 … воскресенье 23:59 текущей (или ближайшей) недели.
    var weekendInterval: DateInterval {
        let cal = Cal.current
        let now = Date()
        var comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: now)
        comps.weekday = 6
        comps.hour = 18
        let friday = cal.date(from: comps) ?? now
        let monday = cal.date(byAdding: .hour, value: 54, to: friday) ?? now
        return DateInterval(start: friday, end: monday)
    }

    var isWeekendNow: Bool { weekendInterval.contains(Date()) }

    // MARK: Прогноз

    /// Прогноз трат на конец месяца: потрачено + темп последних 7 дней × оставшиеся дни + предстоящие платежи.
    var forecast: (total: Double, usual: Double?, upcoming: Double) {
        let cal = Cal.current
        let spentNow = spent(in: thisMonth)
        let weekStart = cal.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let pace = spent(in: DateInterval(start: weekStart, end: Date())) / 7
        let daysAfterToday = Double(max(0, (cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: thisMonth.end).day ?? 1) - 1))
        let upcoming = upcomingPayments(until: thisMonth.end).filter { $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) }
        let total = spentNow + pace * daysAfterToday + upcoming
        // «Обычно» — среднее трёх прошлых месяцев, где были траты.
        var past: [Double] = []
        for i in 1...3 {
            let d = Period.month.shift(Date(), by: -i)
            let s = spent(in: Period.month.interval(containing: d))
            if s > 0 { past.append(s) }
        }
        let usual = past.isEmpty ? nil : past.reduce(0, +) / Double(past.count)
        return (total, usual, upcoming)
    }

    /// Ближайшие платежи до даты (без записи).
    func upcomingPayments(until end: Date) -> [RecurringPayment] {
        var out: [RecurringPayment] = []
        for r in recurring where r.isActive {
            var d = r.nextDate
            var n = 0
            let limit = r.oneTime == true ? 1 : (r.paymentsLeft ?? 60)
            while d < end && n < min(60, limit) {
                if let last = r.endDate, d > last { break }
                var copy = r
                copy.nextDate = d
                out.append(copy)
                d = r.nextAfter(d)
                n += 1
            }
        }
        return out.sorted { $0.nextDate < $1.nextDate }
    }

    var subscriptionsMonthly: Double {
        recurring.filter { $0.isActive && $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) * $1.perMonthRate }
    }

    // MARK: Инсайты месяца

    struct MonthInsights {
        var maxDay: (day: Date, sum: Double)?
        var maxWeek: (start: Date, sum: Double)?
        var averageDay: Double
        var quietDays: Int
        var daysCounted: Int
    }

    func insights(for month: Date) -> MonthInsights {
        let cal = Cal.current
        let interval = Period.month.interval(containing: month)
        let daily = dailyExpenses(in: interval)
        let lastDay = min(Date(), interval.end.addingTimeInterval(-1))
        let counted = interval.start > Date() ? 0 : (cal.dateComponents([.day], from: interval.start, to: cal.startOfDay(for: lastDay)).day ?? 0) + 1
        let total = daily.values.reduce(0, +)
        var weeks: [Date: Double] = [:]
        for (d, s) in daily {
            let w = cal.dateInterval(of: .weekOfYear, for: d)?.start ?? d
            weeks[w, default: 0] += s
        }
        let maxDay = daily.max { $0.value < $1.value }.map { (day: $0.key, sum: $0.value) }
        let maxWeek = weeks.max { $0.value < $1.value }.map { (start: $0.key, sum: $0.value) }
        return MonthInsights(maxDay: maxDay, maxWeek: maxWeek,
                             averageDay: counted > 0 ? total / Double(counted) : 0,
                             quietDays: max(0, counted - daily.filter { $0.value > 0 }.count),
                             daysCounted: counted)
    }

    // MARK: Инсайты любого периода

    struct UnusualCategory: Identifiable, Hashable {
        var category: SpendCategory
        var sum: Double
        var usual: Double
        var id: String { category.id }
        var ratio: Double { usual > 0 ? sum / usual : 0 }
    }

    struct CumPoint: Identifiable, Hashable {
        var day: Int
        var value: Double
        var series: String
        var id: String { "\(series)-\(day)" }
    }

    struct PeriodInsights {
        var spent: Double
        var previous: Double
        var averageDay: Double
        var count: Int
        var biggestExpense: Txn?
        var biggestIncome: Txn?
        var weekendShare: Double
        var frequent: SpendCategory?
        var frequentCount: Int
        var unusual: [UnusualCategory]
        var trend: Double? { previous > 0 ? (spent - previous) / previous : nil }
    }

    /// То же окно до текущего: для сравнения с прошлым периодом.
    func previousInterval(_ i: DateInterval) -> DateInterval {
        DateInterval(start: i.start.addingTimeInterval(-i.duration), end: i.start)
    }

    func periodInsights(_ interval: DateInterval) -> PeriodInsights {
        let cal = Cal.current
        let all = items(in: interval)
        let exp = all.filter { $0.kind == .expense }
        let spentNow = exp.reduce(0) { $0 + baseAmount($1) }
        let prev = spent(in: previousInterval(interval))
        let end = min(Date(), interval.end)
        let days = max(1, (cal.dateComponents([.day], from: cal.startOfDay(for: interval.start), to: end).day ?? 0) + (end < interval.end ? 1 : 0))
        let weekend = exp.filter { cal.isDateInWeekend($0.date) }.reduce(0) { $0 + baseAmount($1) }
        let counts = Dictionary(grouping: exp) { topCategory($0.categoryID)?.id ?? "" }.mapValues(\.count)
        let freq = counts.filter { !$0.key.isEmpty }.max { $0.value < $1.value }
        // Необычные: категория в 1,5 раза выше среднего за три прошлых таких же окна.
        var unusual: [UnusualCategory] = []
        if interval.duration < 400 * 86_400 {
            let nowBy = byCategory(.expense, in: interval)
            var past: [String: Double] = [:]
            var w = interval
            for _ in 0..<3 {
                w = previousInterval(w)
                for c in byCategory(.expense, in: w) { past[c.category.id, default: 0] += c.sum / 3 }
            }
            unusual = nowBy.compactMap { c in
                let u = past[c.category.id] ?? 0
                return u > 5 && c.sum > u * 1.5 && c.sum - u > 10 ? UnusualCategory(category: c.category, sum: c.sum, usual: u) : nil
            }
            .sorted { $0.sum - $0.usual > $1.sum - $1.usual }
        }
        return PeriodInsights(
            spent: spentNow, previous: prev, averageDay: spentNow / Double(days), count: all.count,
            biggestExpense: exp.max { baseAmount($0) < baseAmount($1) },
            biggestIncome: all.filter { $0.kind == .income }.max { baseAmount($0) < baseAmount($1) },
            weekendShare: spentNow > 0 ? weekend / spentNow : 0,
            frequent: freq.flatMap { category($0.key) }, frequentCount: freq?.value ?? 0,
            unusual: Array(unusual.prefix(3)))
    }

    /// Накопительные траты по дням: этот месяц против прошлого.
    func cumulative(month: Date) -> [CumPoint] {
        let cal = Cal.current
        let now = Period.month.interval(containing: month)
        let before = Period.month.interval(containing: cal.date(byAdding: .month, value: -1, to: month) ?? month)
        var out: [CumPoint] = []
        for (iv, name, limitToToday) in [(before, "prev", false), (now, "now", true)] {
            let daily = dailyExpenses(in: iv)
            let count = cal.range(of: .day, in: .month, for: iv.start)?.count ?? 30
            var acc = 0.0
            for d in 1...count {
                guard let date = cal.date(byAdding: .day, value: d - 1, to: iv.start) else { continue }
                if limitToToday && date > Date() { break }
                acc += daily[cal.startOfDay(for: date)] ?? 0
                out.append(CumPoint(day: d, value: acc, series: name))
            }
        }
        return out
    }

    // MARK: Оценка финансов (0–10)

    struct Score {
        var value: Int
        var title: String
        var tip: String
    }

    var score: Score {
        var points = 5.0
        let earned = self.earned(in: thisMonth)
        let spent = self.spent(in: thisMonth)
        if earned > 0 {
            let rate = (earned - spent) / earned
            points += max(-3, min(3, rate * 10))
        }
        if let b = budget { points += spent <= b * Double(Cal.current.component(.day, from: Date())) / 30 ? 1.5 : -1.5 }
        if !goals.isEmpty { points += 0.5 }
        if subscriptionsMonthly > 0, earned > 0, subscriptionsMonthly / earned > 0.15 { points -= 1 }
        let v = Int(max(0, min(10, points)).rounded())
        let title = v >= 8 ? String(localized: "Отлично") : v >= 6 ? String(localized: "Хорошо") : v >= 4 ? String(localized: "Нормально") : String(localized: "Требует внимания")
        let tip: String
        if earned == 0 { tip = String(localized: "Добавьте доход, чтобы оценка стала точной.") }
        else if budget == nil { tip = String(localized: "Следующий шаг: задать бюджет на месяц.") }
        else if goals.isEmpty { tip = String(localized: "Следующий шаг: создать резервный фонд.") }
        else if spent > earned { tip = String(localized: "Траты больше дохода — посмотрите крупные категории.") }
        else { tip = String(localized: "Так держать: вы тратите меньше, чем зарабатываете.") }
        return Score(value: v, title: title, tip: tip)
    }
}

// MARK: - Ключевые слова для угадывания категории

enum Keywords {
    static let map: [(words: [String], category: String)] = [
        // Питомцы — раньше общих слов («стрижка», «страховка», «лекарства»), чтобы трата на собаку не ушла в свою категорию.
        (["груминг", "grooming", "toaletaj", "тримминг", "стрижка собак", "стрижка кош"], "pets.grooming"),
        (["наполнител", "cat litter", "litter", "arena para gatos", "litière", "litieră", "litiera", "толтырғыш"], "pets.litter"),
        (["лакомств", "pet treats", "dog treats", "cat treats", "snacks para perros", "friandises", "recompense caini", "смаколик"], "pets.treats"),
        (["от блох", "от клещ", "антипаразит", "глистогон", "flea", "tick treatment", "dewormer", "antiparazitar", "bravecto", "simparica", "nexgard", "frontline"], "pets.meds"),
        (["кинолог", "дрессировк", "dog training", "adiestramiento", "éducation canine", "dresaj", "дресирув"], "pets.training"),
        (["зоогостиниц", "передержк", "догситтер", "dog sitter", "pet sitter", "pet hotel", "dog walker", "выгул собак", "guardería canina", "pension pour chien", "pensiune caini"], "pets.boarding"),
        (["страховка питомц", "страховка собак", "страховка кош", "pet insurance", "seguro mascota", "assurance chien", "assurance chat", "asigurare animal"], "pets.insurance"),
        (["игрушка для собак", "игрушка для кош", "dog toy", "cat toy", "juguete perro", "jouet chien", "jucarie caine", "jucărie câine"], "pets.toys"),
        (["поводок", "ошейник", "лежанк", "переноск", "когтеточк", "leash", "collar", "pet bed", "cat tree", "correa", "laisse", "lesă", "lesa", "повідець", "нашийник"], "pets.supplies"),
        (["корм", "pet food", "dog food", "cat food", "royal canin", "purina", "whiskas", "pedigree", "felix", "acana", "orijen", "pienso", "croquettes", "hrană pentru", "hrana pentru"], "pets.food"),
        (["zooplus", "fressnapf", "animax", "petmart", "maxi pet", "зоомагазин", "зоотовар", "pet shop", "tienda de mascotas", "animalerie", "зоодүкен"], "pets"),
        (["аренда авто", "прокат авто", "car rental", "rent a car", "hertz", "avis", "sixt", "inchirieri auto"], "transport.rental"),
        (["кофе", "coffee", "латте", "капучино", "starbucks", "кофейня", "café", "cafe con", "latte", "espresso", "кава", "кавʼярня", "кофе", "кофе-", "капучіно", "cafea", "cafenea"], "cafe.coffee"),
        (["бар", "пиво", "вино", "коктейль", "beer", "pub", "bar", "cerveza", "bière", "biere", "vin ", "пиво", "сыра", "шарап", "bere", "vin"], "cafe.bar"),
        (["glovo", "bolt food", "доставк", "wolt", "tazz", "delivery", "livraison", "entrega", "доставка", "жеткізу", "livrare"], "cafe.delivery"),
        (["кафе", "ресторан", "обед", "ужин", "завтрак", "пицц", "суши", "бургер", "mcdonald", "kfc", "restaurant", "lunch", "dinner", "breakfast", "restaurante", "comida", "déjeuner", "dejeuner", "dîner", "resto", "обід", "вечеря", "сніданок", "ресторан", "түскі ас", "кешкі ас", "мейрамхана", "pizza", "sushi", "burger", "prânz", "pranz", "cină", "cina", "mic dejun"], "cafe"),
        (["продукт", "магазин", "супермаркет", "lidl", "kaufland", "carrefour", "mega image", "auchan", "profi", "penny", "еда", "grocer", "supermarket", "groceries", "supermercado", "mercado", "épicerie", "courses", "supermarché", "продукти", "супермаркет", "азық", "дүкен", "silpo", "сільпо", "атб", "magnum", "alimente", "cumpărături", "cumparaturi", "piață", "piata"], "food"),
        (["такси", "uber", "bolt", "yandex", "taxi", "таксі", "такси"], "transport.taxi"),
        (["бензин", "топливо", "заправк", "petrom", "omv", "mol", "rompetrol", "lukoil", "fuel", "gas station", "petrol", "gasolina", "essence", "carburant", "пальне", "бензин", "жанармай", "wog", "okko", "benzină", "benzina", "motorină", "motorina"], "transport.fuel"),
        (["метро", "автобус", "трамвай", "билет", "stb", "metrorex", "metro", "subway", "autobús", "bus ticket", "autobus", "métro", "tram", "квиток", "автобус", "метро", "билет", "metrou", "autobuz", "tramvai", "tren", "cfr"], "transport.public"),
        (["парковк", "parking", "aparcamiento", "stationnement", "парковка", "паркінг", "тұрақ", "parcare"], "transport.parking"),
        (["аренд", "квартир", "rent", "alquiler", "loyer", "оренда", "жалдау", "аренда", "chirie"], "home.rent"),
        (["свет", "газ", "вода", "коммунал", "enel", "engie", "electrica", "electric", "water bill", "luz", "agua", "électricité", "комуналь", "світло", "коммуналдық", "utilități", "utilitati", "curent", "gaz", "apă", "intretinere", "întreținere"], "home.utilities"),
        (["netflix", "spotify", "youtube", "apple", "icloud", "подписк", "chatgpt", "claude", "abonament"], "bills.subs"),
        (["телефон", "интернет", "связь", "orange", "vodafone", "digi", "phone", "internet", "teléfono", "téléphone", "мобільн", "kyivstar", "київстар", "beeline", "kcell", "tele2", "activ", "telefon"], "bills.phone"),
        (["одежд", "zara", "h&m", "обув", "кроссовк", "clothes", "shoes", "ropa", "zapatos", "vêtements", "chaussures", "одяг", "взуття", "киім", "аяқ киім", "haine", "pantofi", "adidași", "adidasi"], "shopping.clothes"),
        (["emag", "техник", "наушник", "iphone", "ноутбук", "electronics", "laptop", "headphones", "rozetka", "розетка", "technodom", "sulpak", "electronice", "altex", "flanco"], "shopping.tech"),
        (["аптек", "витамин", "vitamin", "лекарств", "catena", "dona", "sensiblu", "help net", "pharmacy", "farmacia", "pharmacie", "аптека", "дәріхана", "ліки", "farmacie", "medicamente"], "health.pharmacy"),
        (["психолог", "психотерап", "therapy", "therapist", "psycholog", "психолог", "terapie"], "health.mental"),
        (["стрижк", "барбер", "парикмахер", "haircut", "barber", "peluquer", "coiffeur", "frizer", "перукар"], "health.haircut"),
        (["ветеринар", "vet clinic", "veterinar", "vétérinaire", "veterinario"], "pets.vet"),
        (["спорт", "зал", "фитнес", "gym", "бассейн", "падел", "fitness", "gimnasio", "salle de sport", "спортзал", "фітнес", "sală", "sala"], "health.sport"),
        (["врач", "клиник", "стоматолог", "анализ", "doctor", "dentist", "médico", "médecin", "лікар", "дантист", "дәрігер", "medic", "clinică", "clinica", "analize"], "health"),
        (["кино", "концерт", "игр", "steam", "playstation", "театр", "cinema", "movie", "cine", "cinéma", "кіно", "концерт", "театр", "film", "concert", "teatru", "joc"], "fun"),
        (["отель", "авиа", "самолёт", "самолет", "booking", "airbnb", "wizz", "ryanair", "hotel", "flight", "vuelo", "vol ", "hôtel", "готель", "квитки", "отель", "ұшақ", "қонақүй", "zbor", "bilet de avion", "vacanță", "vacanta", "călătorie", "calatorie"], "travel"),
        (["курс", "книг", "учёб", "учеб", "школ", "course", "book", "libro", "livre", "курси", "книга", "кітап", "оқу", "curs", "carte", "cărți", "școală", "scoala"], "edu"),
        (["подарок", "подарки", "цветы", "gift", "regalo", "cadeau", "подарунок", "сыйлық", "квіти", "гүл", "cadou", "cadouri", "flori"], "gifts"),
        (["корм", "ветеринар", "собак", "кошк", "pet", "pet food", "vet", "mascota", "veterinario", "vétérinaire", "корм", "ветеринар", "мысық", "câine", "caine", "pisică", "pisica", "veterinar"], "pets"),
        (["комисси", "налог", "штраф", "fee", "tax", "comisión", "impuesto", "frais", "impôt", "комісія", "податок", "штраф", "салық", "comision", "taxă", "taxa", "impozit"], "fees"),
        (["зарплат", "salary", "аванс", "salary", "paycheck", "salario", "sueldo", "salaire", "зарплата", "зарплатня", "жалақы", "salariu", "avans"], "in.salary"),
    ]

    static func category(for text: String) -> String? {
        let t = text.lowercased()
        return map.first { entry in entry.words.contains { t.contains($0) } }?.category
    }
}
