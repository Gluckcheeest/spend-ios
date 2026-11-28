import SwiftUI
import TipKit

/// Подсказки показываются по одной и только пока функция не использована.
struct HideAmountsTip: Tip {
    var title: Text { Text(String(localized: "Скрыть суммы")) }
    var message: Text? { Text(String(localized: "Удерживайте кольцо — цифры спрячутся. Удобно в метро и при показе экрана.")) }
    var image: Image? { Image(systemName: "eye.slash.fill") }
}

struct RowActionsTip: Tip {
    var title: Text { Text(String(localized: "Быстрые действия")) }
    var message: Text? { Text(String(localized: "Удерживайте операцию: изменить, повторить сегодня или удалить. Удалённое можно сразу вернуть.")) }
    var image: Image? { Image(systemName: "hand.tap.fill") }
}

struct ApplePayTip: Tip {
    var title: Text { Text(String(localized: "Траты Apple Pay — сами")) }
    var message: Text? { Text(String(localized: "Настройте автоимпорт за минуту — и покупки картой будут записываться без вас.")) }
    var image: Image? { Image(systemName: "apple.logo") }
}

enum SpendTips {
    static func configure() {
        if DebugFlags.demo || DebugFlags.args.contains("-onboarding") { Tips.hideAllTipsForTesting() }
        if UserDefaults.standard.bool(forKey: "resetTips") {
            try? Tips.resetDatastore()
            UserDefaults.standard.set(false, forKey: "resetTips")
        }
        try? Tips.configure([.displayFrequency(.daily)])
    }
}
