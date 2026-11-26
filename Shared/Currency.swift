import Foundation

enum Currencies {
    static func name(_ code: String) -> String {
        switch code {
        case "BTC": return "Bitcoin"
        case "ETH": return "Ethereum"
        case "USDT": return "Tether"
        case "XAU": return String(localized: "Золото, унция")
        case "XAG": return String(localized: "Серебро, унция")
        default: return AppLocale.locale.localizedString(forCurrencyCode: code)?.capitalizedFirst ?? code
        }
    }

    /// Все валюты, для которых есть курс.
    static var all: [String] { FXRates.fallback.keys.sorted() }

    static func flag(_ code: String) -> String {
        let special: [String: String] = ["EUR": "🇪🇺", "USD": "🇺🇸", "GBP": "🇬🇧", "CHF": "🇨🇭"]
        if let f = special[code] { return f }
        if code == "XAU" { return "🥇" }
        if code == "XAG" { return "🥈" }
        if FXRates.crypto.contains(code) { return "🪙" }
        if code.hasPrefix("X") { return "💱" }
        let region = String(code.prefix(2))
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
