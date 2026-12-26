import Foundation

enum Currencies {
    static func name(_ code: String) -> String {
        switch code {
        case "BTC": return "Bitcoin"
        case "ETH": return "Ethereum"
        case "USDT": return "Tether"
        case "SOL": return "Solana"
        case "TON": return "Toncoin"
        case "XAU": return String(localized: "Золото, унция")
        case "XAG": return String(localized: "Серебро, унция")
        default: return AppLocale.locale.localizedString(forCurrencyCode: code)?.capitalizedFirst ?? code
        }
    }

    /// Регион валюты — для списка по группам.
    static func region(_ code: String) -> Int {
        let europe: Set = ["EUR", "GBP", "CHF", "RON", "PLN", "CZK", "HUF", "BGN", "SEK", "NOK", "DKK", "ISK", "UAH", "MDL", "RSD", "MKD", "ALL", "BAM", "BYN", "RUB", "GEL", "AMD", "AZN", "TRY", "GIP", "GGP", "HRK"]
        let americas: Set = ["USD", "CAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "UYU", "PYG", "BOB", "DOP", "CRC", "GTQ", "HNL", "NIO", "JMD", "TTD", "BBD", "BSD", "BZD", "BMD", "KYD", "AWG", "ANG", "XCD", "HTG", "GYD", "SRD", "VES", "CUP"]
        let asia: Set = ["JPY", "CNY", "KRW", "INR", "SGD", "HKD", "TWD", "THB", "IDR", "MYR", "PHP", "VND", "KHR", "LAK", "MMK", "MOP", "BDT", "LKR", "NPR", "PKR", "KZT", "UZS", "KGS", "TJS", "TMT", "MNT", "AFN", "BND", "BTN", "MVR", "AUD", "NZD", "FJD", "PGK", "SBD", "TOP", "VUV", "WST", "XPF"]
        if FXRates.crypto.contains(code) { return 4 }
        if europe.contains(code) { return 0 }
        if americas.contains(code) { return 1 }
        if asia.contains(code) { return 2 }
        return 3
    }
    static func regionTitle(_ r: Int) -> String {
        [String(localized: "Европа"), String(localized: "Америка"), String(localized: "Азия и Океания"), String(localized: "Ближний Восток и Африка"), String(localized: "Крипта и металлы")][r]
    }

    /// Подходит ли валюта под поиск: код, название, символ («$», «€», «lei», «₿») или его частое написание.
    static func matches(_ code: String, _ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return true }
        if code.localizedCaseInsensitiveContains(q) || name(code).localizedCaseInsensitiveContains(q) { return true }
        if Money.symbol(code).localizedCaseInsensitiveContains(q) { return true }
        let aliases: [String: [String]] = [
            "USD": ["$", "us$"], "EUR": ["€"], "GBP": ["£"], "JPY": ["¥", "円"], "CNY": ["¥", "元"], "RUB": ["₽", "руб"],
            "UAH": ["₴", "грн"], "KZT": ["₸"], "RON": ["lei", "leu"], "PLN": ["zł", "zl"], "INR": ["₹"], "KRW": ["₩"],
            "TRY": ["₺"], "ILS": ["₪"], "VND": ["₫"], "THB": ["฿"], "PHP": ["₱"], "NGN": ["₦"], "GEL": ["₾"], "AZN": ["₼"],
            "AMD": ["֏"], "CHF": ["fr"], "CZK": ["kč"], "HUF": ["ft"], "BRL": ["r$"], "BTC": ["₿"], "ETH": ["Ξ"], "MDL": ["lei"],
            "BGN": ["лв"], "RSD": ["дин"], "SEK": ["kr"], "NOK": ["kr"], "DKK": ["kr"], "ISK": ["kr"],
        ]
        if aliases[code]?.contains(where: { $0.localizedCaseInsensitiveContains(q) }) == true { return true }
        // «$» находит все доллары: канадский, австралийский и другие, у которых в символе есть $.
        if q == "$" { return ["USD", "CAD", "AUD", "NZD", "HKD", "SGD", "TWD", "MXN", "BSD", "BBD", "BZD", "BMD", "KYD", "XCD", "JMD", "TTD", "GYD", "SRD", "FJD", "SBD", "LRD", "NAD", "BND"].contains(code) }
        return false
    }

    /// Все валюты, для которых есть курс.
    static var all: [String] { FXRates.fallback.keys.sorted() }

    static func flag(_ code: String) -> String {
        // Валюты, у которых первые две буквы — не код страны (или страны больше нет).
        let special: [String: String] = ["EUR": "🇪🇺", "USD": "🇺🇸", "GBP": "🇬🇧", "CHF": "🇨🇭",
                                         "ANG": "🇨🇼", "XCD": "🇦🇬", "XOF": "🇸🇳", "XAF": "🇨🇲", "XPF": "🇵🇫",
                                         "BTC": "₿", "XAU": "🥇", "XAG": "🥈", "XPT": "⚪️", "XPD": "⚪️"]
        if let f = special[code] { return f }
        if FXRates.crypto.contains(code) { return "🪙" }
        if code.hasPrefix("X") { return "💱" }
        let region = String(code.prefix(2))
        // Код, которого нет среди стран, дал бы две буквы в рамке вместо флага.
        guard Locale.Region.isoRegions.contains(where: { $0.identifier == region }) else { return "💱" }
        var s = ""
        for u in region.unicodeScalars {
            guard let scalar = UnicodeScalar(127_397 + u.value) else { return "💱" }
            s.unicodeScalars.append(scalar)
        }
        return s
    }
}

/// Курсы ЦБ через Frankfurter (frankfurter.dev): бесплатно, без ключа, раз в день.
enum FXService {
    private struct Response: Decodable {
        var rates: [String: Double]
    }

    static func fetch() async throws -> FXRates {
        // ЕЦБ — основной источник; гривну, тенге и другие валюты вне ЕЦБ берём из open.er-api.com.
        async let ecb = load("https://api.frankfurter.app/latest?from=EUR")
        async let extra = load("https://open.er-api.com/v6/latest/EUR")
        let primary = try? await ecb
        let secondary = try? await extra
        guard primary != nil || secondary != nil else { throw URLError(.cannotConnectToHost) }
        var rates = FXRates.fallback
        for (k, v) in secondary ?? [:] where v > 0 { rates[k] = v }
        for (k, v) in primary ?? [:] where v > 0 { rates[k] = v }
        rates["EUR"] = 1
        // Только валюты, которые знает приложение.
        rates = rates.filter { FXRates.fallback[$0.key] != nil }
        return FXRates(rates: rates, updatedAt: Date())
    }

    private static func load(_ s: String) async throws -> [String: Double] {
        var req = URLRequest(url: URL(string: s)!)
        req.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        return try JSONDecoder().decode(Response.self, from: data).rates
    }
}

enum Countries {
    /// Все страны мира (коды ISO), по названию.
    static var all: [String] {
        Locale.Region.isoRegions.map(\.identifier).filter { $0.count == 2 && Int($0) == nil }
            .sorted { name($0) < name($1) }
    }
    static func name(_ code: String) -> String { AppLocale.locale.localizedString(forRegionCode: code) ?? code }
    static func flag(_ code: String) -> String {
        var s = ""
        for u in code.uppercased().unicodeScalars {
            guard let scalar = UnicodeScalar(127_397 + u.value) else { return "🏳️" }
            s.unicodeScalars.append(scalar)
        }
        return s
    }
}
