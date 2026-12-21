import Foundation
#if canImport(ActivityKit)
import ActivityKit

/// Живая активность «Поход в магазин»: сумма корзины на экране блокировки и в Dynamic Island.
struct ShoppingActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var total: Double
        var count: Int
        var limit: Double?
    }
    var merchant: String
    var currency: String
}

/// Живая активность «Пробный период заканчивается»: отсчёт до списания на экране блокировки.
struct TrialActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var ends: Date
    }
    var subscriptionID: UUID
    var name: String
    var amount: Double
    var currency: String
}

/// Живая активность «Деньги на виду»: одна цифра, которую человек выбрал сам.
struct MoneyActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var value: Double
        /// Второе число: доход за сегодня, цель, сумма доли.
        var secondary: Double?
        /// 0…1 для полоски; nil — без полоски.
        var progress: Double?
        var caption: String
    }
    /// today, budget, goal, split
    var kind: String
    var title: String
    var symbol: String
    var currency: String
}
/// Живая активность «Поездка»: потрачено, день поездки, бюджет.
struct TripActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var spent: Double
        var today: Double
        var day: Int
        var days: Int
        var paused: Bool
    }
    var tripID: UUID
    var name: String
    var flag: String
    var currency: String
    var budget: Double?
}
#endif
