import AppIntents

/// Готовые команды: появляются в приложении «Команды» и работают с Siri без настройки.
struct SpendShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddExpenseIntent(),
            phrases: [
                "Добавь трату в \(.applicationName)",
                "Запиши трату в \(.applicationName)",
                "Новая трата в \(.applicationName)",
                "Потратил на \(\.$category) в \(.applicationName)",
            ],
            shortTitle: "Добавить трату",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: SpentSummaryIntent(),
            phrases: [
                "Сколько я потратил в \(.applicationName)",
                "Мои траты в \(.applicationName)",
            ],
            shortTitle: "Сколько потрачено",
            systemImageName: "chart.bar.fill"
        )
    }
}
