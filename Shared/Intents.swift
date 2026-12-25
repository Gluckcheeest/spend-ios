import AppIntents
import Foundation

// MARK: - Категория как сущность для Siri и «Команд»

struct CategoryEntity: AppEntity, Identifiable, Hashable {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Категория"
    static var defaultQuery = CategoryQuery()

    var id: String
    var name: String
    var symbol: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(name)", image: .init(systemName: symbol))
    }

    init(_ c: SpendCategory) {
        id = c.id
        name = c.name
        symbol = c.symbol
    }
}

struct CategoryQuery: EntityStringQuery {
    func entities(for identifiers: [String]) async throws -> [CategoryEntity] {
        let data = SharedStore.load()
        return identifiers.compactMap { id in data.category(id).map(CategoryEntity.init) }
    }

    func entities(matching string: String) async throws -> [CategoryEntity] {
        let data = SharedStore.load()
        let q = string.lowercased()
        var found = data.categories.filter { $0.kind == .expense && $0.name.lowercased().contains(q) }
        if found.isEmpty, let c = data.matchCategory(string) { found = [c] }
        return found.map(CategoryEntity.init)
    }

    func suggestedEntities() async throws -> [CategoryEntity] {
        let data = SharedStore.load()
        return data.categories.filter { $0.kind == .expense }.sorted { ($0.parentID ?? $0.id, $0.order) < ($1.parentID ?? $1.id, $1.order) }.map(CategoryEntity.init)
    }
}

// MARK: - Разбор сумм из текста («12,50 €», «RON 1.234,00»)

enum AmountParser {
    static func parse(_ raw: String) -> Double? {
        var s = raw.filter { "0123456789.,-".contains($0) }
        guard !s.isEmpty else { return nil }
        let lastComma = s.lastIndex(of: ","), lastDot = s.lastIndex(of: ".")
        if let c = lastComma, let d = lastDot {
            // десятичный разделитель — тот, что правее
            if c > d { s = s.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".") }
            else { s = s.replacingOccurrences(of: ",", with: "") }
        } else if let c = lastComma {
            let decimals = s.distance(from: c, to: s.endIndex) - 1
            s = decimals == 3 && s.filter({ $0 == "," }).count >= 1 && s.count > 4 ? s.replacingOccurrences(of: ",", with: "") : s.replacingOccurrences(of: ",", with: ".")
        }
        return Double(s).map { abs($0) }
    }

    /// Ищет код валюты или символ в строке.
    static func currency(in raw: String) -> String? {
        let upper = raw.uppercased()
        for code in Currencies.all where upper.contains(code) { return code }
        let symbols: [String: String] = ["€": "EUR", "$": "USD", "£": "GBP", "LEI": "RON", "ЛЕЙ": "RON", "₴": "UAH", "ГРН": "UAH", "ГРИВ": "UAH", "₸": "KZT", "ТЕНГЕ": "KZT", "ТЕҢГЕ": "KZT", "₽": "RUB", "ZŁ": "PLN", "₺": "TRY", "¥": "JPY", "₪": "ILS"] // noloc
        for (sym, code) in symbols where upper.contains(sym) { return code }
        return nil
    }
}

// MARK: - Добавить трату

struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Добавить трату"
    static var description = IntentDescription("Записывает трату в Embera без открытия приложения.")

    @Parameter(title: "Сумма")
    var amount: Double

    @Parameter(title: "Категория")
    var category: CategoryEntity?

    @Parameter(title: "Заметка")
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Потратить \(\.$amount) на \(\.$category)") {
            \.$note
        }
    }

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount > 0 else {
            return .result(dialog: IntentDialog(stringLiteral: String(localized: "Сумма должна быть больше нуля.")))
        }
        let value = (amount * 100).rounded() / 100
        let summary: String = SharedStore.mutate { data in
            let acc = data.defaultAccount
            var catID = category?.id
            if catID == nil, let n = note { catID = data.matchCategory(n)?.id }
            data.add(Txn(kind: .expense, amount: value, currency: acc?.currency ?? data.base, accountID: acc?.id,
                         categoryID: catID, note: note ?? "", source: .siri))
            let name = data.category(catID)?.name ?? String(localized: "без категории")
            var text = String(localized: "Записал \(Money.format(value, acc?.currency ?? data.base)) — \(name).")
            if let left = data.budget.map({ $0 - data.spentThisMonth }) {
                text += left >= 0 ? String(localized: " В бюджете осталось \(Money.format(left, data.base)).") : String(localized: " Бюджет превышен на \(Money.format(-left, data.base)).")
            }
            return text
        }
        return .result(dialog: IntentDialog(stringLiteral: summary))
    }
}

// MARK: - Записать фразой («кофе 4,50»)

struct LogPhraseIntent: AppIntent {
    static var title: LocalizedStringResource = "Записать трату фразой"
    static var description = IntentDescription("Понимает фразы вроде «кофе 4,50» или «такси 25 лей».")

    @Parameter(title: "Фраза")
    var phrase: String

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let parsed = PhraseParser.parse(phrase)
        guard !parsed.isEmpty else {
            return .result(dialog: IntentDialog(stringLiteral: String(localized: "Не нашёл сумму. Скажите, например: «кофе 4,50».")))
        }
        let text: String = SharedStore.mutate { data in
            var parts: [String] = []
            for p in parsed {
                let acc = data.defaultAccount
                let cur = p.currency ?? acc?.currency ?? data.base
                let cat = data.matchCategory(p.text)?.id
                data.add(Txn(kind: .expense, amount: p.amount, currency: cur, accountID: acc?.id, categoryID: cat,
                             note: p.text.capitalizedFirst, source: .text))
                parts.append(String(localized: "\(p.text.isEmpty ? String(localized: "трата") : p.text) — \(Money.format(p.amount, cur))"))
            }
            return String(localized: "Записал: ") + parts.joined(separator: ", ") + "."
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

/// «кофе 4,50 и такси 25» → две траты.
enum PhraseParser {
    struct Item: Hashable {
        var text: String
        var amount: Double
        var currency: String?
    }

    static func parse(_ phrase: String) -> [Item] {
        let separators = CharacterSet(charactersIn: ";\n")
        var chunks = phrase.components(separatedBy: separators)
        chunks = chunks.flatMap { $0.components(separatedBy: " и ") }
            .flatMap { $0.components(separatedBy: " and ") }.flatMap { $0.components(separatedBy: " y ") }
            .flatMap { $0.components(separatedBy: " et ") }.flatMap { $0.components(separatedBy: " і ") }
            .flatMap { $0.components(separatedBy: " și ") }.flatMap { $0.components(separatedBy: " si ") }
            .flatMap { $0.components(separatedBy: " та ") }.flatMap { $0.components(separatedBy: " және ") } // noloc
            .flatMap { $0.components(separatedBy: ", ") }
        var items: [Item] = []
        for chunk in chunks {
            let words = chunk.split(separator: " ").map(String.init)
            var amount: Double?
            var rest: [String] = []
            for w in words {
                if amount == nil, w.contains(where: { $0.isNumber }), let v = AmountParser.parse(w) { amount = v } else { rest.append(w) }
            }
            guard let a = amount, a > 0 else { continue }
            let cur = AmountParser.currency(in: chunk)
            let text = rest.filter { AmountParser.currency(in: $0) == nil && !["евро", "лей", "леев", "долларов", "доллара", "руб", "euro", "euros", "eur", "dollars", "dollar", "lei", "грн", "гривень", "гривні", "тенге", "теңге", "rub"].contains($0.lowercased()) } // noloc
                .joined(separator: " ").trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
            items.append(Item(text: text, amount: a, currency: cur))
        }
        return items
    }
}

// MARK: - Apple Pay: автоматизация «Wallet → Когда я касаюсь карты»

struct WalletImportIntent: AppIntent {
    static var title: LocalizedStringResource = "Wallet Import"
    static var description = IntentDescription("Записывает оплату телефоном или часами. Используется в автоматизации «Когда я касаюсь любой карты» в приложении «Команды».")
    static var openAppWhenRun = false

    @Parameter(title: "Сумма")
    var amount: String

    @Parameter(title: "Продавец")
    var merchant: String?

    @Parameter(title: "Валюта")
    var currency: String?

    @Parameter(title: "Карта")
    var card: String?

    @Parameter(title: "Широта")
    var latitude: Double?

    @Parameter(title: "Долгота")
    var longitude: Double?

    static var parameterSummary: some ParameterSummary {
        Summary("Записать \(\.$amount) у \(\.$merchant)") {
            \.$currency
            \.$card
            \.$latitude
            \.$longitude
        }
    }

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let value = AmountParser.parse(amount), value > 0 else {
            return .result(dialog: IntentDialog(stringLiteral: String(localized: "Embera: не удалось прочитать сумму «\(amount)».")))
        }
        let text: String = SharedStore.mutate { data in
            let m = AppData.cleanMerchant(merchant ?? "")
            if let r = data.rule(for: m), r.ignore { return String(localized: "Embera: \(m) в списке игнорируемых.") }
            if data.hasImportTwin(amount: value, source: .applePay) { return String(localized: "Embera: эта оплата уже записана.") }
            let cardName = (card ?? "").lowercased()
            let acc = data.accounts.first { !$0.walletCardName.isEmpty && cardName.contains($0.walletCardName.lowercased()) }
                ?? data.accounts.first { !cardName.isEmpty && cardName.contains($0.name.lowercased()) }
                ?? data.defaultAccount
            let cur = currency.flatMap { AmountParser.currency(in: $0) } ?? AmountParser.currency(in: amount) ?? acc?.currency ?? data.base
            var t = Txn(kind: .expense, amount: value, currency: cur, accountID: acc?.id, merchant: m, source: .applePay)
            if t.categoryID == nil, data.rule(for: m) == nil { t.categoryID = data.matchCategory(m)?.id }
            if data.settings.walletMerchantNote, !m.isEmpty { t.note = m }
            let cardTag = (card ?? "").trimmingCharacters(in: .whitespaces)
            if data.settings.walletCardTag, !cardTag.isEmpty { t.tags.append(cardTag) }
            if let latitude, let longitude, latitude != 0 || longitude != 0 { t.latitude = latitude; t.longitude = longitude }
            data.add(t)
            UserDefaults(suiteName: SharedStore.appGroup)?.set(Date(), forKey: "lastWalletImport")
            let recorded = data.txns.last ?? t
            let warning = data.limitWarning(after: recorded).map { " ⚠️ \($0)" } ?? ""
            return String(localized: "Embera: \(m.isEmpty ? String(localized: "оплата") : m) — \(Money.format(value, cur))") + warning
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

/// Текст SMS или уведомления банка → трата или доход. Для автоматизации «Сообщение» в «Командах».
struct BankMessageIntent: AppIntent {
    static var title: LocalizedStringResource = "Записать SMS банка"
    static var description = IntentDescription("Находит в тексте SMS банка сумму, валюту и магазин и записывает операцию. Используется в автоматизации «Сообщение» в приложении «Команды».")
    static var openAppWhenRun = false

    @Parameter(title: "Текст сообщения")
    var message: String

    static var parameterSummary: some ParameterSummary { Summary("Записать SMS банка \(\.$message)") }

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let p = BankParser.parse(message) else {
            return .result(dialog: IntentDialog(stringLiteral: String(localized: "Embera: в сообщении нет суммы — пропускаю.")))
        }
        let text: String = SharedStore.mutate { data in
            if let r = data.rule(for: p.merchant), r.ignore { return String(localized: "Embera: \(p.merchant) в списке игнорируемых.") }
            if p.kind == .expense, data.hasImportTwin(amount: p.amount, source: .bank) { return String(localized: "Embera: эта оплата уже записана.") }
            let acc = p.card.flatMap { c in data.accounts.first { $0.walletCardName.contains(c) || $0.name.contains(c) } } ?? data.defaultAccount
            var t = Txn(kind: p.kind, amount: p.amount, currency: p.currency ?? acc?.currency ?? data.base, accountID: acc?.id, merchant: AppData.cleanMerchant(p.merchant), source: .bank)
            if data.rule(for: p.merchant) == nil { t.categoryID = data.matchCategory(p.merchant, kind: p.kind)?.id }
            data.add(t)
            let sign = p.kind == .income ? "+" : "−"
            return String(localized: "Embera: \(p.merchant.isEmpty ? String(localized: "операция") : p.merchant) \(sign)\(Money.format(p.amount, t.currency))")
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

// MARK: - Вопросы к Siri

struct SpentSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Сколько потрачено"
    static var description = IntentDescription("Траты за сегодня и за текущий месяц.")

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let d = SharedStore.load()
        let text = String(localized: "Сегодня: \(Money.format(d.spentToday, d.base)). За месяц: \(Money.format(d.spent(in: d.thisMonth), d.base)).")
        return .result(value: d.spent(in: d.thisMonth), dialog: IntentDialog(stringLiteral: text))
    }
}

struct BudgetLeftIntent: AppIntent {
    static var title: LocalizedStringResource = "Сколько осталось"
    static var description = IntentDescription("Остаток бюджета на месяц и сумма, которую можно тратить в день.")

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let d = SharedStore.load()
        guard let b = d.budget else {
            return .result(value: 0, dialog: IntentDialog(stringLiteral: String(localized: "Бюджет не задан. Откройте Embera и задайте сумму на месяц.")))
        }
        let left = b - d.spentThisMonth
        let perDay = d.perDayAllowance ?? 0
        let text = left >= 0
            ? String(localized: "Осталось \(Money.format(left, d.base)) — это \(Money.format(perDay, d.base)) в день.")
            : String(localized: "Бюджет превышен на \(Money.format(-left, d.base)).")
        return .result(value: left, dialog: IntentDialog(stringLiteral: text))
    }
}

struct CategorySpentIntent: AppIntent {
    static var title: LocalizedStringResource = "Траты по категории"
    static var description = IntentDescription("Сколько потрачено на категорию в этом месяце.")

    @Parameter(title: "Категория")
    var category: CategoryEntity

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let d = SharedStore.load()
        let top = d.topCategory(category.id)?.id ?? category.id
        let sum = d.items(in: d.thisMonth, kind: .expense)
            .filter { $0.categoryID == category.id || d.topCategory($0.categoryID)?.id == top && category.id == top }
            .reduce(0) { $0 + d.baseAmount($1) }
        return .result(value: sum, dialog: IntentDialog(stringLiteral: String(localized: "\(category.name): \(Money.format(sum, d.base)) в этом месяце.")))
    }
}

struct UpcomingPaymentsIntent: AppIntent {
    static var title: LocalizedStringResource = "Ближайшие платежи"
    static var description = IntentDescription("Какие регулярные платежи спишутся в ближайшие 7 дней.")

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let d = SharedStore.load()
        let end = Cal.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
        let list = d.upcomingPayments(until: end).filter { $0.kind == .expense }.sorted { $0.nextDate < $1.nextDate }
        let sum = list.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
        guard !list.isEmpty else {
            return .result(value: 0, dialog: IntentDialog(stringLiteral: String(localized: "На этой неделе платежей нет.")))
        }
        let names = list.prefix(4).map { "\($0.name) \(DayFormat.dayMonth($0.nextDate))" }.joined(separator: ", ")
        return .result(value: sum, dialog: IntentDialog(stringLiteral: String(localized: "За 7 дней спишется \(Money.format(sum, d.base)): \(names).")))
    }
}

struct BalanceIntent: AppIntent {
    static var title: LocalizedStringResource = "Баланс счетов"
    static var description = IntentDescription("Сколько денег на всех счетах.")

    init() {}

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let d = SharedStore.load()
        let parts = d.accounts.filter { !$0.isHidden }.prefix(4).map { "\($0.name): \(Money.format(d.balance(of: $0), $0.currency))" }.joined(separator: ", ")
        let text = String(localized: "Всего \(Money.format(d.netWorth, d.base)). \(parts)")
        return .result(value: d.netWorth, dialog: IntentDialog(stringLiteral: text))
    }
}

struct UpdateAssetPriceIntent: AppIntent {
    static var title: LocalizedStringResource = "Обновить цену актива"
    static var description = IntentDescription("Записывает новую стоимость актива (акции, ETF, крипта). Цены берите из любого источника, который вправе использовать.")
    static var openAppWhenRun = false

    @Parameter(title: "Актив")
    var name: String

    @Parameter(title: "Стоимость")
    var price: Double

    init() {}

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let key = name.trimmingCharacters(in: .whitespaces).lowercased()
        let text: String = SharedStore.mutate { d in
            guard let i = d.assets.firstIndex(where: { $0.name.lowercased() == key }) else {
                return String(localized: "Embera: актив «\(name)» не найден.")
            }
            d.assets[i].value = price
            var h = d.assets[i].history ?? []
            h.append(AssetPoint(date: Date(), value: price))
            d.assets[i].history = Array(h.suffix(120))
            return String(localized: "Embera: \(d.assets[i].name) — \(Money.format(price, d.assets[i].currency))")
        }
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

// MARK: - Открыть ввод (кнопка Action, Пункт управления, виджеты)

enum PendingRoute {
    static let key = "pendingRoute"
    static let notification = Notification.Name("spend.pendingRoute")
    static func set(_ value: String) {
        UserDefaults(suiteName: SharedStore.appGroup)?.set(value, forKey: key)
        // Если приложение уже открыто — RootView подхватит сразу.
        DispatchQueue.main.async { NotificationCenter.default.post(name: notification, object: nil) }
    }
    static func take() -> String? {
        let d = UserDefaults(suiteName: SharedStore.appGroup)
        let v = d?.string(forKey: key)
        d?.removeObject(forKey: key)
        return v
    }
}

struct OpenAddIntent: AppIntent {
    static var title: LocalizedStringResource = "Новая трата"
    static var description = IntentDescription("Открывает Embera сразу на вводе суммы.")
    static var openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        PendingRoute.set("add")
        return .result()
    }
}

struct OpenScanIntent: AppIntent {
    static var title: LocalizedStringResource = "Сканировать чек"
    static var description = IntentDescription("Открывает Embera на сканере чеков.")
    static var openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        PendingRoute.set("scan")
        return .result()
    }
}

struct OpenVoiceIntent: AppIntent {
    static var title: LocalizedStringResource = "Трата голосом"
    static var description = IntentDescription("Открывает Embera и сразу слушает: «кофе 4,50 и такси 12».")
    static var openAppWhenRun = true

    init() {}

    func perform() async throws -> some IntentResult {
        PendingRoute.set("voice")
        return .result()
    }
}

// MARK: - Шаблон одним касанием (интерактивный виджет)

struct LogTemplateIntent: AppIntent {
    static var title: LocalizedStringResource = "Записать шаблон"
    static var description = IntentDescription("Записывает частую трату из шаблона, не открывая приложение.")
    static var isDiscoverable = false

    @Parameter(title: "Шаблон")
    var templateID: String

    init() {}
    init(templateID: String) { self.templateID = templateID }

    func perform() async throws -> some IntentResult {
        SharedStore.mutate { data in
            guard let tpl = data.templates.first(where: { $0.id.uuidString == templateID }) else { return }
            data.add(Txn(kind: tpl.kind, amount: tpl.amount, currency: tpl.currency, accountID: tpl.accountID ?? data.defaultAccount?.id,
                         categoryID: tpl.categoryID, note: tpl.note.isEmpty ? tpl.name : tpl.note, source: .widget))
        }
        return .result()
    }
}
