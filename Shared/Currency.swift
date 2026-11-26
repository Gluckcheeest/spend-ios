import Foundation

enum Currencies {
    static func name(_ code: String) -> String {
        Locale(identifier: "ru_RU").localizedString(forCurrencyCode: code)?.capitalizedFirst ?? code
    }

    /// Все валюты, для которых есть курс.
    static var all: [String] { FXRates.fallback.keys.sorted() }

    static func flag(_ code: String) -> String {
        let special: [String: String] = ["EUR": "🇪🇺", "USD": "🇺🇸", "GBP": "🇬🇧", "CHF": "🇨🇭"]
        if let f = special[code] { return f }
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
        let url = URL(string: "https://api.frankfurter.app/latest?from=EUR")!
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let r = try JSONDecoder().decode(Response.self, from: data)
        var rates = FXRates.fallback
        for (k, v) in r.rates { rates[k] = v }
        rates["EUR"] = 1
        return FXRates(rates: rates, updatedAt: Date())
    }
}
