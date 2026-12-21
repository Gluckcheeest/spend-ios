import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Вопрос про деньги → разобранный запрос → точный ответ из операций.
// Нейросеть (если есть) только понимает вопрос. Цифры всегда считает сам Spend — без выдумок.

struct AskQuery: Equatable {
    enum Metric: String, CaseIterable { case total, count, average, perDay, perMonth, biggest, top, compare, share }
    enum Scope: String, CaseIterable { case expense, income, net }
    enum Range: String, CaseIterable { case today, yesterday, thisWeek, lastWeek, thisMonth, lastMonth, last7, last30, last90, thisYear, lastYear, all }
    enum Days: String { case any, weekends, weekdays }
    enum TopBy: String { case category, merchant }

    var metric: Metric = .total
    var scope: Scope = .expense
    var range: Range = .thisMonth
    var rangeGiven = false
    var days: Days = .any
    var categoryID: String?
    var merchant: String?
    var topBy: TopBy = .category

    var isEmpty: Bool { self == AskQuery() }
}

struct AskAnswer: Identifiable {
    struct Row: Identifiable {
        var id: String
        var title: String
        var symbol: String
        var color: UInt32
        var value: Double
        var share: Double
    }
    let id = UUID()
    var question: String
    var query: AskQuery
    var understood: Bool
    /// Крупная цифра: сумма (amount) или число (count).
    var amount: Double?
    var count: Int?
    var headline: String
    var detail: String
    var delta: Double?
    var deltaLabel: String?
    var rows: [Row] = []
    var series: [(Date, Double)] = []
    var seriesByMonth = false
    var txns: [Txn] = []
    var biggest: Txn?
    var chips: [String] = []
    var tint: UInt32 = 0xA78BFA
    var byModel = false
}

enum AskEngine {

    // MARK: Понимание вопроса (правила; работают без Apple Intelligence)

    static func normalize(_ s: String) -> String {
        s.lowercased().replacingOccurrences(of: "ё", with: "е")
            .folding(options: [.diacriticInsensitive], locale: nil)
    }

    /// Слова приводятся к тому же виду, что и вопрос (без ё/й-различий и диакритики).
    private static func has(_ q: String, _ words: [String]) -> Bool { words.contains { q.contains(normalize($0)) } }

    static func parseRules(_ text: String, data d: AppData) -> AskQuery {
        let q = " " + normalize(text) + " "
        var r = AskQuery()

        // Период
        let ranges: [(AskQuery.Range, [String])] = [
            (.yesterday, ["вчера", "yesterday", "ayer", "hier", "ieri", "вчора", "кеше"]),
            (.today, ["сегодня", "today", "hoy", "aujourd", "astazi", "azi ", "сьогодні", "бугин", "бүгін"]),
            (.lastWeek, ["прошлой неделе", "прошлую неделю", "прошлая неделя", "last week", "semana pasada", "semaine derniere", "saptamana trecuta", "минулого тижня", "минулому тижні", "откен апта", "өткен апта"]),
            (.thisWeek, ["этой неделе", "эту неделю", "this week", "esta semana", "cette semaine", "saptamana aceasta", "saptamana asta", "цього тижня", "цьому тижні", "осы апта"]),
            (.lastMonth, ["прошлом месяце", "прошлый месяц", "last month", "mes pasado", "mois dernier", "luna trecuta", "минулого місяця", "минулому місяці", "откен ай", "өткен ай"]),
            (.lastYear, ["прошлом году", "прошлый год", "last year", "ano pasado", "annee derniere", "anul trecut", "минулого року", "минулому році", "откен жыл", "өткен жыл"]),
            (.thisYear, ["этом году", "этот год", "за год", "this year", "este ano", "cette annee", "anul acesta", "anul asta", "цього року", "за рік", "осы жыл", "биыл"]),
            (.last7, ["7 дней", "семь дней", "7 days", "seven days", "7 dias", "7 jours", "7 zile", "7 днів", "7 кун", "7 күн"]),
            (.last30, ["30 дней", "30 days", "30 dias", "30 jours", "30 zile", "30 днів", "30 күн"]),
            (.last90, ["3 месяц", "три месяц", "квартал", "3 months", "three months", "quarter", "3 meses", "trimestre", "3 mois", "3 luni", "3 місяц", "3 ай"]),
            (.all, ["за все время", "всё время", "все время", "всего потратил", "all time", "ever", "siempre", "depuis le debut", "dintotdeauna", "весь час", "барлық уақыт"]),
            (.thisMonth, ["этом месяце", "этот месяц", "за месяц", "this month", "este mes", "ce mois", "luna aceasta", "luna asta", "цього місяця", "цьому місяці", "осы ай"]),
        ]
        if let hit = ranges.first(where: { has(q, $0.1) }) { r.range = hit.0; r.rangeGiven = true }

        // Дни недели
        if has(q, ["выходн", "weekend", "fin de semana", "fines de semana", "week-end", "sfarsit de saptamana", "weekend", "вихідн", "демалыс"]) { r.days = .weekends }
        else if has(q, ["будн", "рабочие дни", "weekday", "entre semana", "en semaine", "zile lucratoare", "будні", "робочі дні", "жумыс кун", "жұмыс күн"]) { r.days = .weekdays }

        // Что считаем
        if has(q, ["заработ", "доход", "получил", "зарплат", "earn", "income", "made", "ingres", "gane", "revenu", "gagne", "venit", "castig", "дохід", "заробив", "отримав", "табыс"]) { r.scope = .income }
        if has(q, ["сэконом", "накопил", "отложил", "осталось", "в плюсе", "save", "saved", "left over", "ahorr", "econom", "economis", "заощад", "залишилось", "унем", "үнем"]) { r.scope = .net }

        if has(q, ["сколько раз", "как часто", "how many times", "how often", "cuantas veces", "combien de fois", "de cate ori", "скільки разів", "як часто", "неше рет"]) { r.metric = .count }
        else if has(q, ["в среднем", "средн", "average", "on average", "en promedio", "de media", "en moyenne", "in medie", "у середньому", "середн", "орташа"]) {
            if has(q, ["в день", "за день", "per day", "a day", "al dia", "par jour", "pe zi", "на день", "за день", "күніне", "кунине"]) { r.metric = .perDay }
            else if has(q, ["в месяц", "per month", "a month", "al mes", "par mois", "pe luna", "на місяць", "айына"]) { r.metric = .perMonth }
            else { r.metric = .average }
        }
        else if has(q, ["в день", "per day", "a day", "al dia", "par jour", "pe zi", "на день", "күніне"]) { r.metric = .perDay }
        else if has(q, ["самая большая", "самую большую", "самая крупная", "крупнейш", "самая дорогая", "biggest", "largest", "most expensive", "mas grande", "mas cara", "plus grosse", "plus chere", "cea mai mare", "cea mai scumpa", "найбільш", "найдорожч", "ең үлкен"]) { r.metric = .biggest }
        else if has(q, ["больше всего", "куда уходит", "куда уходят", "на что трачу", "на что я трачу", "на что уходит", "топ", "most", "top ", "where does", "where do", "en que gasto", "donde gasto", "ou va", "ou part", "pe ce cheltui", "unde se duc", "найбільше", "на що", "куди йдуть", "неге жұмса", "неге жумса"]) {
            r.metric = .top
            if has(q, ["магазин", "где ", "мест", "shop", "store", "where do i", "merchant", "tienda", "magasin", "magazin", "де я", "дүкен", "дукен"]) { r.topBy = .merchant }
        }
        else if has(q, ["сравни", "сравнен", "по сравнению", "больше или меньше", "чем в прошлом", "чем на прошлой", "compare", "compared", "vs", "versus", "than last", "compara", "par rapport", "fata de", "порівн", "ніж минул", "салыстыр"]) { r.metric = .compare }
        else if has(q, ["какая доля", "какую долю", "процент", "доля", "what share", "what percent", "percentage", "porcentaje", "pourcentage", "procent", "частка", "відсот", "үлес"]) { r.metric = .share }

        // Магазин из ваших операций: самое длинное совпадение
        let merchants = Set(d.txns.map(\.merchant).filter { $0.count >= 3 })
        if let m = merchants.filter({ q.contains(normalize($0)) }).max(by: { $0.count < $1.count }) { r.merchant = m }

        // Категория: по названию (с основой слова), потом по ключевым словам
        if r.merchant == nil || r.metric == .top { r.categoryID = category(in: q, data: d, scope: r.scope) }
        return r
    }

    /// Основа слова: «продуктов» → «продук», «кафе» → «кафе».
    private static func stem(_ w: String) -> String { w.count >= 6 ? String(w.prefix(w.count - 2)) : w.count == 5 ? String(w.prefix(4)) : w }

    private static let stop: Set<String> = ["сколько", "трачу", "потратил", "потратила", "тратил", "ушло", "уходит", "этом", "месяце", "неделе", "году", "прошлом",
                                            "прошлой", "how", "much", "spend", "spent", "did", "this", "last", "month", "week", "year", "cuanto", "gasto", "gaste",
                                            "combien", "depense", "cheltui", "скільки", "витрачаю", "қанша", "канша", "average", "среднем", "выходные", "выходным"]

    static func category(in q: String, data d: AppData, scope: AskQuery.Scope) -> String? {
        let kind: TxKind = scope == .income ? .income : .expense
        let words = q.split { !$0.isLetter }.map(String.init).filter { $0.count >= 3 && !stop.contains($0) }
        var best: (SpendCategory, Int)?
        for c in d.categories where c.kind == kind {
            let name = normalize(c.name)
            let parts = name.split { !$0.isLetter }.map(String.init).filter { $0.count >= 4 || name.count <= 4 }
            guard !parts.isEmpty else { continue }
            // Слова названия ищем в вопросе по основе: «на продукты» → «Продукты», «на кафе» → «Кафе и рестораны».
            let hits = parts.filter { p in words.contains { $0.hasPrefix(stem(p)) || stem($0) == stem(p) } }.count
            guard hits > 0 else { continue }
            // Больше совпавших слов — точнее; при равенстве — полное совпадение и подкатегория.
            let score = hits * 100 + (hits == parts.count ? 50 : 0) + (c.parentID == nil ? 0 : 5)
            if score > (best?.1 ?? 0) { best = (c, score) }
        }
        if let best { return best.0.id }
        for w in words where w.count >= 4 {
            if let id = Keywords.category(for: w), d.category(id) != nil { return id }
        }
        return nil
    }

    // MARK: Нейросеть Apple (iOS 26) — если доступна, понимает вопрос на любом языке

    static var modelAvailable: Bool { SmartParser.isAvailable }

    static func understand(_ text: String, data d: AppData) async -> (AskQuery, Bool) {
        var rules = parseRules(text, data: d)
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), modelAvailable, let m = await LLMAsk.parse(text, data: d) {
            // Нейросеть — главная; чего она не увидела, берём из правил.
            var q = m
            if q.categoryID == nil { q.categoryID = rules.categoryID }
            if q.merchant == nil { q.merchant = rules.merchant }
            if !q.rangeGiven, rules.rangeGiven { q.range = rules.range; q.rangeGiven = true }
            if q.days == .any { q.days = rules.days }
            return (q, true)
        }
        #endif
        rules.rangeGiven = rules.rangeGiven || rules.metric == .compare
        return (rules, false)
    }

    // MARK: Период

    static func interval(_ r: AskQuery.Range, now: Date = Date()) -> DateInterval {
        let cal = Cal.current
        let today = cal.startOfDay(for: now)
        func back(_ days: Int) -> DateInterval {
            DateInterval(start: cal.date(byAdding: .day, value: -(days - 1), to: today) ?? today, end: cal.date(byAdding: .day, value: 1, to: today) ?? now)
        }
        switch r {
        case .today: return DateInterval(start: today, end: cal.date(byAdding: .day, value: 1, to: today) ?? now)
        case .yesterday:
            let y = cal.date(byAdding: .day, value: -1, to: today) ?? today
            return DateInterval(start: y, end: today)
        case .thisWeek: return Period.week.interval(containing: now)
        case .lastWeek: return Period.week.interval(containing: cal.date(byAdding: .day, value: -7, to: now) ?? now)
        case .thisMonth: return Period.month.interval(containing: now)
        case .lastMonth: return Period.month.interval(containing: Period.month.shift(now, by: -1))
        case .last7: return back(7)
        case .last30: return back(30)
        case .last90: return back(90)
        case .thisYear: return Period.year.interval(containing: now)
        case .lastYear: return Period.year.interval(containing: cal.date(byAdding: .year, value: -1, to: now) ?? now)
        case .all:
            return DateInterval(start: .distantPast, end: cal.date(byAdding: .day, value: 1, to: today) ?? now)
        }
    }

    static func rangeTitle(_ r: AskQuery.Range) -> String {
        switch r {
        case .today: String(localized: "Сегодня")
        case .yesterday: String(localized: "Вчера")
        case .thisWeek: String(localized: "Эта неделя")
        case .lastWeek: String(localized: "Прошлая неделя")
        case .thisMonth: String(localized: "Этот месяц")
        case .lastMonth: String(localized: "Прошлый месяц")
        case .last7: String(localized: "7 дней")
        case .last30: String(localized: "30 дней")
        case .last90: String(localized: "3 месяца")
        case .thisYear: String(localized: "Этот год")
        case .lastYear: String(localized: "Прошлый год")
        case .all: String(localized: "Всё время")
        }
    }

    // MARK: Подсчёт

    static func matches(_ t: Txn, _ q: AskQuery, _ d: AppData) -> Bool {
        if let c = q.categoryID, t.categoryID != c, d.category(t.categoryID)?.parentID != c { return false }
        if let m = q.merchant {
            let key = normalize(m)
            if !normalize(t.merchant).contains(key) && !normalize(t.note).contains(key) { return false }
        }
        switch q.days {
        case .any: return true
        case .weekends: return Cal.current.isDateInWeekend(t.date)
        case .weekdays: return !Cal.current.isDateInWeekend(t.date)
        }
    }

    private static func list(_ d: AppData, _ q: AskQuery, _ iv: DateInterval, kind: TxKind) -> [Txn] {
        d.items(in: iv, kind: kind).filter { $0.kind != .transfer && matches($0, q, d) }
    }

    /// Сколько дней периода уже прошло с учётом фильтра по дням недели (для «в день»).
    private static func dayCount(_ iv: DateInterval, _ q: AskQuery, _ d: AppData) -> Int {
        let cal = Cal.current
        let start = q.range == .all ? (d.txns.map(\.date).min().map { cal.startOfDay(for: $0) } ?? cal.startOfDay(for: Date())) : iv.start
        let end = min(iv.end, cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: Date())) ?? Date())
        var n = 0, day = start
        while day < end && n < 4000 {
            switch q.days {
            case .any: n += 1
            case .weekends: if cal.isDateInWeekend(day) { n += 1 }
            case .weekdays: if !cal.isDateInWeekend(day) { n += 1 }
            }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? end
        }
        return max(1, n)
    }

    static func answer(_ text: String, query q: AskQuery, byModel: Bool, data d: AppData) -> AskAnswer {
        let iv = interval(q.range)
        let kind: TxKind = q.scope == .income ? .income : .expense
        let items = list(d, q, iv, kind: kind)
        let sum = items.reduce(0) { $0 + d.baseAmount($1) }
        let cat = d.category(q.categoryID)
        var a = AskAnswer(question: text, query: q, understood: true, headline: "", detail: "")
        a.byModel = byModel
        a.tint = cat?.colorHex ?? (q.scope == .income ? 0x34D399 : 0xA78BFA)
        a.txns = items.sorted { $0.date > $1.date }

        // Как понят вопрос — видно сразу, чтобы ответу можно было доверять.
        a.chips = [rangeTitle(q.range)]
        if q.range != .all {
            a.chips[0] += " · " + DayFormat.dayMonth(iv.start) + (Cal.current.isDate(iv.start, inSameDayAs: iv.end.addingTimeInterval(-1)) ? "" : "–" + DayFormat.dayMonth(min(iv.end, Date()).addingTimeInterval(-1)))
        }
        if let cat { a.chips.append(cat.name) }
        if let m = q.merchant { a.chips.append(m) }
        if q.days == .weekends { a.chips.append(String(localized: "по выходным")) }
        if q.days == .weekdays { a.chips.append(String(localized: "по будням")) }
        if q.scope == .income { a.chips.append(String(localized: "доходы")) }

        let n = items.count
        let countText = String(localized: "Операций: \(n)")

        switch q.metric {
        case .count:
            a.count = n
            a.headline = String(localized: "Сколько раз")
            a.detail = n == 0 ? String(localized: "За этот период таких операций нет.") : String(localized: "На сумму \(Money.format(sum, d.base))")
        case .average:
            let avg = n > 0 ? sum / Double(n) : 0
            a.amount = avg
            a.headline = String(localized: "В среднем за раз")
            a.detail = countText + " · " + String(localized: "всего \(Money.format(sum, d.base))")
        case .perDay:
            let days = dayCount(iv, q, d)
            a.amount = sum / Double(days)
            a.headline = q.days == .weekends ? String(localized: "В среднем за выходной день") : String(localized: "В среднем в день")
            a.detail = String(localized: "Дней: \(days)") + " · " + String(localized: "всего \(Money.format(sum, d.base))")
        case .perMonth:
            var r = q
            if !q.rangeGiven { r.range = .last90 }
            let iv2 = interval(r.range)
            let items2 = list(d, r, iv2, kind: kind)
            let s2 = items2.reduce(0) { $0 + d.baseAmount($1) }
            let months = max(1.0, Double(dayCount(iv2, AskQuery(range: r.range), d)) / 30.44)
            a.amount = s2 / months
            a.headline = String(localized: "В среднем в месяц")
            a.chips[0] = rangeTitle(r.range)
            a.detail = String(localized: "всего \(Money.format(s2, d.base))") + " · " + String(localized: "Операций: \(items2.count)")
            a.txns = items2.sorted { $0.date > $1.date }
        case .biggest:
            let top = items.max { d.baseAmount($0) < d.baseAmount($1) }
            a.biggest = top
            a.amount = top.map { d.baseAmount($0) } ?? 0
            a.headline = q.scope == .income ? String(localized: "Самый большой доход") : String(localized: "Самая большая трата")
            a.detail = top.map { "\(d.title(of: $0)) · \(DayFormat.dayMonth($0.date))" } ?? String(localized: "За этот период таких операций нет.")
            a.txns = top.map { [$0] } ?? []
        case .top:
            var sums: [String: (title: String, symbol: String, color: UInt32, value: Double)] = [:]
            for t in items {
                let v = d.baseAmount(t)
                if q.topBy == .merchant {
                    let key = d.title(of: t)
                    sums[key, default: (key, "storefront.fill", 0x94A3B8, 0)].value += v
                } else {
                    // Внутри выбранной категории — по подкатегориям, иначе по верхним категориям.
                    let c = q.categoryID != nil ? d.category(t.categoryID) : d.topCategory(t.categoryID)
                    let key = c?.id ?? "none"
                    sums[key, default: (c?.name ?? String(localized: "Без категории"), c?.symbol ?? "questionmark", c?.colorHex ?? 0x94A3B8, 0)].value += v
                }
            }
            a.rows = sums.sorted { $0.value.value > $1.value.value }.prefix(5).map {
                AskAnswer.Row(id: $0.key, title: $0.value.title, symbol: $0.value.symbol, color: $0.value.color, value: $0.value.value, share: sum > 0 ? $0.value.value / sum : 0)
            }
            if let first = a.rows.first {
                a.amount = first.value
                a.headline = first.title
                a.detail = String(localized: "\(first.share.formatted(.percent.precision(.fractionLength(0)))) от \(Money.format(sum, d.base))")
                a.tint = first.color
            } else {
                a.amount = 0; a.headline = String(localized: "Пока пусто"); a.detail = String(localized: "За этот период таких операций нет.")
            }
        case .compare:
            let prevIV = d.previousInterval(iv)
            let prev = list(d, q, prevIV, kind: kind).reduce(0) { $0 + d.baseAmount($1) }
            a.amount = sum
            a.headline = q.scope == .income ? String(localized: "Получено") : String(localized: "Потрачено")
            if prev > 0.005 {
                a.delta = (sum - prev) / prev
                a.deltaLabel = String(localized: "к прошлому периоду · \(Money.format(prev, d.base))")
                a.detail = sum >= prev ? String(localized: "На \(Money.format(sum - prev, d.base)) больше, чем в прошлый раз") : String(localized: "На \(Money.format(prev - sum, d.base)) меньше, чем в прошлый раз")
            } else {
                a.detail = String(localized: "В прошлом периоде таких операций не было")
            }
        case .share:
            var all = q; all.categoryID = nil; all.merchant = nil
            let total = list(d, all, iv, kind: kind).reduce(0) { $0 + d.baseAmount($1) }
            let share = total > 0 ? sum / total : 0
            a.amount = sum
            a.headline = String(localized: "\(share.formatted(.percent.precision(.fractionLength(0)))) всех трат")
            a.detail = String(localized: "\(Money.format(sum, d.base)) из \(Money.format(total, d.base))")
        case .total:
            if q.scope == .net {
                var inc = q; inc.scope = .income
                let earned = list(d, inc, iv, kind: .income).reduce(0) { $0 + d.baseAmount($1) }
                a.amount = earned - sum
                a.headline = earned - sum >= 0 ? String(localized: "Осталось") : String(localized: "Ушли в минус")
                a.detail = String(localized: "Доход \(Money.format(earned, d.base)) − траты \(Money.format(sum, d.base))")
                a.tint = earned - sum >= 0 ? 0x34D399 : 0xFB7185
            } else {
                a.amount = sum
                a.headline = q.scope == .income ? String(localized: "Получено") : String(localized: "Потрачено")
                a.detail = n == 0 ? String(localized: "За этот период таких операций нет.") : countText
            }
        }

        // Мини-график: по дням для коротких периодов, по месяцам для длинных.
        if q.metric != .biggest, q.metric != .count || n > 0 {
            let long = q.range == .thisYear || q.range == .lastYear || q.range == .all || q.range == .last90 || q.metric == .perMonth
            a.seriesByMonth = long
            a.series = series(d, q, kind: kind, byMonth: long, interval: q.metric == .perMonth && !q.rangeGiven ? interval(.last90) : iv)
        }
        return a
    }

    private static func series(_ d: AppData, _ q: AskQuery, kind: TxKind, byMonth: Bool, interval iv: DateInterval) -> [(Date, Double)] {
        let cal = Cal.current
        let end = min(iv.end, Date())
        if byMonth {
            let count = q.range == .all ? 12 : max(1, min(12, (cal.dateComponents([.month], from: iv.start, to: end).month ?? 0) + 1))
            return (0..<count).reversed().compactMap { i in
                guard let day = cal.date(byAdding: .month, value: -i, to: end.addingTimeInterval(-1)), let m = cal.dateInterval(of: .month, for: day) else { return nil }
                let part = DateInterval(start: max(m.start, iv.start), end: min(m.end, iv.end))
                guard part.duration > 0 else { return (m.start, 0) }
                return (m.start, list(d, q, part, kind: kind).reduce(0) { $0 + d.baseAmount($1) })
            }
        }
        var out: [(Date, Double)] = []
        var day = cal.startOfDay(for: iv.start)
        let items = list(d, q, iv, kind: kind)
        while day < end && out.count < 62 {
            let next = cal.date(byAdding: .day, value: 1, to: day) ?? end
            out.append((day, items.filter { $0.date >= day && $0.date < next }.reduce(0) { $0 + d.baseAmount($1) }))
            day = next
        }
        return out
    }

    /// Вопрос без единой зацепки — честно говорим, что не поняли.
    static func notUnderstood(_ text: String) -> AskAnswer {
        AskAnswer(question: text, query: AskQuery(), understood: false, headline: String(localized: "Не совсем понял вопрос"),
                  detail: String(localized: "Спросите про сумму, категорию, магазин или период — например, как в подсказках ниже."))
    }

    static func ask(_ text: String, data d: AppData) async -> AskAnswer {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count >= 3 else { return notUnderstood(clean) }
        let (q, byModel) = await understand(clean, data: d)
        let norm = normalize(clean)
        let questionLike = has(" " + norm + " ", ["сколько", "how much", "how many", "cuanto", "combien", "cat ", "cât", "скільки", "канша", "қанша", "?", "сравни", "compare",
                                                 "больше всего", "most", "средн", "average", "самая", "biggest", "куда", "where", "на что", "top", "доля", "share"])
        if !byModel, !q.rangeGiven, q.categoryID == nil, q.merchant == nil, q.metric == .total, q.scope == .expense, q.days == .any, !questionLike {
            return notUnderstood(clean)
        }
        return answer(clean, query: q, byModel: byModel, data: d)
    }

    // MARK: Подсказки из ваших данных

    static func suggestions(_ d: AppData) -> [String] {
        let month = Period.month.interval(containing: Date())
        var byCat: [String: Double] = [:]
        for t in d.items(in: Period.year.interval(containing: Date()), kind: .expense) where t.kind == .expense {
            if let c = d.topCategory(t.categoryID) { byCat[c.name, default: 0] += d.baseAmount(t) }
        }
        let topCat = byCat.max { $0.value < $1.value }?.key
        var out: [String] = []
        if let topCat { out.append(String(localized: "Сколько я трачу на «\(topCat)» по выходным?")) }
        out.append(String(localized: "На что уходит больше всего в этом месяце?"))
        out.append(String(localized: "Сравни траты с прошлым месяцем"))
        out.append(String(localized: "Сколько я трачу в среднем в день?"))
        if let shop = Dictionary(grouping: d.items(in: month, kind: .expense).filter { !$0.merchant.isEmpty }, by: \.merchant).max(by: { $0.value.count < $1.value.count })?.key {
            out.append(String(localized: "Сколько раз я был в \(shop) в этом месяце?"))
        }
        out.append(String(localized: "Самая большая трата в этом году"))
        out.append(String(localized: "Сколько я сэкономил в этом месяце?"))
        return out
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable(description: "Разобранный вопрос пользователя о его личных финансах")
struct GeneratedAsk {
    @Guide(description: "Что посчитать: total — сумма; count — сколько раз; average — средний чек; perDay — в среднем в день; perMonth — в среднем в месяц; biggest — самая большая операция; top — на что больше всего; compare — сравнить с прошлым периодом; share — доля от всех трат", .anyOf(["total", "count", "average", "perDay", "perMonth", "biggest", "top", "compare", "share"]))
    var metric: String
    @Guide(description: "expense — траты; income — доходы; net — сколько осталось (доход минус траты)", .anyOf(["expense", "income", "net"]))
    var scope: String
    @Guide(description: "Период. Если не назван — пустая строка", .anyOf(["today", "yesterday", "thisWeek", "lastWeek", "thisMonth", "lastMonth", "last7", "last30", "last90", "thisYear", "lastYear", "all", ""]))
    var range: String
    @Guide(description: "weekends — только выходные; weekdays — только будни; any — все дни", .anyOf(["any", "weekends", "weekdays"]))
    var days: String
    @Guide(description: "Категория ровно из списка в инструкции или пустая строка")
    var category: String
    @Guide(description: "Магазин или место ровно из списка в инструкции или пустая строка")
    var merchant: String
    @Guide(description: "Для top: category — по категориям, merchant — по магазинам", .anyOf(["category", "merchant"]))
    var topBy: String
}

@available(iOS 26.0, *)
enum LLMAsk {
    static func parse(_ text: String, data d: AppData) async -> AskQuery? {
        let cats = d.categories.map(\.name)
        let shops = Array(Set(d.txns.map(\.merchant).filter { !$0.isEmpty })).prefix(60)
        let instructions = """
        Ты разбираешь вопрос человека о его тратах и доходах. Не отвечай на вопрос — только разложи его по полям.
        Категории: \(cats.joined(separator: ", ")).
        Магазины: \(shops.joined(separator: ", ")).
        """
        do {
            let session = LanguageModelSession(instructions: instructions)
            let g = try await session.respond(to: text, generating: GeneratedAsk.self, options: GenerationOptions(temperature: 0)).content
            var q = AskQuery()
            q.metric = AskQuery.Metric(rawValue: g.metric) ?? .total
            q.scope = AskQuery.Scope(rawValue: g.scope) ?? .expense
            if let r = AskQuery.Range(rawValue: g.range) { q.range = r; q.rangeGiven = true }
            q.days = AskQuery.Days(rawValue: g.days) ?? .any
            q.topBy = AskQuery.TopBy(rawValue: g.topBy) ?? .category
            let catName = AskEngine.normalize(g.category)
            q.categoryID = catName.isEmpty ? nil : d.categories.first { AskEngine.normalize($0.name) == catName }?.id
            let shop = g.merchant.trimmingCharacters(in: .whitespaces)
            q.merchant = shop.isEmpty ? nil : d.txns.first { AskEngine.normalize($0.merchant) == AskEngine.normalize(shop) }?.merchant
            return q
        } catch {
            return nil
        }
    }
}
#endif
