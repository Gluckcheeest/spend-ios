import Foundation

// MARK: - Выписка и снимок банковского приложения → много операций

/// Разбирает снимок экрана банка или страницу выписки: даты-заголовки («Вчера», «24 ноября»), строки «Магазин … −45,50 zł».
/// Чек с «Итого» сюда не попадает: для него есть ReceiptParser.
enum StatementParser {
    struct Row: Equatable, Identifiable {
        var id = UUID()
        var merchant: String
        var amount: Double
        var currency: String?
        var date: Date?
        var income: Bool
        /// Строки под названием: «Bank of America», «Restaurants» — подсказка для категории.
        var hint: String = ""
    }

    static let today = ["сегодня", "today", "hoy", "aujourd'hui", "aujourd’hui", "бүгін", "сьогодні", "azi", "astăzi", "astazi", "dzisiaj", "heute", "oggi"]
    static let yesterday = ["вчера", "yesterday", "ayer", "hier", "кеше", "вчора", "ieri", "wczoraj", "gestern"]
    static let skip = ["итого", "всего", "баланс", "остаток", "balance", "total", "available", "доступно", "disponibil", "sold ", "saldo", "solde",
                       "лимит", "limit", "кэшбэк", "cashback", "spent in", "потрачено за", "income", "доходы", "расходы", "expenses"]
    static let incomeWords = ["зачисл", "поступ", "пополн", "перевод от", "возврат", "refund", "salary", "зарплат", "incasare", "încasare", "primit",
                              "ingreso", "reembolso", "remboursement", "virement reçu", "түсті", "зарахув", "надійш", "повернен"]
    private static let months: [String: Int] = [
        "янв": 1, "фев": 2, "мар": 3, "апр": 4, "мая": 5, "май": 5, "июн": 6, "июл": 7, "авг": 8, "сен": 9, "окт": 10, "ноя": 11, "дек": 12,
        "jan": 1, "feb": 2, "mar": 3, "apr": 4, "may": 5, "jun": 6, "jul": 7, "aug": 8, "sep": 9, "oct": 10, "nov": 11, "dec": 12,
        "ene": 1, "abr": 4, "ago": 8, "dic": 12, "janv": 1, "févr": 2, "mars": 3, "avr": 4, "mai": 5, "juin": 6, "juil": 7, "août": 8, "sept": 9, "déc": 12,
        "ian": 1, "iun": 6, "iul": 7, "noi": 11, "січ": 1, "лют": 2, "бер": 3, "кві": 4, "тра": 5, "чер": 6, "лип": 7, "сер": 8, "вер": 9, "жов": 10, "лис": 11, "гру": 12,
        "қаң": 1, "ақп": 2, "нау": 3, "сәу": 4, "мам": 5, "мау": 6, "шіл": 7, "там": 8, "қыр": 9, "қаз": 10, "қар": 11, "жел": 12,
    ]
    private static let amountRe = try! NSRegularExpression(
        pattern: #"([+\-−–]?)\s?((?:\d{1,3}(?:[ \u00A0.,]\d{3})+|\d+)(?:[.,]\d{1,2})?)\s?(zł|zl|lei|ron|€|eur|\$|usd|£|gbp|₽|руб|р\.|₴|грн|₸|тг|kzt|uah|pln|rub)?(?![\d%])"#,
        options: [.caseInsensitive])

    /// Сумма в строке: со знаком, копейками или валютой — иначе это номер, время или процент.
    static func amount(in line: String) -> (value: Double, sign: Int, currency: String?, range: Range<String.Index>)? {
        let clean = line.replacingOccurrences(of: #"\d{1,2}[./-]\d{1,2}[./-]\d{2,4}|\d{1,2}:\d{2}"#, with: " ", options: .regularExpression)
        let ns = clean as NSString
        for m in amountRe.matches(in: clean, range: NSRange(location: 0, length: ns.length)).reversed() {
            let sign = ns.substring(with: m.range(at: 1))
            let num = ns.substring(with: m.range(at: 2))
            let cur = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)) : nil
            let hasCents = num.range(of: #"[.,]\d{2}$"#, options: .regularExpression) != nil
            guard hasCents || cur != nil || !sign.isEmpty else { continue }
            guard let v = AmountParser.parse(num.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")), v > 0, v < 10_000_000 else { continue }
            guard let r = Range(m.range, in: clean) else { continue }
            return (v, sign.isEmpty ? 0 : (sign == "+" ? 1 : -1), cur.flatMap { AmountParser.currency(in: $0) }, r)
        }
        return nil
    }

    /// Дата-заголовок: «Вчера», «Сегодня», «24 ноября», «Nov 24», «24.11.2026».
    static func date(in line: String, now: Date = Date()) -> Date? {
        let l = line.lowercased().trimmingCharacters(in: .whitespaces)
        let cal = Calendar.current
        if today.contains(where: { l.hasPrefix($0) }) { return cal.startOfDay(for: now) }
        if yesterday.contains(where: { l.hasPrefix($0) }) { return cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: now)) }
        if let m = l.range(of: #"(\d{1,2})[./](\d{1,2})(?:[./](\d{2,4}))?"#, options: .regularExpression) {
            let parts = l[m].split(whereSeparator: { $0 == "." || $0 == "/" }).compactMap { Int($0) }
            if parts.count >= 2, (1...31).contains(parts[0]), (1...12).contains(parts[1]) {
                var y = parts.count > 2 ? parts[2] : cal.component(.year, from: now)
                if y < 100 { y += 2000 }
                return cal.date(from: DateComponents(year: y, month: parts[1], day: parts[0]))
            }
        }
        // «24 ноября», «ноября 24», «nov 24, 2026»
        let words = l.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard words.count <= 5 else { return nil }
        var day: Int?, month: Int?, year: Int?
        for w in words {
            if let n = Int(w) { if n > 1900 { year = n } else if (1...31).contains(n), day == nil { day = n } }
            else if month == nil, let k = months.keys.filter({ w.hasPrefix($0) }).max(by: { $0.count < $1.count }) { month = months[k] }
        }
        guard let d = day, let mo = month else { return nil }
        var y = year ?? cal.component(.year, from: now)
        if year == nil, let candidate = cal.date(from: DateComponents(year: y, month: mo, day: d)), candidate > now.addingTimeInterval(86_400) { y -= 1 }
        return cal.date(from: DateComponents(year: y, month: mo, day: d))
    }

    private static func isText(_ s: String) -> Bool { s.filter(\.isLetter).count >= 3 }

    /// Сколько слов в строке, кроме чисел и названий месяцев: у заголовка дня — не больше одного (день недели).
    private static func otherWords(_ s: String) -> Int {
        s.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).filter { w in
            Int(w) == nil && !months.keys.contains(where: { w.hasPrefix($0) && w.count <= $0.count + 6 })
        }.count
    }

    /// Подписи под операцией: банк, карта, категория. Название операции ими не бывает.
    static let subtitleWords = ["bank", "банк", "card", "карта", "картка", "visa", "mastercard", "maestro", "··", "**", "•••",
                                "restaurant", "groceries", "transport", "taxi", "shopping", "entertainment", "health", "travel", "subscriptions", "utilities",
                                "продукты", "такси", "кафе", "рестораны", "транспорт", "покупки", "развлечения", "здоровье", "подписки", "коммуналка", "одежда",
                                "supermercado", "restaurantes", "courses", "restaurants", "transports", "cumpărături", "restaurante", "продукти", "ресторани", "азық-түлік"]

    static func isSubtitle(_ line: String, categories: [String]) -> Bool {
        let l = line.lowercased()
        if subtitleWords.contains(where: { l.contains($0) }) { return true }
        return categories.contains { c in !c.isEmpty && (l == c || l.hasPrefix(c + " ") || l.hasSuffix(" " + c)) }
    }

    static func parse(_ lines: [String], now: Date = Date(), categories: [String] = []) -> [Row] {
        let cats = categories.map { $0.lowercased() }
        var rows: [Row] = []
        var day: Date?
        var pending: [String] = []
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let low = line.lowercased()
            let a = amount(in: line)
            // Заголовок дня, иногда с итогом дня справа: «Yesterday −456 zł».
            if let dd = date(in: line, now: now) {
                let rest = a.map { String(line[line.startIndex..<$0.range.lowerBound]) } ?? line
                if today.contains(where: { low.hasPrefix($0) }) || yesterday.contains(where: { low.hasPrefix($0) }) || otherWords(rest) <= 1 {
                    attach(pending[...], to: &rows)
                    day = dd; pending = []; continue
                }
            }
            if skip.contains(where: { low.contains($0) }) { pending = []; continue }
            guard let a else {
                if isText(line) { pending.append(line) }
                continue
            }
            let before = String(line[line.startIndex..<a.range.lowerBound]).trimmingCharacters(in: CharacterSet(charactersIn: " ·•-–—:"))
            var name = before
            var hint = ""
            if !isText(before) {
                // Название — в строках выше. Подписи (банк, карта, категория) до названия — прошлой операции, после — этой.
                let names = pending.indices.filter { !isSubtitle(pending[$0], categories: cats) }
                if let ni = rows.isEmpty ? names.first : names.last {
                    attach(pending[..<ni], to: &rows)
                    name = pending[ni]
                    hint = pending[(ni + 1)...].joined(separator: " · ")
                } else {
                    name = pending.first ?? ""
                    hint = pending.dropFirst().joined(separator: " · ")
                }
            } else if !rows.isEmpty {
                attach(pending[...], to: &rows)
            }
            pending = []
            guard isText(name) else { continue }
            let incomeWord = incomeWords.contains(where: { (name + " " + low).lowercased().contains($0) })
            rows.append(Row(merchant: clean(name), amount: a.value, currency: a.currency, date: day, income: a.sign > 0 || (a.sign == 0 && incomeWord), hint: hint))
        }
        attach(pending[...], to: &rows)
        return rows
    }

    private static func attach(_ lines: ArraySlice<String>, to rows: inout [Row]) {
        guard !lines.isEmpty, let i = rows.indices.last else { return }
        let extra = lines.joined(separator: " · ")
        rows[i].hint = String((rows[i].hint.isEmpty ? extra : rows[i].hint + " · " + extra).prefix(80))
    }

    static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        t = t.trimmingCharacters(in: CharacterSet(charactersIn: " ·•-–—:*"))
        if t.hasSuffix("...") || t.hasSuffix("…") { t = t.replacingOccurrences(of: #"\s*(\.\.\.|…)$"#, with: "", options: .regularExpression) }
        return String(t.prefix(60))
    }

    /// Похоже ли на выписку, а не на чек: нет «Итого», и операций хотя бы одна с названием.
    static func looksLikeStatement(_ lines: [String], rows: [Row]) -> Bool {
        // «Total spent in October» в банке — не итог чека.
        let spent = ["spent", "потрачено", "витрачено", "cheltuit", "gastado", "dépensé", "жұмсалды", "расходы за"]
        let low = lines.map { $0.lowercased() }.filter { l in !spent.contains { l.contains($0) } }.joined(separator: "\n")
        let receiptMarks = ReceiptParser.totalWords.contains { low.contains($0) } || low.contains("cif") || low.contains("инн") || low.contains("фн ") || low.contains("bon fiscal")
        if rows.count >= 2 { return !receiptMarks || rows.count >= 4 }
        return rows.count == 1 && !receiptMarks && rows[0].date != nil
    }
}
