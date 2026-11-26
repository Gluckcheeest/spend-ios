import Foundation

// MARK: - Поездки, мерчанты, долги

struct MerchantSum: Identifiable, Hashable {
    var id: String { name.lowercased() }
    let name: String
    let total: Double
    let count: Int
    let last: Date
    let categoryID: String?
    var average: Double { count > 0 ? total / Double(count) : 0 }
}

extension AppData {
    func trip(_ id: UUID?) -> Trip? { id.flatMap { i in trips.first { $0.id == i } } }

    func txns(of trip: Trip) -> [Txn] { txns.filter { $0.tripID == trip.id }.sorted { $0.date > $1.date } }

    /// Сколько потрачено в поездке, в её валюте.
    func spent(on trip: Trip) -> Double {
        txns(of: trip).filter { $0.kind == .expense }.reduce(0) { $0 + convert($1.amount, from: $1.currency, to: trip.currency) }
    }

    var activeTrip: Trip? { trips.first { $0.isActive } }

    /// Все продавцы, отсортированы по сумме (в базовой валюте).
    func merchants(in interval: DateInterval? = nil) -> [MerchantSum] {
        var map: [String: (name: String, total: Double, count: Int, last: Date, cats: [String: Int])] = [:]
        for t in txns where t.kind == .expense && !t.merchant.trimmingCharacters(in: .whitespaces).isEmpty {
            if let interval, !interval.contains(t.date) { continue }
            let key = t.merchant.lowercased().trimmingCharacters(in: .whitespaces)
            var e = map[key] ?? (t.merchant, 0, 0, t.date, [:])
            e.total += baseAmount(t); e.count += 1
            if t.date > e.last { e.last = t.date }
            if let c = t.categoryID { e.cats[c, default: 0] += 1 }
            map[key] = e
        }
        return map.values.map { MerchantSum(name: $0.name, total: $0.total, count: $0.count, last: $0.last, categoryID: $0.cats.max { $0.value < $1.value }?.key) }
            .sorted { $0.total > $1.total }
    }

    func txns(atMerchant name: String) -> [Txn] {
        let key = name.lowercased()
        return txns.filter { $0.merchant.lowercased().trimmingCharacters(in: .whitespaces) == key }.sorted { $0.date > $1.date }
    }

    /// Итого: мне должны и я должен (в базовой валюте, только открытые долги).
    var debtTotals: (owedToMe: Double, iOwe: Double) {
        debts.filter { !$0.closed }.reduce((0, 0)) { acc, d in
            let v = convert(d.left, from: d.currency, to: base)
            return d.iOwe ? (acc.0, acc.1 + v) : (acc.0 + v, acc.1)
        }
    }
}

// MARK: - Потоки денег (Sankey)

struct FlowNode: Identifiable, Hashable {
    let id: String
    let title: String
    let value: Double
    let colorHex: UInt32
}

struct MoneyFlow {
    var incomes: [FlowNode]
    var expenses: [FlowNode]
    /// Сбережено (> 0) или дефицит, покрытый из накоплений (< 0).
    var saved: Double
    var totalIn: Double { incomes.reduce(0) { $0 + $1.value } }
    var totalOut: Double { expenses.reduce(0) { $0 + $1.value } }
}

extension AppData {
    func moneyFlow(in interval: DateInterval, maxExpenses: Int = 6) -> MoneyFlow {
        func group(_ kind: TxKind) -> [FlowNode] {
            byCategory(kind, in: interval).map { FlowNode(id: $0.category.id, title: $0.category.name, value: $0.sum, colorHex: $0.category.colorHex) }
        }
        let inc = group(.income)
        var exp = group(.expense)
        if exp.count > maxExpenses {
            let rest = exp.dropFirst(maxExpenses - 1).reduce(0) { $0 + $1.value }
            exp = Array(exp.prefix(maxExpenses - 1)) + [FlowNode(id: "other", title: String(localized: "Остальное"), value: rest, colorHex: 0x64748B)]
        }
        let tin = inc.reduce(0) { $0 + $1.value }, tout = exp.reduce(0) { $0 + $1.value }
        return MoneyFlow(incomes: inc, expenses: exp, saved: tin - tout)
    }
}

// MARK: - Итоги года

struct YearRecap {
    let year: Int
    let spent: Double
    let earned: Double
    let count: Int
    let days: Int
    let topCategory: (SpendCategory, Double)?
    let topMerchant: MerchantSum?
    let biggest: Txn?
    let busiestMonth: (Date, Double)?
    let calmestMonth: (Date, Double)?
    let coffeeCount: Int
    let noSpendDays: Int
    let previousSpent: Double
    var saved: Double { earned - spent }
}

extension AppData {
    func yearRecap(_ year: Int) -> YearRecap {
        let cal = Cal.current
        let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)) ?? Date()
        let end = cal.date(byAdding: .year, value: 1, to: start) ?? Date()
        let interval = DateInterval(start: start, end: end)
        let list = items(in: interval)
        let exp = list.filter { $0.kind == .expense }
        let months: [(Date, Double)] = (0..<12).compactMap { m in
            guard let a = cal.date(byAdding: .month, value: m, to: start), a <= Date(),
                  let b = cal.date(byAdding: .month, value: 1, to: a) else { return nil }
            return (a, spent(in: DateInterval(start: a, end: b)))
        }.filter { $0.1 > 0 }
        let activeDays = Set(exp.map { cal.startOfDay(for: $0.date) })
        let elapsed = max(1, (cal.dateComponents([.day], from: start, to: min(end, Date())).day ?? 0) + 1)
        let prevStart = cal.date(byAdding: .year, value: -1, to: start) ?? start
        let top = byCategory(.expense, in: interval).first.map { ($0.category, $0.sum) }
        return YearRecap(
            year: year, spent: spent(in: interval), earned: total(.income, in: interval), count: list.count,
            days: Set(list.map { cal.startOfDay(for: $0.date) }).count, topCategory: top,
            topMerchant: merchants(in: interval).first,
            biggest: exp.max { baseAmount($0) < baseAmount($1) },
            busiestMonth: months.max { $0.1 < $1.1 }, calmestMonth: months.min { $0.1 < $1.1 },
            coffeeCount: exp.filter { $0.categoryID == "cafe.coffee" }.count,
            noSpendDays: max(0, elapsed - activeDays.count),
            previousSpent: spent(in: DateInterval(start: prevStart, end: start)))
    }
}

// MARK: - Разбор SMS и уведомлений банка

enum BankParser {
    struct Result: Equatable {
        var amount: Double
        var currency: String?
        var merchant: String
        var kind: TxKind
        var card: String?
    }

    static let incomeWords = ["зачисл", "поступ", "пополн", "получен", "возврат", "credit", "received", "refund", "deposit",
                              "incasare", "primit", "creditare", "rambursare", "ingreso", "abono", "reçu", "crédit", "remboursement",
                              "зарахув", "надійш", "түсті", "толықтыр"]
    static let skipWords = ["код", "code", "cod ", "parola", "пароль", "otp", "баланс:", "доступно", "disponibil", "sold", "balance", "solde", "saldo"]

    /// «Покупка 12,50 EUR LIDL ROMANIA карта *1234» → 12.5 EUR, Lidl Romania.
    static func parse(_ raw: String) -> Result? {
        let text = raw.replacingOccurrences(of: "\n", with: " ")
        let lower = text.lowercased()
        if skipWords.contains(where: { lower.hasPrefix($0) }) { return nil }
        // Сумма рядом с валютой: «12,50 EUR», «EUR 12.50», «€12», «1 234,56 lei».
        let cur = #"(EUR|USD|RON|LEI|GBP|UAH|KZT|RUB|MDL|CHF|PLN|€|\$|£|₴|₸|₽|грн|руб|тг)"#
        let num = #"(\d{1,3}(?:[  .,]\d{3})*(?:[.,]\d{1,2})?|\d+(?:[.,]\d{1,2})?)"#
        let patterns = [num + #"\s?"# + cur, cur + #"\s?"# + num]
        var amount: Double?, currency: String?, range: Range<String.Index>?
        for (i, p) in patterns.enumerated() {
            guard let re = try? NSRegularExpression(pattern: p, options: [.caseInsensitive]) else { continue }
            let ns = text as NSString
            for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
                let n = ns.substring(with: m.range(at: i == 0 ? 1 : 2))
                let c = ns.substring(with: m.range(at: i == 0 ? 2 : 1))
                // Пропускаем остаток/баланс: сумма сразу после слова «баланс», «sold».
                let before = ns.substring(to: m.range.location).lowercased().suffix(14)
                if ["баланс", "остаток", "sold", "balance", "solde", "saldo", "доступно", "disponibil", "залишок"].contains(where: { before.contains($0) }) { continue }
                if let v = AmountParser.parse(n), v > 0 {
                    amount = v; currency = normalize(c); range = Range(m.range, in: text); break
                }
            }
            if amount != nil { break }
        }
        guard let amount else { return nil }
        let kind: TxKind = incomeWords.contains { lower.contains($0) } ? .income : .expense
        return Result(amount: amount, currency: currency, merchant: merchant(in: text, after: range), kind: kind, card: card(in: text))
    }

    static func normalize(_ c: String) -> String? {
        switch c.uppercased() {
        case "€": return "EUR"
        case "$": return "USD"
        case "£": return "GBP"
        case "LEI": return "RON"
        case "₴", "ГРН": return "UAH"
        case "₸", "ТГ": return "KZT"
        case "₽", "РУБ": return "RUB"
        default: return c.uppercased()
        }
    }

    static func card(in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: #"[*xX•]{1,4}\s?(\d{4})"#),
              let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }

    /// Продавец — первые слова после суммы, без служебных слов и номера карты.
    static func merchant(in text: String, after range: Range<String.Index>?) -> String {
        let noise = ["карта", "картой", "card", "card:", "card *", "la", "at", "в", "у", "на", "оплата", "покупка", "списание", "purchase",
                     "payment", "plata", "cumparare", "tranzactie", "compra", "achat", "paiement", "покупка:", "успешно", "approved", "aprobata"]
        var tail = range.map { String(text[$0.upperBound...]) } ?? text
        tail = tail.replacingOccurrences(of: #"[*xX•]{1,4}\s?\d{4}"#, with: " ", options: .regularExpression)
        tail = tail.replacingOccurrences(of: #"\d{1,2}[./]\d{1,2}([./]\d{2,4})?(\s\d{1,2}:\d{2})?"#, with: " ", options: .regularExpression)
        let stop = CharacterSet(charactersIn: ".;,|\n")
        let first = tail.components(separatedBy: stop).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
        let words = first.split(separator: " ").map(String.init).filter { !noise.contains($0.lowercased().trimmingCharacters(in: .punctuationCharacters)) }
        let name = words.prefix(4).joined(separator: " ").trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
        guard name.filter(\.isLetter).count >= 2 else { return "" }
        return name == name.uppercased() ? name.capitalized : name
    }
}
