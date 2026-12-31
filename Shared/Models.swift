import Foundation

// MARK: - Тип операции

enum TxKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case expense, income, transfer
    var id: String { rawValue }

    var title: String {
        switch self {
        case .expense: return String(localized: "Расход")
        case .income: return String(localized: "Доход")
        case .transfer: return String(localized: "Перевод")
        }
    }

    var symbol: String {
        switch self {
        case .expense: return "arrow.up.right"
        case .income: return "arrow.down.left"
        case .transfer: return "arrow.left.arrow.right"
        }
    }
}

/// Откуда пришла запись — показываем бейджем и в деталях.
enum TxSource: String, Codable, CaseIterable, Hashable {
    case manual, widget, siri, applePay, scan, text, importCSV, recurring, template, bank, shopping, family, adjustment

    var title: String {
        switch self {
        case .manual: return String(localized: "Вручную")
        case .widget: return String(localized: "Виджет")
        case .siri: return String(localized: "Siri и Команды")
        case .applePay: return "Apple Pay"
        case .scan: return String(localized: "Скан чека")
        case .text: return String(localized: "Ввод фразой")
        case .importCSV: return String(localized: "Импорт CSV")
        case .recurring: return String(localized: "Повторяющийся платёж")
        case .template: return String(localized: "Шаблон")
        case .bank: return String(localized: "Уведомление банка")
        case .shopping: return String(localized: "Поход в магазин")
        case .family: return String(localized: "Семья")
        case .adjustment: return String(localized: "Корректировка")
        }
    }

    var symbol: String {
        switch self {
        case .manual: return "hand.tap.fill"
        case .widget: return "square.grid.2x2.fill"
        case .siri: return "waveform"
        case .applePay: return "apple.logo"
        case .scan: return "doc.viewfinder.fill"
        case .text: return "text.bubble.fill"
        case .importCSV: return "square.and.arrow.down.fill"
        case .recurring: return "arrow.triangle.2.circlepath"
        case .template: return "bookmark.fill"
        case .bank: return "message.fill"
        case .shopping: return "cart.fill"
        case .family: return "person.2.fill"
        case .adjustment: return "plusminus.circle.fill"
        }
    }

    var isAutomatic: Bool { ![.manual, .template].contains(self) }
}

// MARK: - Счета

enum AccountKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case cash, card, bank, savings, credit
    var id: String { rawValue }

    var title: String {
        switch self {
        case .cash: return String(localized: "Наличные")
        case .card: return String(localized: "Карта")
        case .bank: return String(localized: "Банковский счёт")
        case .savings: return String(localized: "Накопления")
        case .credit: return String(localized: "Кредитная карта")
        }
    }

    var symbol: String {
        switch self {
        case .cash: return "banknote.fill"
        case .card: return "creditcard.fill"
        case .bank: return "building.columns.fill"
        case .savings: return "lock.fill"
        case .credit: return "creditcard.and.123"
        }
    }
}

struct Account: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: AccountKind
    var currency: String
    var colorHex: UInt32
    var initialBalance: Double = 0
    var isDefault = false
    var excludeFromNetWorth = false
    var isHidden = false
    /// Название карты в Wallet — для автоимпорта Apple Pay.
    var walletCardName: String = ""
    /// Группа счетов, например «Личные» или «Бизнес».
    var group: String? = nil
    /// Платёжная система карты: visa, mastercard, amex, mir, unionpay.
    var cardSystem: String? = nil
    var last4: String? = nil
    /// Отложено — не входит в «доступно».
    var reserved: Double? = nil
    /// Кредитный лимит (для кредитной карты).
    var creditLimit: Double? = nil
    var note: String? = nil
}

// MARK: - Категории (два уровня)

struct SpendCategory: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var symbol: String
    var colorHex: UInt32
    var parentID: String? = nil
    var kind: TxKind = .expense
    var order: Int = 0
    /// Теги, которые сами добавляются к новым операциям категории.
    var defaultTags: [String]? = nil
}

// MARK: - Операция

struct Txn: Codable, Identifiable, Hashable {
    var id = UUID()
    var kind: TxKind
    /// Всегда положительная сумма в валюте операции.
    var amount: Double
    var currency: String
    var accountID: UUID?
    /// Для перевода — счёт назначения.
    var toAccountID: UUID? = nil
    /// Для перевода между валютами — сколько пришло на счёт назначения (в его валюте).
    var toAmount: Double? = nil
    /// Фото чека (файл в общей папке приложения).
    var photo: String? = nil
    /// Не учитывать в аналитике и бюджетах (баланс счёта меняется).
    var excluded: Bool? = nil
    /// Комментарий к операции (виден семье).
    var comment: String? = nil
    var categoryID: String? = nil
    var note: String = ""
    var merchant: String = ""
    var tags: [String] = []
    var date = Date()
    var source: TxSource = .manual
    var createdAt = Date()
    /// Поездка, к которой относится операция.
    var tripID: UUID? = nil
    /// Где записана (если включено сохранение места).
    var latitude: Double? = nil
    var longitude: Double? = nil
    /// Видна семье в общем пространстве.
    var shared: Bool? = nil
    /// Скидка по карте лояльности в этой покупке.
    var loyaltySaved: Double? = nil
    /// Для кого трата на питомцев. Пусто или nil — «Общее», на всех.
    var petIDs: [UUID]? = nil
}

// MARK: - Питомцы

enum PetSpecies: String, Codable, CaseIterable, Hashable {
    case dog, cat, bird, rodent, fish, reptile, other

    /// Неизвестный вид из будущей версии читается как «другое», а не ломает питомца.
    init(from decoder: Decoder) throws {
        self = PetSpecies(rawValue: (try? decoder.singleValueContainer().decode(String.self)) ?? "") ?? .other
    }

    var title: String {
        switch self {
        case .dog: String(localized: "Собака")
        case .cat: String(localized: "Кошка")
        case .bird: String(localized: "Птица")
        case .rodent: String(localized: "Грызун")
        case .fish: String(localized: "Рыбы")
        case .reptile: String(localized: "Рептилия")
        case .other: String(localized: "Другое")
        }
    }

    var emoji: String {
        switch self {
        case .dog: "🐶"
        case .cat: "🐱"
        case .bird: "🦜"
        case .rodent: "🐹"
        case .fish: "🐠"
        case .reptile: "🦎"
        case .other: "🐾"
        }
    }
}

struct Pet: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var species: PetSpecies = .dog
    /// Свой эмодзи-аватар; nil — эмодзи вида.
    var emoji: String? = nil
    /// Есть фото (файл в общей папке приложения).
    var hasPhoto: Bool? = nil
    var colorHex: UInt32? = nil
    /// В архиве: не предлагается при вводе, старые траты остаются.
    var archived: Bool? = nil
    var createdAt: Date? = nil

    var face: String { emoji?.isEmpty == false ? emoji! : species.emoji }
    var isArchived: Bool { archived == true }
    var tint: UInt32 { colorHex ?? 0xD6A36A }
}

// MARK: - Поездки, долги, семья

struct Trip: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var emoji: String = "✈️"
    var start: Date
    var end: Date
    var budget: Double? = nil
    var currency: String
    /// Пока поездка идёт, новые траты сами попадают в неё.
    var autoAssign: Bool = true
    /// Страна (код ISO, например ES).
    var country: String? = nil
    /// Пауза: новые траты не попадают в поездку, пока её не продолжат.
    var paused: Bool? = nil
    /// Точка на карте: куда едем (из поиска «Куда?»).
    var latitude: Double? = nil
    var longitude: Double? = nil
    /// Когда поездку завершили кнопкой «Завершить»: с этой минуты она не идёт, даже если день ещё не кончился.
    var finishedAt: Date? = nil

    var isActive: Bool {
        if let f = finishedAt, f <= Date() { return false }
        return (Cal.current.startOfDay(for: start)...Cal.current.startOfDay(for: end).addingTimeInterval(86_399)).contains(Date())
    }
}

struct Debt: Codable, Identifiable, Hashable {
    var id = UUID()
    var person: String
    /// true — я должен, false — должны мне.
    var iOwe: Bool
    var amount: Double
    var currency: String
    var note: String = ""
    var date = Date()
    var due: Date? = nil
    var repaid: Double = 0
    var closed: Bool = false
    /// Провести через счёт: выдача/получение и возвраты меняют баланс.
    var accountID: UUID? = nil
    /// Доля в общей подписке: какая подписка и за какое списание.
    var subscriptionID: UUID? = nil
    var period: Date? = nil
    var left: Double { max(0, amount - repaid) }
}

/// С кем делится подписка и чья какая доля.
struct SubShare: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    /// Своя сумма; nil — поровну.
    var amount: Double? = nil
}

/// Общее пространство семьи в iCloud (CloudKit-шаринг).
struct FamilyState: Codable, Hashable {
    var enabled = false
    var name = ""
    var myName = ""
    var isOwner = true
    /// Записывать новые траты в семью по умолчанию.
    var shareByDefault = false
    var lastSync: Date? = nil
    // Новое — только необязательные поля: старая семья читается как была.
    /// Как делить общие траты: 0 — поровну, 1 — по доходу, 2 — свои доли.
    var shareMode: Int? = nil
    /// Доход в месяц по участникам (основная валюта). Хранится только на этом iPhone.
    var incomes: [String: Double]? = nil
    /// Свои доли в процентах по участникам.
    var percents: [String: Double]? = nil
    /// Бюджет общих трат семьи в месяц.
    var budget: Double? = nil
}

/// Операция другого участника семьи (приходит из iCloud, только для чтения).
struct FamilyTxn: Codable, Identifiable, Hashable {
    var id: UUID
    var author: String
    var kind: TxKind
    var amount: Double
    var currency: String
    var categoryID: String?
    var title: String
    var date: Date
}

// MARK: - Повторяющиеся платежи и подписки

enum RepeatInterval: String, Codable, CaseIterable, Identifiable, Hashable {
    case weekly, monthly, quarterly, yearly, daily, biweekly, bimonthly
    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: return String(localized: "Каждую неделю")
        case .monthly: return String(localized: "Каждый месяц")
        case .quarterly: return String(localized: "Раз в 3 месяца")
        case .yearly: return String(localized: "Каждый год")
        case .daily: return String(localized: "Каждый день")
        case .biweekly: return String(localized: "Раз в 2 недели")
        case .bimonthly: return String(localized: "Раз в 2 месяца")
        }
    }

    var short: String {
        switch self {
        case .weekly: return String(localized: "нед")
        case .monthly: return String(localized: "мес")
        case .quarterly: return String(localized: "квартал")
        case .yearly: return String(localized: "год")
        case .daily: return String(localized: "день")
        case .biweekly: return String(localized: "2 нед")
        case .bimonthly: return String(localized: "2 мес")
        }
    }

    func next(after date: Date) -> Date {
        let cal = Cal.current
        switch self {
        case .weekly: return cal.date(byAdding: .day, value: 7, to: date) ?? date
        case .monthly: return cal.date(byAdding: .month, value: 1, to: date) ?? date
        case .quarterly: return cal.date(byAdding: .month, value: 3, to: date) ?? date
        case .yearly: return cal.date(byAdding: .year, value: 1, to: date) ?? date
        case .daily: return cal.date(byAdding: .day, value: 1, to: date) ?? date
        case .biweekly: return cal.date(byAdding: .day, value: 14, to: date) ?? date
        case .bimonthly: return cal.date(byAdding: .month, value: 2, to: date) ?? date
        }
    }

    /// Во сколько раз за месяц.
    var perMonth: Double {
        switch self {
        case .weekly: return 52.0 / 12.0
        case .monthly: return 1
        case .quarterly: return 1.0 / 3.0
        case .yearly: return 1.0 / 12.0
        case .daily: return 365.0 / 12.0
        case .biweekly: return 26.0 / 12.0
        case .bimonthly: return 0.5
        }
    }
}

/// Фактическая сумма плавающего платежа.
struct PaidAmount: Codable, Hashable {
    var date: Date
    var amount: Double
}

struct RecurringPayment: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: TxKind = .expense
    var amount: Double
    var currency: String
    var categoryID: String?
    var accountID: UUID?
    var interval: RepeatInterval = .monthly
    var nextDate: Date
    var isSubscription = true
    var isActive = true
    /// Записывать трату автоматически в день платежа.
    var autoRecord = true
    var colorHex: UInt32 = 0x818CF8
    /// Рассрочка: сколько платежей всего и сколько уже прошло.
    var installments: Int? = nil
    var paidCount: Int? = nil
    /// Пробный период подписки: до какого дня бесплатно.
    var trialEnds: Date? = nil
    /// День платежа без автозаписи, который прошёл и ещё не подтверждён.
    var unconfirmed: Date? = nil
    // Подписки: всё необязательное, чтобы старые данные читались без миграции.
    /// Сервис из каталога (ServiceCatalog), если выбран оттуда.
    var serviceID: String? = nil
    /// Тариф: Premium, Family, Pro…
    var plan: String? = nil
    /// Когда подписка началась: раньше этой даты списаний в календаре нет.
    var startDate: Date? = nil
    /// Тематика подписки для статистики (SubCat.rawValue).
    var subCat: String? = nil
    /// Список: «Личное», «Работа» или свой.
    var list: String? = nil
    /// Последнее списание; после него подписка закончится сама.
    var endDate: Date? = nil
    /// Платёж один раз, без повтора.
    var oneTime: Bool? = nil
    /// Напоминание: nil — как в настройках, -1 — выключено, N — за N дней.
    var notifyDays: Int? = nil
    var note: String? = nil
    /// Внешний вид значка: свой эмодзи, символ или фото (файл в общей папке).
    var iconEmoji: String? = nil
    var iconSymbol: String? = nil
    var hasPhoto: Bool? = nil
    /// Сумма каждый раз разная (коммуналка, свет): в день платежа Spend спрашивает сумму,
    /// а в прогнозах и бюджетах — среднее последних трёх.
    var variable: Bool? = nil
    /// Фактические суммы плавающего платежа, последние 12.
    var paidAmounts: [PaidAmount]? = nil
    var photoScale: Double? = nil
    /// Подписка отменена (не пауза): когда.
    var cancelledAt: Date? = nil
    /// Свой график: раз в N дней / недель / месяцев / лет. Если задан, важнее interval.
    var everyN: Int? = nil
    var everyUnit: String? = nil
    /// Делю подписку с другими: каждое списание даёт им долг передо мной.
    var splitWith: [SubShare]? = nil
    /// С какого списания считать доли (раньше — не трогаем историю).
    var splitSince: Date? = nil
    var isInstallment: Bool { (installments ?? 0) > 0 }
    var paymentsLeft: Int? { installments.map { max(0, $0 - (paidCount ?? 0)) } }

    var isVariable: Bool { variable == true }
    /// Последняя фактическая сумма плавающего платежа.
    var lastPaid: PaidAmount? { paidAmounts?.max { $0.date < $1.date } }
    /// Оценка: среднее последних трёх фактических сумм, пока их нет — указанная сумма.
    var estimate: Double {
        let last = (paidAmounts ?? []).sorted { $0.date > $1.date }.prefix(3)
        return last.isEmpty ? amount : last.reduce(0) { $0 + $1.amount } / Double(last.count)
    }

    /// Записать фактическую сумму: история + новая оценка в `amount`, чтобы прогнозы считали по среднему.
    mutating func recordPaid(_ value: Double, on date: Date) {
        var list = paidAmounts ?? []
        list.append(PaidAmount(date: date, amount: value))
        paidAmounts = Array(list.sorted { $0.date < $1.date }.suffix(12))
        amount = (estimate * 100).rounded() / 100
    }
}

// MARK: - Цели накоплений

struct GoalContribution: Codable, Identifiable, Hashable {
    var id = UUID()
    var amount: Double
    var date = Date()
}

struct Goal: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var symbol: String = "target"
    var colorHex: UInt32 = 0x34D399
    var target: Double
    var currency: String
    var deadline: Date? = nil
    var contributions: [GoalContribution] = []
    var createdAt = Date()
    /// Счёт, на котором копим.
    var accountID: UUID? = nil
    /// Пополнения записываются как расход.
    var countsAsExpense: Bool? = nil
    /// Когда цель завершена (удержанием «Завершить»); nil — копим дальше.
    var completedAt: Date? = nil
    /// Обложка цели: файл в общей папке и точка кадра (0…1 по ширине и высоте).
    var photo: String? = nil
    var photoFocusX: Double? = nil
    var photoFocusY: Double? = nil

    var saved: Double { contributions.reduce(0) { $0 + $1.amount } }
    var progress: Double { target > 0 ? min(saved / target, 1) : 0 }
    var isReached: Bool { saved >= target && target > 0 }
}

// MARK: - Трекер отказа («дни свободы»)

struct AbstainTracker: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var symbol: String = "leaf.fill"
    var colorHex: UInt32 = 0x4ADE80
    var startDate = Date()
    /// Сколько обычно уходило в день на эту привычку.
    var dailyCost: Double
    var currency: String
    var pausedAt: Date? = nil
    var bestStreak: Int = 0
    /// Значки, которые пользователь уже видел (чтобы праздновать один раз).
    var celebrated: [Int] = []
    /// Траты после старта, отмеченные как исключение, а не срыв.
    var excused: [UUID]? = nil
    /// Сколько сбережённого уже отложено в цель.
    var movedToGoal: Double? = nil
    /// Сколько хочется сберечь отказом (необязательно).
    var goal: Double? = nil

    static let milestones = [7, 14, 30, 60, 90, 180, 365]

    func days(now: Date = Date()) -> Int {
        let end = pausedAt ?? now
        return max(0, Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: startDate), to: Cal.current.startOfDay(for: end)).day ?? 0)
    }

    func saved(now: Date = Date()) -> Double { Double(days(now: now)) * dailyCost }

    func nextMilestone(now: Date = Date()) -> Int? { Self.milestones.first { $0 > days(now: now) } }

    static func title(for days: Int) -> String {
        switch days {
        case 7: return String(localized: "Неделя")
        case 14: return String(localized: "Две недели")
        case 30: return String(localized: "Месяц")
        case 60: return String(localized: "Два месяца")
        case 90: return String(localized: "Три месяца")
        case 180: return String(localized: "Полгода")
        case 365: return String(localized: "Год")
        default: return String(localized: "\(days) \(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней")))")
        }
    }

    static func short(for days: Int) -> String {
        switch days {
        case 7: return String(localized: "7 д")
        case 14: return String(localized: "14 д")
        case 30: return String(localized: "1 мес")
        case 60: return String(localized: "2 мес")
        case 90: return String(localized: "3 мес")
        case 180: return String(localized: "6 мес")
        case 365: return String(localized: "1 г")
        default: return String(localized: "\(days) д")
        }
    }
}

// MARK: - Правила и шаблоны

/// «Продавец содержит X → категория Y». Создаётся само, когда категорию продавца меняют вручную.
struct MerchantRule: Codable, Identifiable, Hashable {
    var id = UUID()
    var contains: String
    var categoryID: String?
    var accountID: UUID? = nil
    var ignore = false
}

struct TxnTemplate: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: TxKind
    var amount: Double
    var currency: String
    var categoryID: String?
    var accountID: UUID?
    var note: String = ""
}

// MARK: - Желания

/// Хотелка: цена в часах работы, фото предмета без фона.
struct Wish: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var price: Double
    var currency: String
    /// Имя файла картинки в папке App Group «wishes».
    var image: String? = nil
    var link: String = ""
    var note: String = ""
    var createdAt = Date()
    var bought = false
    var collection: String? = nil
    var store: String? = nil
    var targetDate: Date? = nil
    /// Раздел «Есть»: когда куплено, когда и за сколько продано (история вещи остаётся).
    var boughtAt: Date? = nil
    var soldAt: Date? = nil
    var soldPrice: Double? = nil
}

// MARK: - История изменений

struct HistoryEvent: Codable, Identifiable, Hashable {
    enum Action: String, Codable, CaseIterable, Hashable {
        case added, edited, deleted, completed

        var title: String {
            switch self {
            case .added: return String(localized: "Добавлено")
            case .edited: return String(localized: "Изменено")
            case .deleted: return String(localized: "Удалено")
            case .completed: return String(localized: "Завершено")
            }
        }
    }

    var id = UUID()
    var action: Action
    var objectType: String
    var title: String
    var amount: Double? = nil
    var currency: String? = nil
    var symbol: String
    var colorHex: UInt32
    var date = Date()
    /// Удалённая операция целиком — чтобы вернуть её из журнала в любой момент.
    var txn: Txn? = nil
}

// MARK: - Настройки

enum HeroStyle: String, Codable, CaseIterable, Identifiable, Hashable {
    case ring, number, lens, aura, orbit, dial, particles
    var id: String { rawValue }
    var title: String {
        switch self {
        case .ring: return String(localized: "Кольцо")
        case .number: return String(localized: "Просто цифра")
        case .lens: return String(localized: "Объектив")
        case .aura: return String(localized: "Аура")
        case .orbit: return String(localized: "Орбита")
        case .dial: return String(localized: "Циферблат")
        case .particles: return String(localized: "Частицы")
        }
    }
}

enum AppLockMode: String, Codable, CaseIterable, Identifiable, Hashable {
    case off, faceID
    var id: String { rawValue }
}

struct CustomBudget: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var amount: Double
    var categoryIDs: [String] = []
    var accountID: UUID? = nil
    var colorHex: UInt32 = 0x60A5FA
    var symbol: String = "chart.pie.fill"
    /// Свой период: nil — как у общего бюджета.
    var period: BudgetPeriod? = nil
    var startDay: Int? = nil
}

struct SavedRange: Codable, Hashable, Identifiable {
    var id = UUID()
    var name: String
    var start: Date
    var end: Date
}

enum BudgetPeriod: String, Codable, CaseIterable, Identifiable, Hashable {
    case week, twoWeeks, month, payday
    var id: String { rawValue }
    var title: String {
        switch self {
        case .week: return String(localized: "Неделя")
        case .twoWeeks: return String(localized: "2 недели")
        case .month: return String(localized: "Месяц")
        case .payday: return String(localized: "От зарплаты")
        }
    }
}

struct AppSettings: Codable, Hashable {
    var baseCurrency: String = "EUR"
    var monthlyBudget: Double? = nil
    /// Лимиты по категориям верхнего уровня (id → сумма в основной валюте).
    var categoryLimits: [String: Double] = [:]
    /// Одна сумма на пятницу-вечер … воскресенье.
    var weekendBudget: Double? = nil
    var heroStyle: HeroStyle = .number
    var hideAmounts = false
    var onboardingDone = false
    var lockWithFaceID = false
    var pureBlack = true
    var userName: String = ""
    /// Аватар: эмодзи вместо буквы (пусто — первая буква имени) и цвет фона. Фото лежит отдельным файлом.
    var avatarEmoji: String = ""
    var avatarColor: UInt32 = 0
    var dailyReminder = false
    /// Сколько зарабатываете в час (в основной валюте) — для «цены в часах работы».
    var hourlyRate: Double? = nil
    /// Напоминать накануне о регулярных платежах.
    var paymentReminders = true
    /// Показывать траты в поиске iPhone (без сумм).
    var spotlight = true
    /// Язык распознавания голоса (nil — как язык приложения), например "ro-RO".
    var voiceLanguage: String? = nil
    /// Первый день недели: 1 — воскресенье, 2 — понедельник, 0 — как в системе.
    var firstWeekday = 0
    var haptics = true
    /// Округлять суммы в итогах до целых.
    var roundTotals = false
    /// Напоминание: дни недели (1 = вс … 7 = сб), время и свой текст.
    var reminderDays: [Int] = [1, 2, 3, 4, 5, 6, 7]
    var reminderHour = 21
    var reminderMinute = 0
    var reminderText = ""
    /// Карточки главного экрана: порядок и скрытые.
    /// По умолчанию главная короткая: остальное включается в редакторе.
    var homeOrder: [String] = ["stats", "recent", "week", "metrics", "scoreUpcoming", "goal", "accounts"]
    var homeHidden: [String] = ["streak", "subscriptions", "tracker", "wishlist", "credit", "debts", "work", "trends", "catBudgets"]
    /// Автоматическая резервная копия в iCloud Drive.
    var autoBackup = true
    var lastBackup: Date? = nil
    var saveLocation = false
    var shoppingBudget: Double? = nil
    /// Чипы над клавиатурой, которые пользователь скрыл.
    var entryHidden: [String] = []
    /// Записывать кнопкой, без смахивания.
    var quickAdd = false
    var squareKeys = false
    /// Сохранённые свои периоды аналитики.
    var savedRanges: [SavedRange] = []
    /// Период бюджета: неделя, 2 недели или месяц.
    var budgetPeriod: BudgetPeriod = .month
    /// С какого числа начинается бюджетный месяц (1–28).
    var budgetStartDay = 1
    /// Перенос остатка прошлого периода.
    var budgetRollover = false
    /// Учитывать предстоящие регулярные платежи в остатке.
    var budgetIncludePlanned = false
    var favoriteCurrencies: [String] = []
    /// Встряхнуть iPhone — открыть ввод траты.
    var shakeToAdd = false
    /// 0 — по времени суток, 1 — только имя, 2 — без приветствия.
    var greetingStyle = 0
    var accentHex: UInt32 = Palette.defaultAccent
    /// Переводы на счета вне капитала считаются расходом.
    var transfersAsExpense = false
    var showIncomeOnHome = false
    /// Категории, которые не входят в общий бюджет.
    var budgetExcluded: [String] = []
    /// 0 — тёмная, 1 — как в системе, 2 — светлая.
    /// Тема: 0 — тёмная, 1 — как в системе (по умолчанию), 2 — светлая.
    var theme = 1
    /// Синхронизация между своими устройствами через iCloud.
    var iCloudSync = false
    /// Шрифт: 0 — округлый, 1 — системный, 2 — с засечками, 3 — моноширинный.
    var fontStyle = 0
    /// Значки категорий: 0 — мягкий, 1 — залитый, 2 — стекло, 3 — контур, 4 — яркий.
    var iconStyle = 0
    var squareIcons = true
    /// Фон главной: 0 — точки, 1 — без фона, 2 — свечение, 3 — аврора, 4 — сетка.
    var homeBackground = 2
    /// Полоса показателей на главной: какие и в каком порядке.
    var metrics: [String] = ["avgDay", "count", "quiet", "topCat", "savedRate", "today", "perDay", "biggest", "budgetPct", "runway"]
    /// Чипы над клавиатурой в нужном порядке.
    var entryChipOrder: [String] = []
    /// Кнопки внизу экрана ввода.
    var entryBottom: [String] = ["scan", "voice", "phrase", "templates"]
    /// Главная: 0 — все общие траты, 1 — оплатил я, 2 — моя доля.
    var familyHomeMode = 0
    var tagColors: [String: UInt32] = [:]
    /// Свои бюджеты: «Еда», «Ребёнок» и т.п.
    var customBudgets: [CustomBudget] = []
    /// Лимиты подкатегорий.
    var subLimits: [String: Double] = [:]
    var notificationsOff = false
    /// Тема по времени суток: днём светлая, вечером тёмная.
    var themeByTime = false
    var solidPanels = false
    var shoppingList: [String] = []
    /// Корректировка остатка и долги — как доход/расход (иначе вне статистики).
    var adjustmentAsFlow = false
    var debtAsFlow = false
    /// Свечение за суммой: 0 — сплошное, 1 — диагональное, 2 — радиальное.
    var glowStyle = 0
    var monochrome = false
    /// Сворачивать циферблат в полосу при прокрутке.
    var compactHero = true
    /// Полоса показателей: 0 — пузыри, 1 — классическая строка.
    var metricsStyle = 0
    /// Вместо полосы показателей — кнопки Добавить, Сканировать, Перевести, Аналитика.
    var quickActions = false
    /// Значки показателей: 0 — авто, 1 — цветные, 2 — нейтральные.
    var metricIcons = 0
    /// Счета на главной: 0 — карусель, 1 — стопка; стиль: 0 — цветной, 1 — нейтральный.
    var accountsLayout = 0
    var accountsStyle = 0
    var accountsHidden: [UUID] = []
    /// Последние операции: 0 — список, 1 — компактно.
    var recentStyle = 0
    /// Кнопки на нижней панели главной.
    var homeScanButton = true
    var homeVoiceButton = true
    /// Главная цифра: 0 — остаток бюджета, 1 — доступный баланс счетов.
    var heroValue = 0
    /// Градиент фона: 0 — нет, 1 — тёплый, 2 — холодный, 3 — лесной, 4 — закат.
    var bgGradient = 0
    /// Импорт Apple Pay: продавец в заметке, карта как тег.
    var walletMerchantNote = false
    var walletCardTag = false
    /// Версия оформления: при обновлении один раз включаем новый облик.
    var designVersion = 5
    /// Для кого была последняя трата на питомцев — подставляется в новую.
    var lastPetIDs: [UUID]? = nil

    init() {}

    // Терпимое чтение: отсутствующее или битое поле не сбрасывает остальные настройки.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? def }
        baseCurrency = v(.baseCurrency, "EUR")
        monthlyBudget = (try? c.decodeIfPresent(Double.self, forKey: .monthlyBudget)) ?? nil
        categoryLimits = v(.categoryLimits, [:])
        weekendBudget = (try? c.decodeIfPresent(Double.self, forKey: .weekendBudget)) ?? nil
        heroStyle = v(.heroStyle, .number)
        hideAmounts = v(.hideAmounts, false)
        onboardingDone = v(.onboardingDone, false)
        lockWithFaceID = v(.lockWithFaceID, false)
        pureBlack = v(.pureBlack, true)
        userName = v(.userName, "")
        avatarEmoji = v(.avatarEmoji, "")
        avatarColor = v(.avatarColor, 0)
        dailyReminder = v(.dailyReminder, false)
        hourlyRate = (try? c.decodeIfPresent(Double.self, forKey: .hourlyRate)) ?? nil
        paymentReminders = v(.paymentReminders, true)
        spotlight = v(.spotlight, true)
        voiceLanguage = (try? c.decodeIfPresent(String.self, forKey: .voiceLanguage)) ?? nil
        firstWeekday = v(.firstWeekday, 0)
        haptics = v(.haptics, true)
        roundTotals = v(.roundTotals, false)
        reminderDays = v(.reminderDays, [1, 2, 3, 4, 5, 6, 7])
        reminderHour = v(.reminderHour, 21)
        reminderMinute = v(.reminderMinute, 0)
        reminderText = v(.reminderText, "")
        homeOrder = v(.homeOrder, [])
        homeHidden = v(.homeHidden, [])
        autoBackup = v(.autoBackup, true)
        saveLocation = v(.saveLocation, false)
        shoppingBudget = try? c.decodeIfPresent(Double.self, forKey: .shoppingBudget)
        lastBackup = (try? c.decodeIfPresent(Date.self, forKey: .lastBackup)) ?? nil
        entryHidden = v(.entryHidden, [])
        quickAdd = v(.quickAdd, false)
        squareKeys = v(.squareKeys, false)
        savedRanges = v(.savedRanges, [])
        budgetPeriod = v(.budgetPeriod, .month)
        budgetStartDay = v(.budgetStartDay, 1)
        budgetRollover = v(.budgetRollover, false)
        budgetIncludePlanned = v(.budgetIncludePlanned, false)
        favoriteCurrencies = v(.favoriteCurrencies, [])
        shakeToAdd = v(.shakeToAdd, false)
        greetingStyle = v(.greetingStyle, 0)
        accentHex = v(.accentHex, 0x34D399)
        designVersion = v(.designVersion, 1)
        lastPetIDs = (try? c.decodeIfPresent([UUID].self, forKey: .lastPetIDs)) ?? nil
        transfersAsExpense = v(.transfersAsExpense, false)
        showIncomeOnHome = v(.showIncomeOnHome, false)
        budgetExcluded = v(.budgetExcluded, [])
        theme = v(.theme, 1)
        iCloudSync = v(.iCloudSync, false)
        fontStyle = v(.fontStyle, 0)
        iconStyle = v(.iconStyle, 0)
        squareIcons = v(.squareIcons, false)
        homeBackground = v(.homeBackground, 2)
        metrics = v(.metrics, ["avgDay", "count", "quiet", "topCat", "savedRate", "today", "perDay", "biggest", "budgetPct", "runway"])
        entryChipOrder = v(.entryChipOrder, [])
        entryBottom = v(.entryBottom, ["scan", "voice", "phrase", "templates"])
        // Прежний набор по умолчанию: добавляем «Фразой», чтобы её не приходилось искать.
        if entryBottom == ["scan", "voice", "templates"] { entryBottom = ["scan", "voice", "phrase", "templates"] }
        familyHomeMode = v(.familyHomeMode, 0)
        tagColors = v(.tagColors, [:])
        customBudgets = v(.customBudgets, [])
        subLimits = v(.subLimits, [:])
        notificationsOff = v(.notificationsOff, false)
        themeByTime = v(.themeByTime, false)
        solidPanels = v(.solidPanels, false)
        shoppingList = v(.shoppingList, [])
        adjustmentAsFlow = v(.adjustmentAsFlow, false)
        debtAsFlow = v(.debtAsFlow, false)
        glowStyle = v(.glowStyle, 0)
        monochrome = v(.monochrome, false)
        compactHero = v(.compactHero, true)
        metricsStyle = v(.metricsStyle, 0)
        quickActions = v(.quickActions, false)
        metricIcons = v(.metricIcons, 0)
        accountsLayout = v(.accountsLayout, 0)
        accountsStyle = v(.accountsStyle, 0)
        accountsHidden = v(.accountsHidden, [])
        recentStyle = v(.recentStyle, 0)
        homeScanButton = v(.homeScanButton, true)
        homeVoiceButton = v(.homeVoiceButton, true)
        heroValue = v(.heroValue, 0)
        bgGradient = v(.bgGradient, 0)
        walletMerchantNote = v(.walletMerchantNote, false)
        walletCardTag = v(.walletCardTag, false)
    }
}

// MARK: - Курсы валют

struct FXRates: Codable, Hashable {
    /// Сколько единиц валюты за 1 EUR.
    var rates: [String: Double] = FXRates.fallback
    var updatedAt: Date? = nil

    /// Приблизительные курсы на случай первого запуска без сети.
    static let fallback: [String: Double] = [
        "EUR": 1, "USD": 1.09, "GBP": 0.85, "CHF": 0.94, "RON": 4.97, "PLN": 4.30,
        "CZK": 25.2, "HUF": 395, "BGN": 1.956, "SEK": 11.5, "NOK": 11.7, "DKK": 7.46,
        "TRY": 37.5, "JPY": 163, "CNY": 7.8, "CAD": 1.49, "AUD": 1.65, "ILS": 4.0,
        "BRL": 5.9, "MXN": 20.5, "INR": 91, "KRW": 1480, "SGD": 1.45, "HKD": 8.5,
        "NZD": 1.8, "ZAR": 19.8, "THB": 37.5, "ISK": 150, "IDR": 17_300, "MYR": 4.9, "PHP": 62,
        "UAH": 48, "KZT": 590, "RUB": 95, "GEL": 3.1, "AMD": 450, "MDL": 20.5, "AED": 4.2,
        // Остальной мир — примерные курсы до первого обновления.
        "ALL": 98, "AZN": 1.9, "BAM": 1.956, "BYN": 3.6, "MKD": 61.5, "RSD": 117, "UZS": 14_000, "KGS": 95, "TJS": 11.8,
        "TMT": 3.9, "MNT": 3_800, "SAR": 4.1, "QAR": 4.0, "KWD": 0.34, "BHD": 0.41, "OMR": 0.42, "JOD": 0.78, "LBP": 98_000,
        "EGP": 54, "MAD": 10.8, "TND": 3.4, "DZD": 147, "NGN": 1_700, "KES": 141, "GHS": 16.5, "ETB": 130, "TZS": 2_900,
        "UGX": 4_000, "XOF": 655.96, "XAF": 655.96, "MUR": 50, "SCR": 15.5, "PKR": 305, "BDT": 130, "LKR": 325, "NPR": 146,
        "VND": 28_000, "TWD": 35, "KHR": 4_400, "LAK": 23_500, "MMK": 2_300, "MOP": 8.8, "CLP": 1_030, "COP": 4_500,
        "PEN": 4.1, "ARS": 1_250, "UYU": 45, "PYG": 8_500, "BOB": 7.5, "DOP": 66, "CRC": 550, "GTQ": 8.4, "JMD": 170,
        "TTD": 7.4, "IRR": 46_000, "IQD": 1_420, "AFN": 76, "XCD": 2.95, "FJD": 2.45, "MVR": 16.8,
        "AOA": 1_000, "AWG": 1.96, "BBD": 2.18, "BIF": 3_200, "BMD": 1.09, "BND": 1.45, "BSD": 1.09, "BTN": 91, "BWP": 14.8,
        "BZD": 2.2, "CDF": 3_100, "CVE": 110.3, "DJF": 194, "ERN": 16.4, "GIP": 0.85, "GMD": 76, "GNF": 9_400, "GYD": 228,
        "HNL": 27, "HTG": 143, "KMF": 491, "KYD": 0.91, "LRD": 210, "LSL": 19.8, "LYD": 5.3, "MGA": 5_000, "MRU": 43.5,
        "MWK": 1_890, "MZN": 69.6, "NAD": 19.8, "NIO": 40, "PGK": 4.3, "RWF": 1_500, "SBD": 9.1, "SDG": 650, "SLE": 24.6,
        "SOS": 620, "SRD": 38, "SSP": 1_500, "STN": 24.5, "SZL": 19.8, "TOP": 2.55, "VES": 45, "VUV": 129, "WST": 2.95,
        "XPF": 119.3, "YER": 272, "ZMW": 29, "ZWL": 350, "CUP": 26, "SYP": 14_000, "ANG": 1.95, "HRK": 7.53, "GGP": 0.85,
        // Металлы: унция золота и серебра (курс к евро примерный).
        "XAU": 0.00045, "XAG": 0.036,
        // Крипта — примерный курс, не обновляется.
        "BTC": 0.0000115, "ETH": 0.00033, "USDT": 1.09, "SOL": 0.0062, "TON": 0.21,
        "BNB": 0.0018, "XRP": 0.5, "USDC": 1.09, "TRX": 4.2, "ZEC": 0.025,
        // Палладий и платина: унция.
        "XPD": 0.0011, "XPT": 0.0011,
    ]
    static let crypto: Set<String> = ["BTC", "ETH", "USDT", "SOL", "TON", "BNB", "XRP", "USDC", "TRX", "ZEC", "XAU", "XAG", "XPD", "XPT"]

    func convert(_ amount: Double, from: String, to: String) -> Double {
        if from == to { return amount }
        guard let a = rates[from], let b = rates[to], a > 0 else { return amount }
        return amount / a * b
    }

    func has(_ code: String) -> Bool { rates[code] != nil }
}

// MARK: - Гарантии, смены, активы, бизнес

struct Warranty: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var store: String = ""
    var purchased: Date = Date()
    var months: Int = 24
    var price: Double? = nil
    var currency: String = "EUR"
    var note: String = ""
    var expires: Date { Cal.current.date(byAdding: .month, value: months, to: purchased) ?? purchased }
    var daysLeft: Int { Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: expires).day ?? 0 }
}

struct WorkShift: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date = Date()
    var hours: Double
    var rate: Double
    var currency: String
    var note: String = ""
    var paid: Bool = false
    /// Работа (если их несколько) и перерыв без оплаты.
    var job: String? = nil
    var breakMinutes: Double? = nil
    var paidHours: Double { max(0, hours - (breakMinutes ?? 0) / 60) }
    var earned: Double { paidHours * rate }
}

enum AssetKind: String, Codable, CaseIterable, Identifiable, Hashable {
    case deposit, stocks, crypto, property, vehicle, pension, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .deposit: return String(localized: "Вклад")
        case .stocks: return String(localized: "Акции и фонды")
        case .crypto: return String(localized: "Крипта")
        case .property: return String(localized: "Недвижимость")
        case .vehicle: return String(localized: "Транспорт")
        case .pension: return String(localized: "Пенсионные накопления")
        case .other: return String(localized: "Другое")
        }
    }
    var symbol: String {
        switch self {
        case .deposit: return "building.columns.fill"
        case .stocks: return "chart.line.uptrend.xyaxis"
        case .crypto: return "bitcoinsign.circle.fill"
        case .property: return "house.fill"
        case .vehicle: return "car.fill"
        case .pension: return "figure.walk.circle.fill"
        case .other: return "shippingbox.fill"
        }
    }
}

struct Asset: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: AssetKind
    var value: Double
    var currency: String
    /// Годовая доходность, % (для вкладов — ставка).
    var apy: Double? = nil
    var start: Date = Date()
    var invested: Double? = nil
    /// История цены: дата → стоимость (для графика портфеля).
    var history: [AssetPoint]? = nil
    /// Вклад растёт сам: сложный процент со дня открытия.
    var current: Double {
        guard kind == .deposit, let apy, apy > 0 else { return value }
        let years = max(0, Date().timeIntervalSince(start) / (365.25 * 86_400))
        return value * pow(1 + apy / 100, years)
    }
}

struct AssetPoint: Codable, Hashable {
    var date: Date
    var value: Double
}

struct BusinessInfo: Codable, Hashable {
    /// Налог, % от дохода.
    var taxRate: Double = 0
    var clients: [String] = []
    /// Тег, которым помечены операции бизнеса.
    var tag: String = "бизнес"
    /// Название — когда бизнесов несколько.
    var name: String? = nil
}

// MARK: - Весь файл данных

struct AppData: Codable {
    var schema = 2
    var settings = AppSettings()
    var accounts: [Account] = []
    var categories: [SpendCategory] = DefaultData.categories
    var txns: [Txn] = []
    var recurring: [RecurringPayment] = []
    var goals: [Goal] = []
    var trackers: [AbstainTracker] = []
    var rules: [MerchantRule] = []
    var templates: [TxnTemplate] = []
    var history: [HistoryEvent] = []
    var rates = FXRates()
    var pinnedAccountIDs: [UUID] = []
    var wishes: [Wish] = []
    var trips: [Trip] = []
    var debts: [Debt] = []
    var family = FamilyState()
    var familyFeed: [FamilyTxn] = []
    var warranties: [Warranty] = []
    var shifts: [WorkShift] = []
    var assets: [Asset] = []
    var business = BusinessInfo()
    /// Второй и следующие бизнесы.
    var moreBusinesses: [BusinessInfo] = []
    var tagPlans: [String: TagPlan] = [:]
    var loyaltyCards: [LoyaltyCard] = []
    /// Цены товаров из чеков: как менялись и где дешевле.
    var prices: [PricePoint] = []
    /// Мои питомцы — для разбивки трат по каждому.
    var pets: [Pet] = []

    init() {}

    // Терпимое чтение: новые поля в будущих версиях не ломают старые файлы.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = (try? c.decodeIfPresent(Int.self, forKey: .schema)) ?? 2
        settings = (try? c.decodeIfPresent(AppSettings.self, forKey: .settings)) ?? AppSettings()
        accounts = (try? c.decodeIfPresent([Account].self, forKey: .accounts)) ?? []
        categories = (try? c.decodeIfPresent([SpendCategory].self, forKey: .categories)) ?? DefaultData.categories
        txns = (try? c.decodeIfPresent([Txn].self, forKey: .txns)) ?? []
        recurring = (try? c.decodeIfPresent([RecurringPayment].self, forKey: .recurring)) ?? []
        goals = (try? c.decodeIfPresent([Goal].self, forKey: .goals)) ?? []
        trackers = (try? c.decodeIfPresent([AbstainTracker].self, forKey: .trackers)) ?? []
        rules = (try? c.decodeIfPresent([MerchantRule].self, forKey: .rules)) ?? []
        templates = (try? c.decodeIfPresent([TxnTemplate].self, forKey: .templates)) ?? []
        history = (try? c.decodeIfPresent([HistoryEvent].self, forKey: .history)) ?? []
        rates = (try? c.decodeIfPresent(FXRates.self, forKey: .rates)) ?? FXRates()
        pinnedAccountIDs = (try? c.decodeIfPresent([UUID].self, forKey: .pinnedAccountIDs)) ?? []
        wishes = (try? c.decodeIfPresent([Wish].self, forKey: .wishes)) ?? []
        trips = (try? c.decodeIfPresent([Trip].self, forKey: .trips)) ?? []
        debts = (try? c.decodeIfPresent([Debt].self, forKey: .debts)) ?? []
        family = (try? c.decodeIfPresent(FamilyState.self, forKey: .family)) ?? FamilyState()
        familyFeed = (try? c.decodeIfPresent([FamilyTxn].self, forKey: .familyFeed)) ?? []
        warranties = (try? c.decodeIfPresent([Warranty].self, forKey: .warranties)) ?? []
        shifts = (try? c.decodeIfPresent([WorkShift].self, forKey: .shifts)) ?? []
        assets = (try? c.decodeIfPresent([Asset].self, forKey: .assets)) ?? []
        business = (try? c.decodeIfPresent(BusinessInfo.self, forKey: .business)) ?? BusinessInfo()
        moreBusinesses = (try? c.decodeIfPresent([BusinessInfo].self, forKey: .moreBusinesses)) ?? []
        tagPlans = (try? c.decodeIfPresent([String: TagPlan].self, forKey: .tagPlans)) ?? [:]
        loyaltyCards = (try? c.decodeIfPresent([LoyaltyCard].self, forKey: .loyaltyCards)) ?? []
        prices = (try? c.decodeIfPresent([PricePoint].self, forKey: .prices)) ?? []
        pets = (try? c.decodeIfPresent([Pet].self, forKey: .pets)) ?? []
    }
}

// MARK: - Данные по умолчанию

enum DefaultData {
    /// Ключи названий стандартных категорий: по ним название меняется вместе с языком приложения.
    static let categoryKeys: [String: String] = [
        "food": "Продукты",
        "food.super": "Супермаркет",
        "food.market": "Рынок",
        "cafe": "Кафе и рестораны",
        "cafe.coffee": "Кофе",
        "cafe.bar": "Бары",
        "cafe.delivery": "Доставка",
        "transport": "Транспорт",
        "transport.taxi": "Такси",
        "transport.fuel": "Топливо",
        "transport.public": "Общественный",
        "transport.parking": "Парковка",
        "home": "Дом",
        "home.rent": "Аренда",
        "home.utilities": "Коммуналка",
        "home.repair": "Ремонт и уют",
        "bills": "Связь и подписки",
        "bills.phone": "Связь и интернет",
        "bills.subs": "Подписки",
        "shopping": "Покупки",
        "shopping.clothes": "Одежда",
        "shopping.tech": "Техника",
        "health": "Здоровье",
        "health.pharmacy": "Аптека",
        "health.sport": "Спорт",
        "health.beauty": "Красота",
        "fun": "Развлечения",
        "travel": "Путешествия",
        "edu": "Образование",
        "gifts": "Подарки",
        "pets": "Питомцы",
        "kids": "Дети",
        "fees": "Комиссии и налоги",
        "other": "Другое",
        "in.salary": "Зарплата",
        "in.freelance": "Подработка",
        "in.business": "Бизнес",
        "in.gift": "Подарки",
        "in.refund": "Возвраты",
        "in.other": "Другое",
        "food.snacks": "Снеки и сладкое",
        "transport.train": "Поезда",
        "transport.flights": "Авиабилеты",
        "transport.bike": "Велосипед и самокат",
        "transport.service": "Автосервис",
        "home.furniture": "Мебель",
        "home.cleaning": "Уборка",
        "home.services": "Услуги",
        "home.insurance": "Страховка жилья",
        "bills.tv": "ТВ",
        "bills.software": "Софт и облако",
        "bills.music": "Музыка",
        "shopping.homegarden": "Дом и сад",
        "shopping.books": "Книги",
        "health.dentist": "Стоматология",
        "health.doctor": "Врачи",
        "fun.games": "Игры",
        "fun.events": "Кино и концерты",
        "fun.hobby": "Хобби",
        "travel.hotel": "Жильё в поездке",
        "travel.tours": "Экскурсии",
        "edu.courses": "Курсы",
        "kids.nanny": "Няня",
        "kids.school": "Школа и кружки",
        "kids.toys": "Игрушки",
        "fees.tax": "Налоги",
        "fees.bank": "Комиссии банка",
        "fees.insurance": "Страхование",
        "charity": "Благотворительность",
        "in.bonus": "Бонусы",
        "in.invest": "Инвестиции",
        "in.sale": "Продажа вещей",
        "in.payouts": "Выплаты и пособия",
        "in.cashback": "Кэшбэк",
        "health.mental": "Психолог",
        "health.haircut": "Стрижка",
        "health.skincare": "Уход за собой",
        "health.spa": "Спа и массаж",
        "pets.food": "Корм",
        "pets.treats": "Лакомства",
        "pets.vet": "Ветеринар",
        "pets.meds": "Лекарства и обработки",
        "pets.grooming": "Груминг",
        "pets.care": "Уход и гигиена",
        "pets.litter": "Наполнитель и пелёнки",
        "pets.supplies": "Аксессуары",
        "pets.toys": "Игрушки",
        "pets.training": "Дрессировка",
        "pets.boarding": "Передержка и выгул",
        "pets.insurance": "Страховка",
        "pets.other": "Другое",
        "transport.rental": "Аренда авто",
        "travel.vacation": "Отдых",
        "edu.tuition": "Обучение",
    ]

    /// Стандартные категории, которые человек не переименовывал, получают название на текущем языке.
    /// Название считается «не тронутым», если совпадает с переводом своего ключа на любой из языков приложения.
    @discardableResult
    static func relocalizeNames(_ cats: inout [SpendCategory]) -> Bool {
        let bundles: [Bundle] = Bundle.main.localizations.compactMap { l in
            Bundle.main.path(forResource: l, ofType: "lproj").flatMap(Bundle.init(path:))
        }
        var changed = false
        for i in cats.indices {
            guard let key = categoryKeys[cats[i].id] else { continue }
            var variants: Set<String> = [key]
            for b in bundles { variants.insert(b.localizedString(forKey: key, value: key, table: nil)) }
            let now = String(localized: String.LocalizationValue(key))
            if cats[i].name != now, variants.contains(cats[i].name) {
                cats[i].name = now
                changed = true
            }
        }
        return changed
    }

    static func cat(_ id: String, _ name: String, _ symbol: String, _ color: UInt32, parent: String? = nil, kind: TxKind = .expense, _ order: Int) -> SpendCategory {
        SpendCategory(id: id, name: name, symbol: symbol, colorHex: color, parentID: parent, kind: kind, order: order)
    }

    static let categories: [SpendCategory] = [
        cat("food", String(localized: "Продукты"), "cart.fill", 0x4ADE80, 0),
        cat("food.super", String(localized: "Супермаркет"), "basket.fill", 0x4ADE80, parent: "food", 0),
        cat("food.market", String(localized: "Рынок"), "carrot.fill", 0x4ADE80, parent: "food", 1),

        cat("cafe", String(localized: "Кафе и рестораны"), "fork.knife", 0xFB923C, 1),
        cat("cafe.coffee", String(localized: "Кофе"), "cup.and.saucer.fill", 0xFB923C, parent: "cafe", 0),
        cat("cafe.bar", String(localized: "Бары"), "wineglass.fill", 0xFB923C, parent: "cafe", 1),
        cat("cafe.delivery", String(localized: "Доставка"), "takeoutbag.and.cup.and.straw.fill", 0xFB923C, parent: "cafe", 2),

        cat("transport", String(localized: "Транспорт"), "car.fill", 0x60A5FA, 2),
        cat("transport.taxi", String(localized: "Такси"), "car.side.fill", 0x60A5FA, parent: "transport", 0),
        cat("transport.fuel", String(localized: "Топливо"), "fuelpump.fill", 0x60A5FA, parent: "transport", 1),
        cat("transport.public", String(localized: "Общественный"), "bus.fill", 0x60A5FA, parent: "transport", 2),
        cat("transport.parking", String(localized: "Парковка"), "parkingsign.circle.fill", 0x60A5FA, parent: "transport", 3),

        cat("home", String(localized: "Дом"), "house.fill", 0xA78BFA, 3),
        cat("home.rent", String(localized: "Аренда"), "key.fill", 0xA78BFA, parent: "home", 0),
        cat("home.utilities", String(localized: "Коммуналка"), "bolt.fill", 0xA78BFA, parent: "home", 1),
        cat("home.repair", String(localized: "Ремонт и уют"), "paintbrush.fill", 0xA78BFA, parent: "home", 2),

        cat("bills", String(localized: "Связь и подписки"), "antenna.radiowaves.left.and.right", 0xF472B6, 4),
        cat("bills.phone", String(localized: "Связь и интернет"), "wifi", 0xF472B6, parent: "bills", 0),
        cat("bills.subs", String(localized: "Подписки"), "play.rectangle.fill", 0xF472B6, parent: "bills", 1),

        cat("shopping", String(localized: "Покупки"), "bag.fill", 0xFBBF24, 5),
        cat("shopping.clothes", String(localized: "Одежда"), "tshirt.fill", 0xFBBF24, parent: "shopping", 0),
        cat("shopping.tech", String(localized: "Техника"), "desktopcomputer", 0xFBBF24, parent: "shopping", 1),

        cat("health", String(localized: "Здоровье"), "heart.fill", 0xFB7185, 6),
        cat("health.pharmacy", String(localized: "Аптека"), "pills.fill", 0xFB7185, parent: "health", 0),
        cat("health.sport", String(localized: "Спорт"), "figure.run", 0xFB7185, parent: "health", 1),
        cat("health.beauty", String(localized: "Красота"), "sparkles", 0xFB7185, parent: "health", 2),

        cat("fun", String(localized: "Развлечения"), "gamecontroller.fill", 0xE879F9, 7),
        cat("travel", String(localized: "Путешествия"), "airplane", 0x22D3EE, 8),
        cat("edu", String(localized: "Образование"), "graduationcap.fill", 0x818CF8, 9),
        cat("gifts", String(localized: "Подарки"), "gift.fill", 0xFF6B5E, 10),
        cat("pets", String(localized: "Питомцы"), "pawprint.fill", 0xD6A36A, 11),
        cat("kids", String(localized: "Дети"), "figure.and.child.holdinghands", 0x38BDF8, 12),
        cat("fees", String(localized: "Комиссии и налоги"), "percent", 0x94A3B8, 13),
        cat("other", String(localized: "Другое"), "square.grid.2x2.fill", 0x94A3B8, 14),

        cat("in.salary", String(localized: "Зарплата"), "banknote.fill", 0x34D399, kind: .income, 0),
        cat("in.freelance", String(localized: "Подработка"), "briefcase.fill", 0x22D3EE, kind: .income, 1),
        cat("in.business", String(localized: "Бизнес"), "storefront.fill", 0x60A5FA, kind: .income, 2),
        cat("in.gift", String(localized: "Подарки"), "gift.fill", 0xF472B6, kind: .income, 3),
        cat("in.refund", String(localized: "Возвраты"), "arrow.uturn.backward.circle.fill", 0xFBBF24, kind: .income, 4),
        cat("in.other", String(localized: "Другое"), "plus.circle.fill", 0x94A3B8, kind: .income, 5),
        // Расширенный набор подкатегорий
        cat("food.snacks", String(localized: "Снеки и сладкое"), "popcorn.fill", 0x4ADE80, parent: "food", 2),
        cat("transport.train", String(localized: "Поезда"), "tram.fill", 0x60A5FA, parent: "transport", 4),
        cat("transport.flights", String(localized: "Авиабилеты"), "airplane.departure", 0x60A5FA, parent: "transport", 5),
        cat("transport.bike", String(localized: "Велосипед и самокат"), "bicycle", 0x60A5FA, parent: "transport", 6),
        cat("transport.service", String(localized: "Автосервис"), "wrench.and.screwdriver.fill", 0x60A5FA, parent: "transport", 7),
        cat("home.furniture", String(localized: "Мебель"), "sofa.fill", 0xA78BFA, parent: "home", 3),
        cat("home.cleaning", String(localized: "Уборка"), "bubbles.and.sparkles.fill", 0xA78BFA, parent: "home", 4),
        cat("home.services", String(localized: "Услуги"), "hammer.fill", 0xA78BFA, parent: "home", 5),
        cat("home.insurance", String(localized: "Страховка жилья"), "checkmark.shield.fill", 0xA78BFA, parent: "home", 6),
        cat("bills.tv", String(localized: "ТВ"), "tv.fill", 0xF472B6, parent: "bills", 2),
        cat("bills.software", String(localized: "Софт и облако"), "icloud.fill", 0xF472B6, parent: "bills", 3),
        cat("bills.music", String(localized: "Музыка"), "music.note", 0xF472B6, parent: "bills", 4),
        cat("shopping.homegarden", String(localized: "Дом и сад"), "leaf.fill", 0xFBBF24, parent: "shopping", 2),
        cat("shopping.books", String(localized: "Книги"), "book.fill", 0xFBBF24, parent: "shopping", 3),
        cat("health.dentist", String(localized: "Стоматология"), "mouth.fill", 0xFB7185, parent: "health", 3),
        cat("health.doctor", String(localized: "Врачи"), "stethoscope", 0xFB7185, parent: "health", 4),
        cat("fun.games", String(localized: "Игры"), "gamecontroller.fill", 0xE879F9, parent: "fun", 0),
        cat("fun.events", String(localized: "Кино и концерты"), "ticket.fill", 0xE879F9, parent: "fun", 1),
        cat("fun.hobby", String(localized: "Хобби"), "paintpalette.fill", 0xE879F9, parent: "fun", 2),
        cat("travel.hotel", String(localized: "Жильё в поездке"), "bed.double.fill", 0x22D3EE, parent: "travel", 0),
        cat("travel.tours", String(localized: "Экскурсии"), "map.fill", 0x22D3EE, parent: "travel", 1),
        cat("edu.courses", String(localized: "Курсы"), "book.closed.fill", 0x818CF8, parent: "edu", 0),
        cat("kids.nanny", String(localized: "Няня"), "figure.2.and.child.holdinghands", 0x38BDF8, parent: "kids", 0),
        cat("kids.school", String(localized: "Школа и кружки"), "backpack.fill", 0x38BDF8, parent: "kids", 1),
        cat("kids.toys", String(localized: "Игрушки"), "teddybear.fill", 0x38BDF8, parent: "kids", 2),
        cat("fees.tax", String(localized: "Налоги"), "building.columns.fill", 0x94A3B8, parent: "fees", 0),
        cat("fees.bank", String(localized: "Комиссии банка"), "creditcard.fill", 0x94A3B8, parent: "fees", 1),
        cat("fees.insurance", String(localized: "Страхование"), "umbrella.fill", 0x94A3B8, parent: "fees", 2),
        cat("charity", String(localized: "Благотворительность"), "hand.raised.fill", 0x4ADE80, 13),
        cat("in.bonus", String(localized: "Бонусы"), "star.fill", 0xFBBF24, kind: .income, 6),
        cat("in.invest", String(localized: "Инвестиции"), "chart.line.uptrend.xyaxis", 0x34D399, kind: .income, 7),
        cat("in.sale", String(localized: "Продажа вещей"), "tag.fill", 0x60A5FA, kind: .income, 8),
        cat("in.payouts", String(localized: "Выплаты и пособия"), "building.columns.fill", 0xA78BFA, kind: .income, 9),
        cat("in.cashback", String(localized: "Кэшбэк"), "arrow.triangle.2.circlepath", 0x22D3EE, kind: .income, 10),
        cat("health.mental", String(localized: "Психолог"), "brain.head.profile", 0xFB7185, parent: "health", 5),
        cat("health.haircut", String(localized: "Стрижка"), "scissors", 0xFB7185, parent: "health", 6),
        cat("health.skincare", String(localized: "Уход за собой"), "drop.fill", 0xFB7185, parent: "health", 7),
        cat("health.spa", String(localized: "Спа и массаж"), "leaf.fill", 0xFB7185, parent: "health", 8),
        cat("pets.food", String(localized: "Корм"), "fork.knife", 0xD6A36A, parent: "pets", 0),
        cat("pets.treats", String(localized: "Лакомства"), "birthday.cake.fill", 0xD6A36A, parent: "pets", 1),
        cat("pets.vet", String(localized: "Ветеринар"), "cross.case.fill", 0xD6A36A, parent: "pets", 2),
        cat("pets.meds", String(localized: "Лекарства и обработки"), "pills.fill", 0xD6A36A, parent: "pets", 3),
        cat("pets.grooming", String(localized: "Груминг"), "scissors", 0xD6A36A, parent: "pets", 4),
        cat("pets.care", String(localized: "Уход и гигиена"), "drop.fill", 0xD6A36A, parent: "pets", 5),
        cat("pets.litter", String(localized: "Наполнитель и пелёнки"), "square.stack.3d.down.right.fill", 0xD6A36A, parent: "pets", 6),
        cat("pets.supplies", String(localized: "Аксессуары"), "bed.double.fill", 0xD6A36A, parent: "pets", 7),
        cat("pets.toys", String(localized: "Игрушки"), "tennisball.fill", 0xD6A36A, parent: "pets", 8),
        cat("pets.training", String(localized: "Дрессировка"), "figure.walk", 0xD6A36A, parent: "pets", 9),
        cat("pets.boarding", String(localized: "Передержка и выгул"), "house.fill", 0xD6A36A, parent: "pets", 10),
        cat("pets.insurance", String(localized: "Страховка"), "shield.lefthalf.filled", 0xD6A36A, parent: "pets", 11),
        cat("pets.other", String(localized: "Другое"), "ellipsis.circle.fill", 0xD6A36A, parent: "pets", 12),
        cat("transport.rental", String(localized: "Аренда авто"), "car.fill", 0x60A5FA, parent: "transport", 8),
        cat("travel.vacation", String(localized: "Отдых"), "sun.max.fill", 0x22D3EE, parent: "travel", 2),
        cat("edu.tuition", String(localized: "Обучение"), "graduationcap.fill", 0x818CF8, parent: "edu", 1),
    ]

    /// Новые стандартные подкатегории для тех, кто начал раньше: добавляются один раз, если есть родитель.
    /// Один раз при обновлении: новые подкатегории питомцев. «Товары для питомцев» становятся «Аксессуарами»,
    /// только если человек не переименовал их сам; траты остаются на месте.
    static func migratePets(_ cats: inout [SpendCategory]) {
        guard cats.contains(where: { $0.id == "pets" }) else { return }
        if let i = cats.firstIndex(where: { $0.id == "pets.supplies" }) {
            let old: Set<String> = ["Товары для питомцев", String(localized: "Товары для питомцев")]
            if old.contains(cats[i].name) { cats[i].name = String(localized: "Аксессуары") }
            if cats[i].symbol == "cart.fill" { cats[i].symbol = "bed.double.fill" }
        }
        // Порядок старых трёх — под новый список, если его не меняли.
        let oldOrder = ["pets.food": 0, "pets.vet": 1, "pets.supplies": 2]
        let newOrder = Dictionary(uniqueKeysWithValues: categories.filter { $0.parentID == "pets" }.map { ($0.id, $0.order) })
        for i in cats.indices where oldOrder[cats[i].id] == cats[i].order { cats[i].order = newOrder[cats[i].id] ?? cats[i].order }
        addMissing(to: &cats)
    }

    static func addMissing(to cats: inout [SpendCategory]) {
        let ids = Set(cats.map(\.id))
        for c in categories where !ids.contains(c.id) {
            guard let p = c.parentID, ids.contains(p) else { continue }
            cats.append(c)
        }
    }

    static func accounts(currency: String) -> [Account] {
        [
            Account(name: String(localized: "Карта"), kind: .card, currency: currency, colorHex: 0x60A5FA, isDefault: true),
            Account(name: String(localized: "Наличные"), kind: .cash, currency: currency, colorHex: 0x34D399),
        ]
    }

    /// Валюта по региону телефона.
    static var regionCurrency: String {
        let code = Locale.current.currency?.identifier ?? "EUR"
        return FXRates.fallback[code] != nil ? code : "EUR"
    }

    static let currencies = ["EUR", "USD", "RON", "UAH", "KZT", "GBP", "CHF", "PLN", "CZK", "HUF", "BGN", "TRY", "SEK", "NOK", "DKK", "JPY", "CNY", "CAD", "AUD", "ILS"]
}


// MARK: - График платежа с учётом своего интервала

extension RecurringPayment {
    /// Свой график, если задан: (число, единица календаря).
    var customStep: (n: Int, unit: Calendar.Component)? {
        guard let n = everyN, n > 0, let u = everyUnit else { return nil }
        switch u {
        case "day": return (n, .day)
        case "week": return (n * 7, .day)
        case "month": return (n, .month)
        case "year": return (n, .year)
        default: return nil
        }
    }

    func nextAfter(_ date: Date) -> Date {
        guard let s = customStep else { return interval.next(after: date) }
        return Cal.current.date(byAdding: s.unit, value: s.n, to: date) ?? date
    }

    func previousBefore(_ date: Date) -> Date {
        guard let s = customStep else {
            // Обратный шаг: то же смещение со знаком минус.
            let f = interval.next(after: date)
            let comps = Cal.current.dateComponents([.year, .month, .day], from: date, to: f)
            return Cal.current.date(byAdding: DateComponents(year: -(comps.year ?? 0), month: -(comps.month ?? 0), day: -(comps.day ?? 0)), to: date) ?? date
        }
        return Cal.current.date(byAdding: s.unit, value: -s.n, to: date) ?? date
    }

    /// Сколько платежей в месяц.
    var perMonthRate: Double {
        guard let n = everyN, n > 0, let u = everyUnit else { return interval.perMonth }
        switch u {
        case "day": return 365.0 / 12.0 / Double(n)
        case "week": return 52.0 / 12.0 / Double(n)
        case "month": return 1.0 / Double(n)
        case "year": return 1.0 / 12.0 / Double(n)
        default: return interval.perMonth
        }
    }

    var scheduleTitle: String {
        guard let n = everyN, n > 0, let u = everyUnit else { return interval.title }
        switch u {
        case "day": return String(localized: "Раз в \(n) дн.")
        case "week": return String(localized: "Раз в \(n) нед.")
        case "month": return String(localized: "Раз в \(n) мес.")
        default: return String(localized: "Раз в \(n) г.")
        }
    }

    var scheduleShort: String {
        guard let n = everyN, n > 0, let u = everyUnit else { return interval.short }
        switch u {
        case "day": return String(localized: "\(n) дн")
        case "week": return String(localized: "\(n) нед")
        case "month": return String(localized: "\(n) мес")
        default: return String(localized: "\(n) г")
        }
    }
}


// MARK: - Карты лояльности

struct LoyaltyCard: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var code: String
    /// ean13, code128, qr, pdf417, aztec.
    var format: String = "code128"
    var colorHex: UInt32 = 0xF97316
    /// Как магазин пишется в тратах: по этим словам карта узнаёт свои покупки.
    var merchants: [String] = []
    var note: String? = nil
    var lastShown: Date? = nil
    /// Обычная скидка в процентах: для покупок, где точная скидка не отмечена.
    var percent: Double? = nil
}


// MARK: - Цены товаров

struct PricePoint: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    /// Ключ товара: без регистра, знаков и лишних пробелов — «Lapte 1,5L» и «LAPTE 1.5 L» совпадут.
    var key: String
    var price: Double
    var currency: String
    var merchant: String
    var date: Date

    static func key(_ name: String) -> String {
        let s = name.lowercased().folding(options: .diacriticInsensitive, locale: nil)
        let kept = s.map { $0.isLetter || $0.isNumber ? $0 : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }
}
