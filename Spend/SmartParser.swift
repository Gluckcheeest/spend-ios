import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Разбор фразы нейросетью Apple прямо на iPhone (iOS 26+, Apple Intelligence).
/// Без сети и без отправки данных. Если модель недоступна — работает разбор по правилам.
enum SmartParser {
    struct Item: Hashable {
        var text: String
        var amount: Double
        var currency: String?
        var categoryName: String?
    }

    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            let model = SystemLanguageModel.default
            guard case .available = model.availability else { return false }
            return model.supportsLocale(Locale.current)
        }
        #endif
        return false
    }

    /// nil — модель недоступна или ответ непригоден; тогда используем правила.
    static func parse(_ text: String, categories: [String], baseCurrency: String) async -> [Item]? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), isAvailable {
            return await LLMParser.parse(text, categories: categories, baseCurrency: baseCurrency)
        }
        #endif
        return nil
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, *)
@Generable(description: "Список трат из короткой фразы пользователя")
struct GeneratedExpenses {
    @Guide(description: "Каждая отдельная трата из фразы, в том порядке, как они названы")
    var items: [GeneratedExpense]
}

@available(iOS 26.0, *)
@Generable(description: "Одна трата")
struct GeneratedExpense {
    @Guide(description: "Короткое название траты, 1–3 слова, на языке пользователя, без суммы и валюты")
    var title: String
    @Guide(description: "Сумма числом, например 4.5")
    var amount: Double
    @Guide(description: "Код валюты ISO 4217, если назван явно (EUR, USD, RON, UAH, KZT…), иначе пустая строка")
    var currency: String
    @Guide(description: "Название подходящей категории ровно из списка в инструкции, или пустая строка")
    var category: String
}

@available(iOS 26.0, *)
enum LLMParser {
    static func parse(_ text: String, categories: [String], baseCurrency: String) async -> [SmartParser.Item]? {
        let instructions = """
        Ты помогаешь вести учёт расходов. Извлеки из фразы все траты с суммами.
        Числа вида «4,50» и «4.50» — это 4.5. «Полтинник» — 50, «сотка» — 100, «тысяча» — 1000.
        Если суммы нет — не придумывай трату. Основная валюта пользователя: \(baseCurrency).
        Категории (выбирай только из них): \(categories.joined(separator: ", ")).
        """
        do {
            let session = LanguageModelSession(instructions: instructions)
            let response = try await session.respond(to: text, generating: GeneratedExpenses.self,
                                                     options: GenerationOptions(temperature: 0))
            let items = response.content.items.compactMap { g -> SmartParser.Item? in
                guard g.amount > 0, g.amount < 10_000_000 else { return nil }
                let code = g.currency.uppercased().trimmingCharacters(in: .whitespaces)
                return SmartParser.Item(text: g.title.trimmingCharacters(in: .whitespacesAndNewlines),
                                        amount: (g.amount * 100).rounded() / 100,
                                        currency: Currencies.all.contains(code) ? code : nil,
                                        categoryName: g.category.isEmpty ? nil : g.category)
            }
            return items.isEmpty ? nil : items
        } catch {
            return nil
        }
    }
}
#endif
