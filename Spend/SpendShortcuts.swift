import AppIntents

/// Готовые команды: появляются в приложении «Команды» и работают с Siri без настройки.
struct SpendShortcuts: AppShortcutsProvider {
    static var shortcutTileColor: ShortcutTileColor = .teal

    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AddExpenseIntent(),
            phrases: [
                "Добавь трату в \(.applicationName)",
                "Запиши трату в \(.applicationName)",
                "Новая трата в \(.applicationName)",
            ],
            shortTitle: "Добавить трату",
            systemImageName: "plus.circle.fill"
        )
        AppShortcut(
            intent: LogPhraseIntent(),
            phrases: [
                "Запиши фразой в \(.applicationName)",
                "Быстрая запись в \(.applicationName)",
            ],
            shortTitle: "Запись фразой",
            systemImageName: "text.bubble.fill"
        )
        AppShortcut(
            intent: OpenVoiceIntent(),
            phrases: [
                "Трата голосом в \(.applicationName)",
                "Скажу трату в \(.applicationName)",
            ],
            shortTitle: "Голосом",
            systemImageName: "mic.fill"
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
        AppShortcut(
            intent: BudgetLeftIntent(),
            phrases: [
                "Сколько осталось в \(.applicationName)",
                "Остаток бюджета в \(.applicationName)",
            ],
            shortTitle: "Остаток бюджета",
            systemImageName: "chart.pie.fill"
        )
        AppShortcut(
            intent: OpenScanIntent(),
            phrases: [
                "Сканируй чек в \(.applicationName)",
                "Скан чека в \(.applicationName)",
            ],
            shortTitle: "Скан чека",
            systemImageName: "doc.viewfinder"
        )
    }
}
