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

#endif
