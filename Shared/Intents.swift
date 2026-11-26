import AppIntents
import Foundation

extension ExpenseCategory: AppEnum {
    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Категория"

    static var caseDisplayRepresentations: [ExpenseCategory: DisplayRepresentation] = [
        .food: "Продукты",
        .cafe: "Кафе",
        .transport: "Транспорт",
        .home: "Дом",
        .bills: "Счета",
        .shopping: "Покупки",
        .health: "Здоровье",
        .fun: "Развлечения",
        .travel: "Путешествия",
        .other: "Другое",
    ]
}

/// «Добавить трату» — работает из «Команд», Siri, виджета и кнопки Action.
struct AddExpenseIntent: AppIntent {
    static var title: LocalizedStringResource = "Добавить трату"
    static var description = IntentDescription("Записывает трату в Spend.")

    @Parameter(title: "Сумма")
    var amount: Double

    @Parameter(title: "Категория")
    var category: ExpenseCategory

    @Parameter(title: "Заметка")
    var note: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Потратить \(\.$amount) на \(\.$category)") {
            \.$note
        }
    }

    init() {}

    init(amount: Double, category: ExpenseCategory, note: String? = nil) {
        self.amount = amount
        self.category = category
        self.note = note
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard amount > 0 else {
            return .result(dialog: IntentDialog(stringLiteral: "Сумма должна быть больше нуля."))
        }
        let value = (amount * 100).rounded() / 100
        SharedStore.add(Expense(amount: value, category: category, note: note ?? ""))
        let text = "Записал \(Money.format(value, SharedStore.currency)) — \(category.title). Сегодня всего \(Money.format(Stats.today(SharedStore.load()), SharedStore.currency))."
        return .result(dialog: IntentDialog(stringLiteral: text))
    }
}

/// «Сколько я потратил» — итог за сегодня и за месяц.
struct SpentSummaryIntent: AppIntent {
    static var title: LocalizedStringResource = "Сколько потрачено"
    static var description = IntentDescription("Показывает траты за сегодня и за текущий месяц.")

    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        let list = SharedStore.load()
        let cur = SharedStore.currency
        let today = Stats.today(list)
        let month = Stats.monthTotal(list)
        let text = "Сегодня: \(Money.format(today, cur)). За месяц: \(Money.format(month, cur))."
        return .result(value: month, dialog: IntentDialog(stringLiteral: text))
    }
}
