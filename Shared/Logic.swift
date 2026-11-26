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
                b += convert(t.amount, from: t.currency, to: account.currency)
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
                if r.autoRecord {
                    add(Txn(kind: r.kind, amount: r.amount, currency: r.currency, accountID: r.accountID ?? defaultAccount?.id,
                            categoryID: r.categoryID, note: r.name, date: r.nextDate, source: .recurring))
                    count += 1
                }
                recurring[i].nextDate = r.interval.next(after: r.nextDate)
                guardCounter += 1
            }
        }
        return count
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
        let cal = Calendar.current
        return Dictionary(grouping: txns) { cal.startOfDay(for: $0.date) }
            .map { DayGroup(day: $0.key, items: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.day > $1.day }
    }
}

enum Period: String, CaseIterable, Identifiable, Hashable {
    case week, month, year
    var id: String { rawValue }
    var title: String {
        switch self {
        case .week: return String(localized: "Неделя")
        case .month: return String(localized: "Месяц")
        case .year: return String(localized: "Год")
        }
    }
    var component: Calendar.Component {
        switch self {
        case .week: return .weekOfYear
        case .month: return .month
        case .year: return .year
        }
    }

    func interval(containing date: Date) -> DateInterval {
        Calendar.current.dateInterval(of: component, for: date) ?? DateInterval(start: date, duration: 86_400)
    }

    func shift(_ date: Date, by n: Int) -> Date {
        Calendar.current.date(byAdding: component, value: n, to: date) ?? date
    }

    func label(_ date: Date) -> String {
        switch self {
        case .week:
            let i = interval(containing: date)
            return "\(DayFormat.dayMonth(i.start)) – \(DayFormat.dayMonth(i.end.addingTimeInterval(-1)))"
        case .month: return DayFormat.month(date)
        case .year: return "\(Calendar.current.component(.year, from: date))"
        }
    }
}

extension AppData {
    func items(in interval: DateInterval, kind: TxKind? = nil) -> [Txn] {
        txns.filter { interval.contains($0.date) && $0.date < interval.end && (kind == nil || $0.kind == kind) }
    }

    func total(_ kind: TxKind, in interval: DateInterval) -> Double {
        items(in: interval, kind: kind).reduce(0) { $0 + baseAmount($1) }
    }

    func spent(in interval: DateInterval) -> Double { total(.expense, in: interval) }
    func earned(in interval: DateInterval) -> Double { total(.income, in: interval) }

    var thisMonth: DateInterval { Period.month.interval(containing: Date()) }
    var today: DateInterval { Calendar.current.dateInterval(of: .day, for: Date()) ?? DateInterval(start: Date(), duration: 86_400) }

    var spentToday: Double { spent(in: today) }
    var spentThisMonth: Double { spent(in: thisMonth) }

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
        let cal = Calendar.current
        for t in items(in: interval, kind: .expense) { d[cal.startOfDay(for: t.date), default: 0] += baseAmount(t) }
        return d
    }

    /// Последние 7 дней (включая сегодня): (день, сумма).
    var lastWeek: [DaySum] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -6, to: today) ?? today
        let daily = dailyExpenses(in: DateInterval(start: start, end: cal.date(byAdding: .day, value: 1, to: today) ?? today))
        return (0..<7).compactMap { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return nil }
            return DaySum(day: d, sum: daily[d] ?? 0)
        }
    }

    // MARK: Бюджет

    var budget: Double? { settings.monthlyBudget.flatMap { $0 > 0 ? $0 : nil } }

    var daysLeftInMonth: Int {
        let cal = Calendar.current
        let end = thisMonth.end
        return max(1, cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: end).day ?? 1)
    }

    /// Сколько можно тратить в день до конца месяца (с учётом уже потраченного сегодня).
    var perDayAllowance: Double? {
        guard let b = budget else { return nil }
        let spentBeforeToday = spentThisMonth - spentToday
        return max(0, (b - spentBeforeToday) / Double(daysLeftInMonth))
    }

    func limitSpent(_ categoryID: String, in interval: DateInterval) -> Double {
        items(in: interval, kind: .expense).filter { topCategory($0.categoryID)?.id == categoryID }.reduce(0) { $0 + baseAmount($1) }
    }

    /// Предупреждение после новой траты: лимит категории или бюджет месяца почти исчерпан.
    func limitWarning(after t: Txn) -> String? {
        guard t.kind == .expense else { return nil }
        let month = thisMonth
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
        let cal = Calendar.current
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
        let cal = Calendar.current
        let spentNow = spentThisMonth
        let weekStart = cal.date(byAdding: .day, value: -7, to: Date()) ?? Date()
        let pace = spent(in: DateInterval(start: weekStart, end: Date())) / 7
        let daysAfterToday = Double(max(0, daysLeftInMonth - 1))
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
            while d < end && n < 60 {
                var copy = r
                copy.nextDate = d
                out.append(copy)
                d = r.interval.next(after: d)
                n += 1
            }
        }
        return out.sorted { $0.nextDate < $1.nextDate }
    }

    var subscriptionsMonthly: Double {
        recurring.filter { $0.isActive && $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: base) * $1.interval.perMonth }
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
        let cal = Calendar.current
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

    // MARK: Оценка финансов (0–10)

    struct Score {
        var value: Int
        var title: String
        var tip: String
    }

    var score: Score {
        var points = 5.0
        let earned = self.earned(in: thisMonth)
        let spent = spentThisMonth
        if earned > 0 {
            let rate = (earned - spent) / earned
            points += max(-3, min(3, rate * 10))
        }
        if let b = budget { points += spent <= b * Double(Calendar.current.component(.day, from: Date())) / 30 ? 1.5 : -1.5 }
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
        (["кофе", "coffee", "латте", "капучино", "starbucks", "кофейня", "café", "cafe con", "latte", "espresso", "кава", "кавʼярня", "кофе", "кофе-", "капучіно"], "cafe.coffee"),
        (["бар", "пиво", "вино", "коктейль", "beer", "pub", "bar", "cerveza", "bière", "biere", "vin ", "пиво", "сыра", "шарап"], "cafe.bar"),
        (["glovo", "bolt food", "доставк", "wolt", "tazz", "delivery", "livraison", "entrega", "доставка", "жеткізу"], "cafe.delivery"),
        (["кафе", "ресторан", "обед", "ужин", "завтрак", "пицц", "суши", "бургер", "mcdonald", "kfc", "restaurant", "lunch", "dinner", "breakfast", "restaurante", "comida", "déjeuner", "dejeuner", "dîner", "resto", "обід", "вечеря", "сніданок", "ресторан", "түскі ас", "кешкі ас", "мейрамхана", "pizza", "sushi", "burger"], "cafe"),
        (["продукт", "магазин", "супермаркет", "lidl", "kaufland", "carrefour", "mega image", "auchan", "profi", "penny", "еда", "grocer", "supermarket", "groceries", "supermercado", "mercado", "épicerie", "courses", "supermarché", "продукти", "супермаркет", "азық", "дүкен", "silpo", "сільпо", "атб", "magnum"], "food"),
        (["такси", "uber", "bolt", "yandex", "taxi", "таксі", "такси"], "transport.taxi"),
        (["бензин", "топливо", "заправк", "petrom", "omv", "mol", "rompetrol", "lukoil", "fuel", "gas station", "petrol", "gasolina", "essence", "carburant", "пальне", "бензин", "жанармай", "wog", "okko"], "transport.fuel"),
        (["метро", "автобус", "трамвай", "билет", "stb", "metrorex", "metro", "subway", "autobús", "bus ticket", "autobus", "métro", "tram", "квиток", "автобус", "метро", "билет"], "transport.public"),
        (["парковк", "parking", "aparcamiento", "stationnement", "парковка", "паркінг", "тұрақ"], "transport.parking"),
        (["аренд", "квартир", "rent", "alquiler", "loyer", "оренда", "жалдау", "аренда"], "home.rent"),
        (["свет", "газ", "вода", "коммунал", "enel", "engie", "electrica", "electric", "water bill", "luz", "agua", "électricité", "комуналь", "світло", "коммуналдық"], "home.utilities"),
        (["netflix", "spotify", "youtube", "apple", "icloud", "подписк", "chatgpt", "claude"], "bills.subs"),
        (["телефон", "интернет", "связь", "orange", "vodafone", "digi", "phone", "internet", "teléfono", "téléphone", "мобільн", "kyivstar", "київстар", "beeline", "kcell", "tele2", "activ"], "bills.phone"),
        (["одежд", "zara", "h&m", "обув", "кроссовк", "clothes", "shoes", "ropa", "zapatos", "vêtements", "chaussures", "одяг", "взуття", "киім", "аяқ киім"], "shopping.clothes"),
        (["emag", "техник", "наушник", "iphone", "ноутбук", "electronics", "laptop", "headphones", "rozetka", "розетка", "technodom", "sulpak"], "shopping.tech"),
        (["аптек", "лекарств", "catena", "dona", "sensiblu", "help net", "pharmacy", "farmacia", "pharmacie", "аптека", "дәріхана", "ліки"], "health.pharmacy"),
        (["спорт", "зал", "фитнес", "gym", "бассейн", "падел", "fitness", "gimnasio", "salle de sport", "спортзал", "фітнес"], "health.sport"),
        (["врач", "клиник", "стоматолог", "анализ", "doctor", "dentist", "médico", "médecin", "лікар", "дантист", "дәрігер"], "health"),
        (["кино", "концерт", "игр", "steam", "playstation", "театр", "cinema", "movie", "cine", "cinéma", "кіно", "концерт", "театр"], "fun"),
        (["отель", "авиа", "самолёт", "самолет", "booking", "airbnb", "wizz", "ryanair", "hotel", "flight", "vuelo", "vol ", "hôtel", "готель", "квитки", "отель", "ұшақ", "қонақүй"], "travel"),
        (["курс", "книг", "учёб", "учеб", "школ", "course", "book", "libro", "livre", "курси", "книга", "кітап", "оқу"], "edu"),
        (["подарок", "подарки", "цветы", "gift", "regalo", "cadeau", "подарунок", "сыйлық", "квіти", "гүл"], "gifts"),
        (["корм", "ветеринар", "собак", "кошк", "pet", "pet food", "vet", "mascota", "veterinario", "vétérinaire", "корм", "ветеринар", "мысық"], "pets"),
        (["комисси", "налог", "штраф", "fee", "tax", "comisión", "impuesto", "frais", "impôt", "комісія", "податок", "штраф", "салық"], "fees"),
        (["зарплат", "salary", "аванс", "salary", "paycheck", "salario", "sueldo", "salaire", "зарплата", "зарплатня", "жалақы"], "in.salary"),
    ]

    static func category(for text: String) -> String? {
        let t = text.lowercased()
        return map.first { entry in entry.words.contains { t.contains($0) } }?.category
    }
}
