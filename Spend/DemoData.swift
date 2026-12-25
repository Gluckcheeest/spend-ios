import SwiftUI

/// Флаги запуска для отладки и снимков экрана в CI:
/// `-demo` — заполнить примерными данными, `-route hub:analytics` — открыть экран, `-anchor bottom` — прокрутить вниз.
enum DebugFlags {
    static let args = ProcessInfo.processInfo.arguments

    static func value(_ key: String) -> String? {
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    static var demo: Bool { args.contains("-demo") }
    static var route: String? { value("-route") }
    static var anchor: UnitPoint {
        switch value("-anchor") {
        case "bottom": return .bottom
        case "center": return .center
        default: return .top
        }
    }
}

/// Генератор с зерном — одинаковые демо-данные при каждом запуске.
struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

#if DEBUG
enum DemoData {
    static func make() -> AppData {
        var rng = SeededRNG(state: 42)
        var d = AppData()
        let cal = Cal.current
        let now = Date()
        d.settings.baseCurrency = "EUR"
        d.settings.monthlyBudget = 1500
        d.settings.weekendBudget = 150
        d.settings.dailyReminder = true
        d.settings.categoryLimits = ["cafe": 220, "shopping": 250, "transport": 120]
        d.settings.userName = String(localized: "Алекс")
        d.settings.hourlyRate = 18
        d.settings.onboardingDone = true
        // Снимки экранов: тёмная тема, если явно не попросили светлую.
        d.settings.theme = DebugFlags.args.contains("-light") ? 2 : 0
        if let h = DebugFlags.value("-hero").flatMap(HeroStyle.init(rawValue:)) { d.settings.heroStyle = h }
        if DebugFlags.args.contains("-wallet-top") { d.settings.homeOrder = ["accounts"] + d.settings.homeOrder.filter { $0 != "accounts" } }
        if let b = DebugFlags.value("-bg").flatMap(Int.init) { d.settings.homeBackground = b }
        if let i = DebugFlags.value("-icons").flatMap(Int.init) { d.settings.iconStyle = i }
        if let f = DebugFlags.value("-font").flatMap(Int.init) { d.settings.fontStyle = f }
        if DebugFlags.args.contains("-motto") { d.settings.greetingStyle = 3 }

        var accounts = DefaultData.accounts(currency: "EUR")
        if let i = accounts.firstIndex(where: { $0.kind == .card }) {
            accounts[i].initialBalance = 2350
            accounts[i].walletCardName = "Visa"
        }
        if let i = accounts.firstIndex(where: { $0.kind == .cash }) { accounts[i].initialBalance = 650 }
        accounts.append(Account(name: String(localized: "Накопления"), kind: .savings, currency: "EUR", colorHex: 0xA78BFA, initialBalance: 4200))
        accounts.append(Account(name: String(localized: "Леи"), kind: .cash, currency: "RON", colorHex: 0xFBBF24, initialBalance: 450))
        d.accounts = accounts
        let card = accounts.first { $0.kind == .card }?.id
        let cash = accounts.first { $0.kind == .cash }?.id

        struct Pattern { var cat: String; var merchant: String; var range: ClosedRange<Double>; var perWeek: Double; var applePay: Bool }
        let patterns = [
            Pattern(cat: "food.super", merchant: "Lidl", range: 18...64, perWeek: 2, applePay: true),
            Pattern(cat: "food.market", merchant: String(localized: "Рынок"), range: 6...22, perWeek: 0.7, applePay: false),
            Pattern(cat: "cafe.coffee", merchant: "Starbucks", range: 3.2...5.9, perWeek: 3, applePay: true),
            Pattern(cat: "cafe", merchant: "Bistro 9", range: 12...38, perWeek: 1.2, applePay: true),
            Pattern(cat: "cafe.delivery", merchant: "Glovo", range: 14...32, perWeek: 0.8, applePay: false),
            Pattern(cat: "transport.taxi", merchant: "Uber", range: 6...19, perWeek: 1.5, applePay: true),
            Pattern(cat: "transport.public", merchant: String(localized: "Метро"), range: 1.5...3, perWeek: 2, applePay: true),
            Pattern(cat: "shopping.clothes", merchant: "Zara", range: 25...90, perWeek: 0.25, applePay: true),
            Pattern(cat: "health.pharmacy", merchant: String(localized: "Аптека"), range: 5...28, perWeek: 0.4, applePay: true),
            Pattern(cat: "fun", merchant: String(localized: "Кино"), range: 9...24, perWeek: 0.4, applePay: false),
        ]
        var txns: [Txn] = []
        let start = cal.date(byAdding: .day, value: -95, to: cal.startOfDay(for: now)) ?? now
        var day = start
        while day <= now {
            for p in patterns where Double.random(in: 0...1, using: &rng) < p.perWeek / 7 {
                let hour = Int.random(in: 8...21, using: &rng), minute = Int.random(in: 0...59, using: &rng)
                guard let date = cal.date(bySettingHour: hour, minute: minute, second: 0, of: day), date <= now else { continue }
                let amount = (Double.random(in: p.range, using: &rng) * 100).rounded() / 100
                var t = Txn(kind: .expense, amount: amount, currency: "EUR", accountID: p.applePay ? card : cash, categoryID: p.cat,
                            merchant: p.merchant, date: date, source: p.applePay && Bool.random(using: &rng) ? .applePay : .manual)
                if p.cat == "cafe", Double.random(in: 0...1, using: &rng) < 0.3 { t.tags = [String(localized: "друзья")] }
                if p.cat == "transport.taxi", Double.random(in: 0...1, using: &rng) < 0.3 { t.tags = [String(localized: "работа")] }
                t.createdAt = date
                txns.append(t)
            }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? now.addingTimeInterval(86_400)
        }
        // Зарплата и подработка
        for m in 0...3 {
            guard let month = cal.date(byAdding: .month, value: -m, to: now),
                  let pay = cal.date(from: { var c = cal.dateComponents([.year, .month], from: month); c.day = 5; c.hour = 10; return c }()),
                  pay <= now else { continue }
            txns.append(Txn(kind: .income, amount: 2900, currency: "EUR", accountID: card, categoryID: "in.salary", note: String(localized: "Зарплата"), date: pay, source: .manual))
            if m % 2 == 0, let f = cal.date(byAdding: .day, value: 12, to: pay), f <= now {
                txns.append(Txn(kind: .income, amount: 450, currency: "EUR", accountID: card, categoryID: "in.freelance", note: String(localized: "Логотип для кафе"), date: f))
            }
        }
        // Аренда и связь — как записанные платежи
        for m in 0...3 {
            guard let month = cal.date(byAdding: .month, value: -m, to: now),
                  let rent = cal.date(from: { var c = cal.dateComponents([.year, .month], from: month); c.day = 1; c.hour = 9; return c }()), rent <= now else { continue }
            txns.append(Txn(kind: .expense, amount: 650, currency: "EUR", accountID: card, categoryID: "home.rent", note: String(localized: "Аренда"), date: rent, source: .recurring))
        }
        // Покупка в леях и перевод
        txns.append(Txn(kind: .expense, amount: 86.5, currency: "RON", accountID: accounts.last?.id, categoryID: "cafe.bar", merchant: "Beer Point",
                        date: cal.date(byAdding: .day, value: -2, to: now) ?? now, source: .text))
        txns.append(Txn(kind: .transfer, amount: 300, currency: "EUR", accountID: card, toAccountID: accounts.first { $0.kind == .savings }?.id,
                        note: String(localized: "В копилку"), date: cal.date(byAdding: .day, value: -6, to: now) ?? now))
        d.txns = txns

        let nextMonth = { (day: Int) -> Date in
            var c = cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: 1, to: now) ?? now)
            c.day = day; c.hour = 9
            return cal.date(from: c) ?? now
        }
        d.recurring = [
            RecurringPayment(name: String(localized: "Аренда"), amount: 650, currency: "EUR", categoryID: "home.rent", accountID: card, nextDate: nextMonth(1), isSubscription: false, colorHex: 0xF97316),
            RecurringPayment(name: "Netflix", amount: 13.99, currency: "EUR", categoryID: "bills.subs", accountID: card,
                             nextDate: cal.date(byAdding: .day, value: 3, to: now) ?? now, colorHex: 0xEF4444),
            RecurringPayment(name: "Spotify", amount: 10.99, currency: "EUR", categoryID: "bills.subs", accountID: card,
                             nextDate: cal.date(byAdding: .day, value: 9, to: now) ?? now, colorHex: 0x22C55E),
            RecurringPayment(name: String(localized: "Мобильная связь"), amount: 15, currency: "EUR", categoryID: "bills.phone", accountID: card,
                             nextDate: cal.date(byAdding: .day, value: 12, to: now) ?? now, isSubscription: false, colorHex: 0x38BDF8),
            RecurringPayment(name: String(localized: "Спортзал"), amount: 39, currency: "EUR", categoryID: "health.sport", accountID: card,
                             nextDate: cal.date(byAdding: .day, value: 1, to: now) ?? now, colorHex: 0xA78BFA),
        ]
        // Подписки из каталога: разные дни месяца, тарифы и списки — для календаря и статистики.
        func sub(_ service: String, _ amount: Double, day: Int, plan: String? = nil, list: String? = nil, interval: RepeatInterval = .monthly) {
            guard let s = ServiceCatalog.byID[service] else { return }
            var r = RecurringPayment(name: s.name, amount: amount, currency: "EUR", categoryID: "bills.subs", accountID: card,
                                     interval: interval, nextDate: nextMonth(day), colorHex: s.color)
            r.serviceID = s.id; r.subCat = s.cat.rawValue; r.plan = plan; r.list = list
            r.startDate = cal.date(byAdding: .month, value: -8, to: now)
            d.recurring.append(r)
        }
        for i in d.recurring.indices {
            if let s = ServiceCatalog.match(d.recurring[i].name), d.recurring[i].isSubscription {
                d.recurring[i].serviceID = s.id; d.recurring[i].subCat = s.cat.rawValue; d.recurring[i].colorHex = s.color
                d.recurring[i].startDate = cal.date(byAdding: .month, value: -14, to: now)
            }
        }
        sub("youtube", 11.99, day: 7, plan: "Family")
        sub("chatgpt", 20, day: 17, list: String(localized: "Работа"))
        sub("icloud", 2.99, day: 28, plan: "200 GB")
        sub("claude", 18, day: 11, plan: "Pro", list: String(localized: "Работа"))
        sub("duolingo", 59.99, day: 21, interval: .yearly)
        // Плавающий платёж: свет — сумма каждый месяц разная, сегодня пришла квитанция.
        var power = RecurringPayment(name: String(localized: "Электричество"), amount: 48, currency: "EUR", categoryID: "home.utilities", accountID: card,
                                     nextDate: nextMonth(4), isSubscription: false, autoRecord: false, colorHex: 0xFBBF24)
        power.variable = true
        for (m, v) in [(5, 61.2), (4, 54.8), (3, 39.9), (2, 33.4), (1, 41.7)] {
            if let day = cal.date(byAdding: .month, value: -m, to: now) { power.recordPaid(v, on: day) }
        }
        power.unconfirmed = cal.startOfDay(for: now)
        d.recurring.append(power)
        if let i = d.recurring.firstIndex(where: { $0.categoryID == "bills.phone" }) {
            d.recurring[i].autoRecord = false
            d.recurring[i].unconfirmed = cal.date(byAdding: .day, value: -2, to: now)
        }

        var cushion = Goal(name: String(localized: "Подушка безопасности"), symbol: "shield.fill", colorHex: 0x34D399, target: 6000, currency: "EUR")
        cushion.contributions = (0..<5).map { i in GoalContribution(amount: 600, date: cal.date(byAdding: .month, value: -i, to: now) ?? now) }
        cushion.deadline = cal.date(byAdding: .month, value: 8, to: now)
        var trip = Goal(name: String(localized: "Отпуск в Японии"), symbol: "airplane", colorHex: 0x38BDF8, target: 3200, currency: "EUR")
        trip.contributions = [GoalContribution(amount: 900, date: cal.date(byAdding: .day, value: -40, to: now) ?? now),
                              GoalContribution(amount: 400, date: cal.date(byAdding: .day, value: -10, to: now) ?? now)]
        trip.deadline = cal.date(byAdding: .month, value: 6, to: now)
        d.goals = [cushion, trip]

        var smoke = AbstainTracker(name: String(localized: "Курение"), symbol: "smoke.fill", colorHex: 0x4ADE80, dailyCost: 7, currency: "EUR")
        smoke.startDate = cal.date(byAdding: .day, value: -34, to: now) ?? now
        smoke.bestStreak = 12
        smoke.celebrated = [7, 14, 30]
        d.trackers = [smoke]

        d.wishes = [
            Wish(name: String(localized: "Наушники"), price: 249, currency: "EUR"),
            Wish(name: String(localized: "Кроссовки"), price: 140, currency: "EUR"),
            Wish(name: String(localized: "Кофемашина"), price: 389, currency: "EUR"),
        ]

        // Поездка месяц назад с тратами на карте.
        let tripStart = cal.startOfDay(for: cal.date(byAdding: .day, value: -40, to: Date()) ?? Date())
        let bcn = Trip(name: "Barcelona", emoji: "🏖️", start: tripStart, end: cal.date(byAdding: .day, value: 4, to: tripStart) ?? tripStart,
                        budget: 900, currency: "EUR", autoAssign: false, country: "ES")
        let past = [
            Trip(name: "Lisboa", emoji: "🌊", start: cal.date(byAdding: .month, value: -5, to: now) ?? now, end: cal.date(byAdding: .day, value: -148, to: now) ?? now, currency: "EUR", autoAssign: false, country: "PT"),
            Trip(name: "Istanbul", emoji: "🕌", start: cal.date(byAdding: .month, value: -8, to: now) ?? now, end: cal.date(byAdding: .day, value: -236, to: now) ?? now, currency: "TRY", autoAssign: false, country: "TR"),
        ]
        d.trips = [bcn] + past
        let spots: [(String, String, Double, Double, Double, Int)] = [
            ("Sagrada Família", "fun", 33, 41.4036, 2.1744, 0), ("La Boqueria", "food", 27.4, 41.3817, 2.1716, 0),
            ("Can Paixano", "cafe.bar", 18.5, 41.3816, 2.1838, 1), ("Park Güell", "fun", 13.5, 41.4145, 2.1527, 1),
            ("Cerveceria Catalana", "cafe", 46.2, 41.3929, 2.1617, 2), ("Hotel Pulitzer", "travel", 412, 41.3874, 2.1686, 0),
            ("TMB Metro", "transport.public", 11.35, 41.3851, 2.1734, 2), ("Barceloneta", "cafe", 38, 41.3784, 2.1925, 3),
        ]
        for s in spots {
            var t = Txn(kind: .expense, amount: s.2, currency: "EUR", accountID: card, merchant: s.0, source: .applePay)
            t.categoryID = s.1
            t.date = cal.date(byAdding: .hour, value: 11 + s.5 * 24 + Int(s.3 * 10) % 9, to: tripStart) ?? tripStart
            t.tripID = bcn.id
            t.latitude = s.3; t.longitude = s.4
            d.txns.append(t)
        }
        // Идущая поездка — только для снимков режима путешествия.
        if DebugFlags.args.contains("-trip-active") {
            let start = cal.startOfDay(for: cal.date(byAdding: .day, value: -2, to: Date()) ?? Date())
            var porto = Trip(name: "Porto", emoji: "🍷", start: start, end: cal.date(byAdding: .day, value: 4, to: start) ?? start,
                             budget: 700, currency: "EUR", autoAssign: true, country: "PT")
            porto.latitude = 41.1496; porto.longitude = -8.6109
            d.trips.insert(porto, at: 0)
            let live: [(String, String, Double, Double, Double, Int)] = [
                ("Livraria Lello", "fun", 15, 41.1469, -8.6149, 0), ("Majestic Café", "cafe", 24.6, 41.1473, -8.6066, 0),
                ("Mercado do Bolhão", "food", 31.2, 41.1495, -8.6058, 1), ("Ribeira", "cafe.bar", 42, 41.1407, -8.6131, 1),
                ("Metro do Porto", "transport.public", 6.4, 41.1456, -8.6105, 2), ("Hotel Ribeira", "travel", 268, 41.1410, -8.6125, 0),
            ]
            for s in live {
                var t = Txn(kind: .expense, amount: s.2, currency: "EUR", accountID: card, merchant: s.0, source: .applePay)
                t.categoryID = s.1
                t.date = min(Date(), cal.date(byAdding: .hour, value: 10 + s.5 * 24 + Int(s.3 * 10) % 8, to: start) ?? start)
                t.tripID = porto.id
                t.latitude = s.3; t.longitude = s.4
                d.txns.append(t)
            }
        }
        for m in 1...3 {
            var c = cal.dateComponents([.year, .month], from: cal.date(byAdding: .month, value: -m, to: Date()) ?? Date())
            c.day = 5
            if let day = cal.date(from: c) {
                d.txns.append(Txn(kind: .expense, amount: 29.9, currency: "EUR", accountID: d.defaultAccount?.id, categoryID: "health", merchant: "FitClub", date: day))
            }
        }
        if let lis = d.trips.first(where: { $0.name == "Lisboa" }) {
            for (i, item) in [("Pastelaria", 18.5, "cafe"), ("Hotel Alfama", 240.0, "travel"), ("Metro", 12.0, "transport")].enumerated() {
                var t = Txn(kind: .expense, amount: item.1, currency: "EUR", accountID: d.defaultAccount?.id, categoryID: item.2, merchant: item.0,
                            date: cal.date(byAdding: .day, value: i, to: lis.start) ?? lis.start)
                t.tripID = lis.id
                d.txns.append(t)
            }
        }
        d.txns.append(Txn(kind: .expense, amount: 15.99, currency: "EUR", accountID: d.defaultAccount?.id, categoryID: "bills.subs", merchant: "Netflix",
                          date: cal.date(byAdding: .day, value: -2, to: now) ?? now))
        d.tagPlans["друзья"] = TagPlan(budget: 400, deadline: cal.date(byAdding: .month, value: 2, to: now))
        d.debts = [
            Debt(person: "Andrei", iOwe: false, amount: 120, currency: "EUR", note: String(localized: "Билеты на концерт"), date: Date(), due: cal.date(byAdding: .day, value: 5, to: Date()), repaid: 40),
            Debt(person: "Maria", iOwe: true, amount: 300, currency: "RON", note: String(localized: "Ужин"), date: Date()),
            Debt(person: "Andrei", iOwe: true, amount: 30, currency: "EUR", note: String(localized: "Такси"), date: Date()),
        ]

        d.templates = [
            TxnTemplate(name: String(localized: "Кофе"), kind: .expense, amount: 4.2, currency: "EUR", categoryID: "cafe.coffee", accountID: card),
            TxnTemplate(name: String(localized: "Обед"), kind: .expense, amount: 12.5, currency: "EUR", categoryID: "cafe", accountID: card),
            TxnTemplate(name: String(localized: "Метро"), kind: .expense, amount: 2.07, currency: "EUR", categoryID: "transport.public", accountID: card),
            TxnTemplate(name: String(localized: "Такси"), kind: .expense, amount: 9, currency: "EUR", categoryID: "transport.taxi", accountID: card),
        ]
        d.rules = [MerchantRule(contains: "Lidl", categoryID: "food.super"), MerchantRule(contains: "Uber", categoryID: "transport.taxi")]
        d.pinnedAccountIDs = accounts.prefix(2).map(\.id)
        d.warranties = [
            Warranty(name: String(localized: "Наушники"), store: "Media Galaxy", purchased: cal.date(byAdding: .month, value: -22, to: now) ?? now, months: 24, price: 199, currency: "EUR"),
            Warranty(name: String(localized: "Ноутбук"), store: "eMAG", purchased: cal.date(byAdding: .month, value: -5, to: now) ?? now, months: 36, price: 1290, currency: "EUR"),
            Warranty(name: String(localized: "Кофемашина"), store: "Altex", purchased: cal.date(byAdding: .month, value: -14, to: now) ?? now, months: 24, price: 340, currency: "EUR"),
        ]
        d.shifts = (0..<6).map { i in
            WorkShift(date: cal.date(byAdding: .day, value: -i * 3 - 1, to: now) ?? now, hours: [8, 6, 10, 8, 4, 8][i], rate: 18, currency: "EUR",
                      note: i % 2 == 0 ? String(localized: "Склад") : "", paid: i > 1)
        }
        d.assets = [
            Asset(name: String(localized: "Вклад 12 мес"), kind: .deposit, value: 5000, currency: "EUR", apy: 3.5),
            Asset(name: "ETF S&P 500", kind: .stocks, value: 3240, currency: "EUR", invested: 2800),
            Asset(name: "Bitcoin", kind: .crypto, value: 860, currency: "EUR", invested: 1000),
        ]
        d.business = BusinessInfo(taxRate: 10, clients: ["Studio Nord", "Café Luna"], tag: String(localized: "бизнес"), name: String(localized: "Дизайн-студия"))
        d.txns.append(Txn(kind: .income, amount: 1200, currency: "EUR", accountID: card, categoryID: nil, note: String(localized: "Сайт"), merchant: "Studio Nord",
                          tags: [String(localized: "бизнес")], date: cal.date(byAdding: .day, value: -4, to: now) ?? now, source: .manual))
        d.txns.append(Txn(kind: .income, amount: 450, currency: "EUR", accountID: card, categoryID: nil, note: String(localized: "Меню"), merchant: "Café Luna",
                          tags: [String(localized: "бизнес")], date: cal.date(byAdding: .day, value: -2, to: now) ?? now, source: .manual))
        // Бизнес за прошлые месяцы — чтобы график дохода по месяцам был живым.
        for (m, amt, client, note) in [(1, 980.0, "Studio Nord", String(localized: "Сайт")), (1, 320.0, "Café Luna", String(localized: "Меню")),
                                       (2, 1450.0, "Studio Nord", String(localized: "Сайт")), (3, 760.0, "Café Luna", String(localized: "Меню"))] {
            guard let date = cal.date(byAdding: .month, value: -m, to: now) else { continue }
            d.txns.append(Txn(kind: .income, amount: amt, currency: "EUR", accountID: card, categoryID: nil, note: note, merchant: client,
                              tags: [String(localized: "бизнес")], date: date, source: .manual))
        }
        // Карты лояльности: покупки по ним со скидкой и магазин без карты — для подсказки.
        d.loyaltyCards = [
            LoyaltyCard(name: "Lidl", code: "4056489123457", format: "ean13", colorHex: 0x2563EB, merchants: ["Lidl"], note: String(localized: "Купоны в приложении магазина — по четвергам")),
            LoyaltyCard(name: "Kaufland", code: "KL48293017", format: "code128", colorHex: 0xDC2626, merchants: ["Kaufland"]),
            LoyaltyCard(name: "Starbucks", code: "SBX-2201-7741-0093", format: "qr", colorHex: 0x15803D, merchants: ["Starbucks"], percent: 10),
            LoyaltyCard(name: "Decathlon", code: "2091847365012", format: "ean13", colorHex: 0x0EA5E9, merchants: ["Decathlon"], percent: 5),
        ]
        for w in 0..<14 {
            let day = cal.date(byAdding: .day, value: -(w * 7 + 1), to: now) ?? now
            var t = Txn(kind: .expense, amount: 38 + Double((w * 7) % 23), currency: "EUR", accountID: card, categoryID: "food.super", merchant: "Lidl", date: day)
            t.loyaltySaved = [2.4, 3.1, 1.6, 4.2, 2.8][w % 5]
            d.txns.append(t)
            if w % 2 == 0 {
                var k = Txn(kind: .expense, amount: 54 + Double((w * 5) % 17), currency: "EUR", accountID: card, categoryID: "food.super", merchant: "Kaufland",
                            date: cal.date(byAdding: .day, value: -(w * 7 + 4), to: now) ?? now)
                k.loyaltySaved = [3.9, 5.2, 2.7][w % 3]
                d.txns.append(k)
            }
            if w % 3 == 1 {
                d.txns.append(Txn(kind: .expense, amount: 6.4, currency: "EUR", accountID: card, categoryID: "cafe", merchant: "Starbucks",
                                  date: cal.date(byAdding: .day, value: -(w * 7 + 3), to: now) ?? now))
            }
            if w == 2 || w == 9 {
                d.txns.append(Txn(kind: .expense, amount: w == 2 ? 89.99 : 42.5, currency: "EUR", accountID: card, categoryID: "shopping", merchant: "Decathlon",
                                  date: cal.date(byAdding: .day, value: -(w * 7 + 5), to: now) ?? now))
            }
            if w < 6 {
                d.txns.append(Txn(kind: .expense, amount: 21 + Double(w * 3), currency: "EUR", accountID: card, categoryID: "food.super", merchant: "Mega Image",
                                  date: cal.date(byAdding: .day, value: -(w * 9 + 2), to: now) ?? now))
            }
        }
        // Цены из чеков за 4 месяца: что дорожает, где дешевле.
        let basket: [(String, Double, Double)] = [
            ("Lapte 1.5L", 6.49, 0.11), ("Paine integrala", 4.20, 0.06), ("Oua 10 buc", 11.90, 0.18),
            ("Cafea boabe 1kg", 64.99, 0.09), ("Banane 1kg", 6.99, -0.08), ("Unt 200g", 9.49, 0.14),
            ("Iaurt grecesc", 5.29, 0.02), ("Rosii 1kg", 12.99, -0.12), ("Apa minerala 2L", 3.19, 0.05),
        ]
        let shops: [(String, Double)] = [("Lidl", 1.0), ("Kaufland", 1.04), ("Mega Image", 1.12)]
        for (name, base, trend) in basket {
            for w in stride(from: 16, through: 0, by: -2) {
                let shop = shops[(w / 2 + name.count) % shops.count]
                let t = 1 + trend * Double(16 - w) / 16
                let p = (base * 0.2 * shop.1 * t * 100).rounded() / 100
                d.prices.append(PricePoint(name: name, key: PricePoint.key(name), price: p, currency: "EUR", merchant: shop.0,
                                           date: cal.date(byAdding: .day, value: -(w * 7 + 1), to: now) ?? now))
            }
        }
        // Места трат для карты: условный город, по точке на магазин, с небольшим разбросом.
        let mapSpots: [String: (Double, Double)] = [
            "Lidl": (38.7369, -9.1427), "Kaufland": (38.7455, -9.1601), "Mega Image": (38.7223, -9.1393),
            "Starbucks": (38.7106, -9.1366), "Decathlon": (38.7682, -9.1012), "Bistro 9": (38.7139, -9.1334),
        ]
        for i in d.txns.indices where d.txns[i].kind == .expense {
            let key = mapSpots.keys.first { d.txns[i].merchant.contains($0) }
            guard let key, let p = mapSpots[key] else { continue }
            let j = Double((i * 7919) % 100) / 400_000
            d.txns[i].latitude = p.0 + j
            d.txns[i].longitude = p.1 - j
        }
        // Семейный тариф на троих: доли друзей сами становятся долгами.
        if let i = d.recurring.firstIndex(where: { $0.serviceID == "youtube" }) {
            d.recurring[i].amount = 17.99
            d.recurring[i].splitWith = [SubShare(name: "Anna"), SubShare(name: "Max")]
            d.recurring[i].splitSince = cal.date(byAdding: .month, value: -2, to: now)
            d.addSplitDebts(for: d.recurring[i], charge: d.lastCharge(d.recurring[i]))
            if let j = d.debts.firstIndex(where: { $0.person == "Anna" && $0.subscriptionID == d.recurring[i].id }) {
                d.debts[j].repaid = d.debts[j].amount; d.debts[j].closed = true
            }
        }
        // Питомцы: двое в списке и один в архиве; траты за 4 месяца по разным подкатегориям.
        let dog = Pet(name: String(localized: "Бублик"), species: .dog, emoji: "🐕", colorHex: 0xD6A36A, createdAt: cal.date(byAdding: .month, value: -6, to: now))
        let cat = Pet(name: String(localized: "Мира"), species: .cat, colorHex: 0xA78BFA, createdAt: cal.date(byAdding: .month, value: -6, to: now))
        let bird = Pet(name: "Кеша", species: .bird, colorHex: 0x34D399, archived: true, createdAt: cal.date(byAdding: .year, value: -2, to: now))
        d.pets = [dog, cat, bird]
        d.settings.lastPetIDs = [dog.id]
        func petTxn(_ m: Int, _ day: Int, _ amt: Double, _ cat: String, _ shop: String, _ who: [Pet], note: String = "") {
            guard let base = cal.date(byAdding: .month, value: -m, to: now),
                  let date = cal.date(byAdding: .day, value: -day, to: base), date <= now else { return }
            var t = Txn(kind: .expense, amount: amt, currency: "EUR", accountID: card, categoryID: cat, note: note, merchant: shop, date: date)
            t.petIDs = who.isEmpty ? nil : who.map(\.id)
            d.txns.append(t)
        }
        for m in 0...3 {
            petTxn(m, 2, 38.9, "pets.food", "Zooplus", [dog])
            petTxn(m, 3, 21.5, "pets.food", "Zooplus", [cat])
            petTxn(m, 9, 12.5, "pets.litter", "Fressnapf", [cat])
            petTxn(m, 12, 7.9, "pets.treats", "Fressnapf", [dog, cat])
            petTxn(m, 1, 11, "pets.insurance", "PetCare", [dog])
        }
        petTxn(0, 0, 24, "pets.meds", "Vet Plus", [dog], note: String(localized: "От клещей"))
        petTxn(0, 4, 9.9, "pets.toys", "Fressnapf", [])
        petTxn(1, 6, 65, "pets.vet", "Vet Plus", [cat], note: String(localized: "Осмотр"))
        petTxn(2, 8, 35, "pets.grooming", "Pet Spa", [dog])
        petTxn(2, 15, 54, "pets.supplies", "Fressnapf", [dog], note: String(localized: "Лежанка"))
        petTxn(3, 10, 40, "pets.boarding", "Pet Hotel", [dog, cat])

        // Журнал изменений: как будто записи вносились по ходу месяца.
        var events: [HistoryEvent] = []
        let recent = d.txns.filter { $0.date > cal.date(byAdding: .day, value: -30, to: now) ?? now && $0.date <= now }.sorted { $0.date > $1.date }
        for (i, t) in recent.prefix(80).enumerated() {
            var e = HistoryEvent(action: .added, objectType: String(localized: "Транзакция"), title: d.title(of: t), amount: t.amount, currency: t.currency,
                                 symbol: d.symbol(of: t), colorHex: d.color(of: t))
            e.date = t.date.addingTimeInterval(Double(60 * (3 + i % 40)))
            events.append(e)
            if i % 9 == 4 {
                var ed = e; ed.id = UUID(); ed.action = .edited; ed.date = e.date.addingTimeInterval(3_600 * 5)
                events.append(ed)
            }
        }
        if let t = recent.first(where: { $0.kind == .expense && $0.merchant.isEmpty == false }) {
            var gone = t; gone.id = UUID(); gone.amount = (t.amount * 0.6).rounded()
            var e = HistoryEvent(action: .deleted, objectType: String(localized: "Транзакция"), title: d.title(of: gone), amount: gone.amount, currency: gone.currency,
                                 symbol: d.symbol(of: gone), colorHex: d.color(of: gone))
            e.date = t.date.addingTimeInterval(1_800); e.txn = gone
            events.append(e)
        }
        var demoStart = HistoryEvent(action: .added, objectType: String(localized: "Демо"), title: String(localized: "Примерные данные"), symbol: "sparkles", colorHex: 0xA78BFA)
        demoStart.date = cal.date(byAdding: .day, value: -31, to: now) ?? now
        d.history = (events + [demoStart]).filter { $0.date <= now }.sorted { $0.date > $1.date }
        // Бюджет демо — в графике в любой день месяца: спокойное состояние, а не вечное «быстрее плана».
        // Перерасход показывает отдельное видео (-auto-add).
        if !DebugFlags.args.contains("-auto-add") {
            let span = d.budgetSpan
            let expected = max(0.25, min(1, now.timeIntervalSince(span.start) / span.duration))
            d.settings.monthlyBudget = max(1500, (d.spentThisMonth / expected / 0.9 / 100).rounded(.up) * 100)
        }
        return d
    }
}
#endif
