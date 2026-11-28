import Foundation

enum Stats {
    /// Медиана: один выброс не сдвигает «обычное» значение.
    static func median(_ values: [Double]) -> Double? {
        guard !values.isEmpty else { return nil }
        let s = values.sorted()
        let m = s.count / 2
        return s.count % 2 == 0 ? (s[m - 1] + s[m]) / 2 : s[m]
    }
}

extension AppData {
    /// Трата, которая повторяется каждый месяц почти в один день и почти на одну сумму.
    struct RecurringGuess: Identifiable, Hashable {
        var key: String
        var title: String
        var amount: Double
        var currency: String
        var categoryID: String?
        var accountID: UUID?
        var day: Int
        var next: Date
        var id: String { key }
    }

    static let dismissedGuessesKey = "dismissedRecurringGuesses"

    static func dismissGuess(_ key: String) {
        let ud = UserDefaults(suiteName: SharedStore.appGroup)
        let list = (ud?.stringArray(forKey: dismissedGuessesKey) ?? []) + [key]
        ud?.set(Array(Set(list)), forKey: dismissedGuessesKey)
    }

    var recurringGuesses: [RecurringGuess] {
        let cal = Cal.current
        guard let from = cal.date(byAdding: .day, value: -130, to: Date()) else { return [] }
        let dismissed = Set(UserDefaults(suiteName: SharedStore.appGroup)?.stringArray(forKey: Self.dismissedGuessesKey) ?? [])
        let known = recurring.map { $0.name.lowercased() }.filter { !$0.isEmpty }
        var groups: [String: [Txn]] = [:]
        for t in txns where t.kind == .expense && t.date >= from && t.source != .recurring && t.excluded != true {
            let name = (t.merchant.isEmpty ? t.note : t.merchant).trimmingCharacters(in: .whitespaces)
            guard name.count >= 2 else { continue }
            groups[name.lowercased() + "|" + t.currency, default: []].append(t)
        }
        var out: [RecurringGuess] = []
        for (key, list) in groups where list.count >= 3 && !dismissed.contains(key) {
            let name = String(key.split(separator: "|").first ?? "")
            if known.contains(where: { $0.contains(name) || name.contains($0) }) { continue }
            let months = Set(list.map { cal.dateComponents([.year, .month], from: $0.date) })
            guard months.count >= 3, months.count == list.count else { continue }
            guard let med = Stats.median(list.map(\.amount)), med > 0,
                  list.allSatisfy({ abs($0.amount - med) <= med * 0.1 }) else { continue }
            let days = list.map { cal.component(.day, from: $0.date) }
            guard let lo = days.min(), let hi = days.max(), hi - lo <= 4 else { continue }
            guard let last = list.max(by: { $0.date < $1.date }) else { continue }
            let title = last.merchant.isEmpty ? last.note : last.merchant
            var next = cal.date(byAdding: .month, value: 1, to: last.date) ?? Date()
            let today = cal.startOfDay(for: Date())
            var guardCount = 0
            while next < today && guardCount < 24 {
                next = cal.date(byAdding: .month, value: 1, to: next) ?? today
                guardCount += 1
            }
            out.append(RecurringGuess(key: key, title: title, amount: last.amount, currency: last.currency,
                                      categoryID: last.categoryID, accountID: last.accountID,
                                      day: Int(Stats.median(days.map(Double.init)) ?? Double(lo)),
                                      next: next))
        }
        return out.sorted { $0.amount > $1.amount }
    }

    /// Итог с человеком, если открытые долги идут в обе стороны. net > 0 — должны мне.
    struct DebtNet: Identifiable, Hashable {
        var person: String
        var currency: String
        var net: Double
        var id: String { person.lowercased() + "|" + currency }
    }

    var debtNets: [DebtNet] {
        struct Acc { var person: String; var currency: String; var toMe = 0.0; var mine = 0.0 }
        var m: [String: Acc] = [:]
        for x in debts where !x.closed {
            let p = x.person.trimmingCharacters(in: .whitespaces)
            let k = p.lowercased() + "|" + x.currency
            var a = m[k] ?? Acc(person: p, currency: x.currency)
            if x.iOwe { a.mine += x.left } else { a.toMe += x.left }
            m[k] = a
        }
        return m.values.filter { $0.toMe > 0.009 && $0.mine > 0.009 }
            .map { DebtNet(person: $0.person, currency: $0.currency, net: $0.toMe - $0.mine) }
            .sorted { $0.person < $1.person }
    }
}

extension AppData {
    /// Одно текущее дело для капсулы на главной. Нет дела — нет капсулы.
    enum Matter: Hashable {
        case overBudget(Double)
        case payment(name: String, amount: Double, currency: String, today: Bool)
        case overdueDebt(person: String, amount: Double, currency: String)

        var key: String {
            switch self {
            case .overBudget: return "budget"
            case .payment(let n, _, _, let t): return "pay|\(n)|\(t)"
            case .overdueDebt(let p, _, _): return "debt|\(p)"
            }
        }
    }

    var currentMatter: Matter? {
        if let b = budget {
            let over = spent(in: budgetSpan) - b
            if over > 0.5 { return .overBudget(over) }
        }
        let cal = Cal.current
        let today = cal.startOfDay(for: Date())
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        let soon = recurring.filter { $0.isActive && $0.kind == .expense }.sorted { $0.nextDate < $1.nextDate }
            .first { r in
                let day = cal.startOfDay(for: r.nextDate)
                return day >= today && day <= tomorrow
            }
        if let r = soon {
            return .payment(name: r.name, amount: r.amount, currency: r.currency, today: cal.isDateInToday(r.nextDate))
        }
        if let x = debts.first(where: { !$0.closed && ($0.due ?? .distantFuture) < today }) {
            return .overdueDebt(person: x.person, amount: x.left, currency: x.currency)
        }
        return nil
    }
}

/// Тег как маленький проект: бюджет и срок.
struct TagPlan: Codable, Hashable {
    var budget: Double? = nil
    var deadline: Date? = nil
}

extension AppData {
    /// Траты, похожие на привычку из трекера: по названию места, заметке или категории.
    func trackerMatches(_ t: AbstainTracker, from: Date) -> [Txn] {
        let key = t.name.lowercased().trimmingCharacters(in: .whitespaces)
        guard key.count >= 3 else { return [] }
        return txns.filter { x in
            guard x.kind == .expense, x.date >= from else { return false }
            if x.merchant.lowercased().contains(key) || x.note.lowercased().contains(key) { return true }
            let cat = category(x.categoryID)?.name.lowercased() ?? ""
            return cat.count >= 3 && (cat.contains(key) || key.contains(cat))
        }
    }

    /// Категория, где в этом месяце потрачено заметно больше обычного.
    struct Anomaly: Identifiable, Hashable {
        var categoryID: String
        var name: String
        var symbol: String
        var colorHex: UInt32
        var usual: Double
        var now: Double
        var id: String { categoryID }
    }

    static let onceKey = "anomalyOnce"
    static func anomalyStamp(_ id: String) -> String {
        let c = Cal.current.dateComponents([.year, .month], from: Date())
        return "\(id)|\(c.year ?? 0)-\(c.month ?? 0)"
    }
    static func markOnce(_ id: String) {
        let ud = UserDefaults(suiteName: SharedStore.appGroup)
        ud?.set(Array(Set((ud?.stringArray(forKey: onceKey) ?? []) + [anomalyStamp(id)])), forKey: onceKey)
    }

    var anomalies: [Anomaly] {
        let months: [DateInterval] = (1...3).map { Period.month.interval(containing: Period.month.shift(Date(), by: -$0)) }
        let once = Set(UserDefaults(suiteName: SharedStore.appGroup)?.stringArray(forKey: Self.onceKey) ?? [])
        let total = spent(in: thisMonth)
        guard total > 0 else { return [] }
        var out: [Anomaly] = []
        for c in categories where c.parentID == nil && c.kind == .expense && !once.contains(Self.anomalyStamp(c.id)) {
            let past = months.map { limitSpent(c.id, in: $0) }
            guard past.filter({ $0 > 0 }).count >= 2, let usual = Stats.median(past), usual > 0 else { continue }
            let now = limitSpent(c.id, in: thisMonth)
            if now > usual * 1.5 && now >= total * 0.05 {
                out.append(Anomaly(categoryID: c.id, name: c.name, symbol: c.symbol, colorHex: c.colorHex, usual: usual, now: now))
            }
        }
        return out.sorted { ($0.now - $0.usual) > ($1.now - $1.usual) }
    }
}

extension AppData {
    /// Убирает из названия продавца технические хвосты выписки: номера, маски карт, даты, служебные приставки.
    static func cleanMerchant(_ raw: String) -> String {
        let original = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        var s = original
        let patterns = [
            #"(?i)^(pos|pay|sq|sumup|paypal|izettle|purchase|card payment)\s*\*?\s+"#,
            #"\d{4}-\d{2}-\d{2}"#, #"\d{2}[./]\d{2}[./]\d{2,4}"#, #"\d{1,2}:\d{2}(:\d{2})?"#,
            #"[*#]+\s*\d+"#, #"\b\d{4,}\b"#,
            #"(?i)\b(created|changed|ref|id|trx|auth)\s*[:#]?\s*$"#
        ]
        for p in patterns { s = s.replacingOccurrences(of: p, with: " ", options: .regularExpression) }
        s = s.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: " *#-,.;:/|"))
        guard s.count >= 2 else { return original }
        if s.count > 4, s == s.uppercased(), s != s.lowercased() { s = s.capitalized }
        return s
    }
}

extension AppData {
    /// Регулярный платёж, по которому последнее списание отличается от записанной суммы.
    struct PriceChange: Identifiable, Hashable {
        var id: UUID
        var name: String
        var old: Double
        var new: Double
        var currency: String
        var stamp: String { "\(id.uuidString)|\(new)" }
    }

    static let keptPricesKey = "keptRecurringPrices"

    var priceChanges: [PriceChange] {
        let kept = Set(UserDefaults(suiteName: SharedStore.appGroup)?.stringArray(forKey: Self.keptPricesKey) ?? [])
        guard let from = Cal.current.date(byAdding: .day, value: -45, to: Date()) else { return [] }
        return recurring.compactMap { r -> PriceChange? in
            let key = r.name.lowercased().trimmingCharacters(in: .whitespaces)
            guard r.isActive, r.kind == .expense, key.count >= 3, r.amount > 0 else { return nil }
            let last = txns.filter { $0.kind == .expense && $0.currency == r.currency && $0.date >= from
                && ($0.merchant.lowercased().contains(key) || $0.note.lowercased().contains(key)) }
                .max { $0.date < $1.date }
            guard let last, abs(last.amount - r.amount) > max(0.01, r.amount * 0.02),
                  last.amount > r.amount * 0.5, last.amount < r.amount * 2 else { return nil }
            let c = PriceChange(id: r.id, name: r.name, old: r.amount, new: last.amount, currency: r.currency)
            return kept.contains(c.stamp) ? nil : c
        }
    }

    static func keepPrice(_ c: PriceChange) {
        let ud = UserDefaults(suiteName: SharedStore.appGroup)
        ud?.set(Array(Set((ud?.stringArray(forKey: keptPricesKey) ?? []) + [c.stamp])), forKey: keptPricesKey)
    }
}

extension AppData {
    /// Та же оплата уже пришла другим путём (Apple Pay и сообщение банка срабатывают на одну покупку).
    func hasImportTwin(amount: Double, source: TxSource, window: TimeInterval = 180) -> Bool {
        let now = Date()
        return txns.contains { t in
            t.kind == .expense && abs(t.amount - amount) < 0.005 && abs(t.date.timeIntervalSince(now)) < window
                && (t.source == .applePay || t.source == .bank) && t.source != source
        }
    }
}

extension AppData {
    /// «сегодня», «завтра», «через N дн.» — для виджетов и карточек.
    static func countdown(_ date: Date) -> String {
        let n = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: date)).day ?? 0
        if n <= 0 { return String(localized: "сегодня") }
        if n == 1 { return String(localized: "завтра") }
        return String(localized: "через \(n) дн.")
    }
}

extension AppData.Matter {
    var symbol: String {
        switch self {
        case .overBudget: return "exclamationmark.circle.fill"
        case .payment: return "arrow.triangle.2.circlepath"
        case .overdueDebt: return "clock.badge.exclamationmark"
        }
    }

    func text(base: String) -> String {
        switch self {
        case .overBudget(let over):
            return String(localized: "Бюджет превышен на \(Money.format(over, base))")
        case .payment(let name, let amount, let currency, let today):
            return today ? String(localized: "Сегодня спишется \(name) · \(Money.format(amount, currency))")
                         : String(localized: "Завтра спишется \(name) · \(Money.format(amount, currency))")
        case .overdueDebt(let person, let amount, let currency):
            return String(localized: "Просрочен долг: \(person) · \(Money.format(amount, currency))")
        }
    }
}
