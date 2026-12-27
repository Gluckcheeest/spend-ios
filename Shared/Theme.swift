import SwiftUI
import UIKit

/// Цвета Spend: чёрный и холодная белая бумага, абрикосовый акцент, коралл для перерасхода.
enum Palette {
    /// Цвет, который сам меняется в светлой и тёмной теме.
    static func dyn(_ dark: UInt32, _ light: UInt32) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .light ? UIColor(Color(hex: light)) : UIColor(Color(hex: dark)) })
    }
    /// «Чистый чёрный» по умолчанию; без него — мягкий графитовый фон.
    static var pureBlack: Bool = {
        (UserDefaults(suiteName: SharedStore.appGroup)?.object(forKey: "pureBlack") as? Bool) ?? true
    }()
    static func setPureBlack(_ on: Bool) {
        pureBlack = on
        UserDefaults(suiteName: SharedStore.appGroup)?.set(on, forKey: "pureBlack")
    }
    // Тёплый графит: базовые цвета — в Colors.xcassets (светлая, тёмная тема, повышенный контраст).
    static var bg: Color { pureBlack ? Color("Background") : Color("BackgroundSoft") }
    static let card = Color("Surface")
    static let cardHi = Color("SurfaceRaised")
    /// Карточка поверх стеклянного листа: полупрозрачная, светлее стекла.
    static func surfaceOnGlass(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color.white.opacity(0.07) : Color.white.opacity(0.94)
    }
    static let ink = Color("TextPrimary")
    /// Текст и значки поверх заливки цветом `ink` (основные кнопки, активные чипы).
    static let onInk = Color("TextOnPrimary")
    /// Цвет кнопок, ссылок и значков управления: нейтральный, как текст. Акцент — только для света, кольца и данных.
    static let control = ink
    static let onControl = onInk
    static let stroke = ink.opacity(0.07)
    static let muted = Color("TextSecondary")
    static let faint = Color("TextTertiary")
    /// «Без цвета»: акцент — цвет текста (чёрный в светлой теме, белый в тёмной). Он же по умолчанию.
    static let monoAccent: UInt32 = 0x000001
    static let defaultAccent: UInt32 = monoAccent
    static var isMono: Bool { accentHex == monoAccent }
    /// Цвет образца акцента: у «без цвета» — цвет текста.
    static func swatch(_ hex: UInt32) -> Color { hex == monoAccent ? ink : Color(hex: hex) }
    /// Текст и значки поверх заливки акцентом.
    static var onAccent: Color { isMono ? onInk : Color.black.opacity(0.85) }
    /// Акцент выбирается в настройках; хранится в общей папке, чтобы виджеты красились так же.
    static var accentHex: UInt32 = {
        let v = UserDefaults(suiteName: SharedStore.appGroup)?.integer(forKey: "accentHex") ?? 0
        return v > 0 ? UInt32(v) : defaultAccent
    }()
    /// В светлой теме акцент насыщеннее и чуть к красному: абрикос читается коралловым, а не горчичным.
    static var accent: Color {
        let hex = accentHex
        if hex == monoAccent { return ink }
        return Color(UIColor { $0.userInterfaceStyle == .light ? shift(hex, hue: -0.03, sat: 1.3, bri: 0.92) : UIColor(Color(hex: hex)) })
    }
    /// Второй тон акцента (сдвиг к розовому): градиент кольца и живой свет.
    static var accent2: Color {
        let hex = accentHex
        if hex == monoAccent { return dyn(0xC8CCD6, 0x6B7080) }
        return Color(UIColor { $0.userInterfaceStyle == .light ? shift(hex, hue: -0.09, sat: 1.25, bri: 0.92) : shift(hex, hue: -0.075, sat: 1.08, bri: 1) })
    }
    /// Третий тон: начало дуги кольца. В тёмной — к золоту, в светлой — к розовому (золото на белом читается жёлтым).
    static var accent3: Color {
        let hex = accentHex
        if hex == monoAccent { return dyn(0x8A8F9C, 0xA2A7B4) }
        return Color(UIColor { $0.userInterfaceStyle == .light ? shift(hex, hue: -0.06, sat: 1.1, bri: 0.98) : shift(hex, hue: 0.05, sat: 0.95, bri: 1) })
    }
    static func shift(_ hex: UInt32, hue: CGFloat, sat: CGFloat, bri: CGFloat) -> UIColor {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(Color(hex: hex)).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        var nh = h + hue
        if nh < 0 { nh += 1 }
        if nh > 1 { nh -= 1 }
        return UIColor(hue: nh, saturation: min(1, s * sat), brightness: min(1, b * bri), alpha: 1)
    }
    static let accents: [UInt32] = [monoAccent, 0xFFB27A, 0x34D399, 0x60A5FA, 0xA78BFA, 0xF472B6, 0xFBBF24, 0x22D3EE]
    static func setAccent(_ hex: UInt32) {
        accentHex = hex
        UserDefaults(suiteName: SharedStore.appGroup)?.set(Int(hex), forKey: "accentHex")
    }
    static let coral = Color("Expense")
    static let income = Color("Income")
    static let cyan = dyn(0x22D3EE, 0x0891B2)
    static let orange = dyn(0xFB923C, 0xEA580C)
    static let lime = dyn(0x4ADE80, 0x16A34A)
    static let sky = dyn(0x38BDF8, 0x0284C7)
    static let magenta = dyn(0xE879F9, 0xC026D3)
    static let slate = dyn(0x94A3B8, 0x64748B)
    static let blue = dyn(0x60A5FA, 0x3B82F6)
    static let violet = dyn(0xA78BFA, 0x8B5CF6)
    /// Холодный второй свет шапок и фон главной — как в референсах тёмной темы.
    static let indigo = dyn(0x818CF8, 0x6366F1)
    static let amber = dyn(0xFBBF24, 0xE58600)

    /// Цвета для счетов, категорий и целей.
    /// «Без цвета»: значок категории монохромный, пока цвет не выбран.
    static let neutralSwatch: UInt32 = 0x94A3B8
    static let swatches: [UInt32] = [
        0x34D399, 0x4ADE80, 0x22D3EE, 0x60A5FA, 0x818CF8, 0xA78BFA,
        0xE879F9, 0xF472B6, 0xFB7185, 0xFF6B5E, 0xFB923C, 0xFBBF24,
        0xD6A36A, 0x94A3B8,
    ]
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

// MARK: - Деньги

enum Money {
    private static var cache: [String: NumberFormatter] = [:]
    private static let lock = NSLock()

    private static let knownSymbols: [String: String] = [
        "EUR": "€", "USD": "$", "GBP": "£", "UAH": "₴", "KZT": "₸", "RUB": "₽", "PLN": "zł", "RON": "lei",
        "JPY": "¥", "CNY": "¥", "TRY": "₺", "ILS": "₪", "INR": "₹", "KRW": "₩", "CHF": "CHF", "GEL": "₾",
        "BTC": "₿", "ETH": "Ξ",
    ]

    /// Свои символы валют (долгое нажатие на валюту в настройках).
    static var customSymbols: [String: String] {
        (UserDefaults(suiteName: SharedStore.appGroup)?.dictionary(forKey: "customSymbols") as? [String: String]) ?? [:]
    }

    static func setSymbol(_ symbol: String?, for code: String) {
        var d = customSymbols
        d[code] = (symbol?.isEmpty == false) ? symbol : nil
        UserDefaults(suiteName: SharedStore.appGroup)?.set(d, forKey: "customSymbols")
        lock.lock(); cache = [:]; lock.unlock()
    }

    private static func formatter(_ code: String, fraction: Int) -> NumberFormatter {
        let key = "\(code)-\(fraction)"
        lock.lock(); defer { lock.unlock() }
        if let f = cache[key] { return f }
        let f = NumberFormatter()
        f.numberStyle = .currency
        f.locale = AppLocale.locale
        f.currencyCode = code
        // Некоторые локали показывают чужие валюты кодом («EUR») — подставляем привычный знак.
        if f.currencySymbol == code, let sym = knownSymbols[code] { f.currencySymbol = sym }
        if let own = customSymbols[code] { f.currencySymbol = own }
        // Крипта и металлы — до 6 знаков, иначе 0,000012 BTC превратится в ноль.
        if FXRates.crypto.contains(code) && code != "USDT" {
            f.minimumFractionDigits = 0
            f.maximumFractionDigits = 6
            cache[key] = f
            return f
        }
        f.minimumFractionDigits = fraction
        f.maximumFractionDigits = fraction
        cache[key] = f
        return f
    }

    /// «1 234,56 €»
    static func format(_ value: Double, _ code: String) -> String {
        formatter(code, fraction: Prefs.roundTotals ? 0 : 2).string(from: NSNumber(value: value)) ?? "\(value) \(code)"
    }

    /// «1 235 €» — без копеек, для графиков и плиток.
    static func short(_ value: Double, _ code: String) -> String {
        formatter(code, fraction: 0).string(from: NSNumber(value: value.rounded())) ?? "\(Int(value)) \(code)"
    }

    /// Компактно: «12,4 тыс. €».
    static func compact(_ value: Double, _ code: String) -> String {
        let a = abs(value)
        func one(_ v: Double) -> String { String(format: "%.1f", v).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator) }
        if a >= 1_000_000 { return String(localized: "\(one(value / 1_000_000)) млн \(symbol(code))") }
        if a >= 10_000 { return String(localized: "\(one(value / 1_000)) тыс. \(symbol(code))") }
        return short(value, code)
    }

    /// Со знаком: «−12,00 €» / «+500,00 €».
    static func signed(_ value: Double, _ code: String, kind: TxKind) -> String {
        switch kind {
        case .expense: return "−" + format(value, code)
        case .income: return "+" + format(value, code)
        case .transfer: return format(value, code)
        }
    }

    /// Символ валюты перед числом («€12»), как принято в языке интерфейса.
    static func symbolFirst(_ code: String) -> Bool {
        let f = formatter(code, fraction: 0)
        return !(f.positivePrefix ?? "").trimmingCharacters(in: .whitespaces).isEmpty
    }

    static func symbol(_ code: String) -> String {
        let s = formatter(code, fraction: 0).currencySymbol ?? code
        return s.isEmpty ? code : s
    }

    /// Целая часть с разделителями и копейки отдельно — для крупных цифр.
    static func parts(_ value: Double) -> (whole: String, cents: String) {
        let total = Int((abs(value) * 100).rounded())
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = AppLocale.locale
        f.maximumFractionDigits = 0
        let whole = f.string(from: NSNumber(value: total / 100)) ?? "\(total / 100)"
        return ((value < 0 ? "−" : "") + whole, AppLocale.decimalSeparator + String(format: "%02d", total % 100))
    }
}

// MARK: - Даты

enum DayFormat {
    /// Для русского — точные форматы, для остальных языков — шаблоны локали.
    private static func make(_ format: String, _ template: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = AppLocale.locale
        if AppLocale.language == "ru" { f.dateFormat = format } else { f.setLocalizedDateFormatFromTemplate(template) }
        return f
    }

    private static let dayF = make("d MMMM", "dMMMM")
    private static let dayWeekF = make("EEEE, d MMMM", "EEEEdMMMM")
    private static let dayYearF = make("d MMMM yyyy", "dMMMMyyyy")
    private static let monthYearF = make("LLLL yyyy", "LLLLyyyy")
    private static let monthOnlyF = make("LLLL", "LLLL")
    private static let shortDayF = make("d MMM", "dMMM")
    private static let timeF = make("HH:mm", "jmm")
    private static let fullF = make("d MMMM yyyy, HH:mm", "dMMMMyyyyjmm")

    static func label(_ date: Date) -> String {
        let cal = Cal.current
        if cal.isDateInToday(date) { return String(localized: "Сегодня") }
        if cal.isDateInYesterday(date) { return String(localized: "Вчера") }
        if cal.isDate(date, equalTo: Date(), toGranularity: .year) { return dayWeekF.string(from: date).capitalizedFirst }
        return dayYearF.string(from: date)
    }

    static func chip(_ date: Date) -> String {
        let cal = Cal.current
        if cal.isDateInToday(date) { return String(localized: "Сегодня") }
        if cal.isDateInYesterday(date) { return String(localized: "Вчера") }
        return shortDayF.string(from: date)
    }

    static func month(_ date: Date) -> String { monthYearF.string(from: date).capitalizedFirst }
    static func monthName(_ date: Date) -> String { monthOnlyF.string(from: date) }
    static func dayMonth(_ date: Date) -> String { dayF.string(from: date) }
    static func time(_ date: Date) -> String { timeF.string(from: date) }
    static func full(_ date: Date) -> String { fullF.string(from: date) }

    static func relative(_ date: Date) -> String {
        let s = Date().timeIntervalSince(date)
        if s < 60 { return String(localized: "только что") }
        if s < 3600 { return String(localized: "\(Int(s / 60)) мин назад") }
        if s < 86_400 { return String(localized: "\(Int(s / 3600)) ч назад") }
        return dayF.string(from: date)
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}

/// Склонение: plural(5, "день", "дня", "дней").
/// Календарь приложения: учитывает выбранный первый день недели.
/// Быстрые флаги из настроек для мест, где нет доступа к хранилищу (форматирование, вибро).
enum Prefs {
    nonisolated(unsafe) static var haptics = true
    /// «Сплошные панели»: без стекла и живого фона.
    nonisolated(unsafe) static var solid = false
    nonisolated(unsafe) static var fontDesign: Font.Design = .rounded
    nonisolated(unsafe) static var voiceLanguage: String? = nil
    nonisolated(unsafe) static var roundTotals = UserDefaults(suiteName: SharedStore.appGroup)?.bool(forKey: "roundTotals") ?? false

    static func sync(_ s: AppSettings) {
        haptics = s.haptics
        solid = s.solidPanels
        voiceLanguage = s.voiceLanguage
        fontDesign = [Font.Design.rounded, .default, .serif, .monospaced][min(max(s.fontStyle, 0), 3)]
        if roundTotals != s.roundTotals {
            roundTotals = s.roundTotals
            UserDefaults(suiteName: SharedStore.appGroup)?.set(s.roundTotals, forKey: "roundTotals")
        }
        if Cal.firstWeekday != s.firstWeekday { Cal.firstWeekday = s.firstWeekday }
    }
}

extension View {
    /// Вибро, которое можно выключить в настройках.
    func haptic<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { _, _ in Prefs.haptics }
    }
}

enum Cal {
    static var firstWeekday: Int = UserDefaults(suiteName: SharedStore.appGroup)?.integer(forKey: "firstWeekday") ?? 0 {
        didSet { UserDefaults(suiteName: SharedStore.appGroup)?.set(firstWeekday, forKey: "firstWeekday") }
    }

    static var current: Calendar {
        var c = Calendar.current
        if firstWeekday > 0 { c.firstWeekday = firstWeekday }
        return c
    }
}

/// Язык интерфейса (из поддерживаемых приложением) и локаль для чисел и дат.
enum AppLocale {
    static let language: String = {
        let l = Bundle.main.preferredLocalizations.first ?? "ru"
        return String(l.prefix(2))
    }()

    static let locale: Locale = {
        if let region = Locale.current.region?.identifier { return Locale(identifier: "\(language)_\(region)") }
        return Locale(identifier: language)
    }()

    static var decimalSeparator: String { locale.decimalSeparator ?? "," }
}

/// Формы слова после числа. Аргументы — русские формы, уже переведённые через String(localized:).
func plural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
    switch AppLocale.language {
    case "ru", "uk": break
    case "kk", "tr": return one
    case "fr": return abs(n) <= 1 ? one : many
    case "pl":
        if abs(n) == 1 { return one }
        let n10 = abs(n) % 10, n100 = abs(n) % 100
        return (2...4).contains(n10) && !(12...14).contains(n100) ? few : many
    default: return abs(n) == 1 ? one : many
    }
    let n10 = abs(n) % 10, n100 = abs(n) % 100
    if n10 == 1 && n100 != 11 { return one }
    if (2...4).contains(n10) && !(12...14).contains(n100) { return few }
    return many
}

extension Array where Element: Hashable {
    /// Без повторов, порядок сохраняется.
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
