import ActivityKit
import Foundation

enum LiveShopping {
    @available(iOS 16.2, *)
    private static var current: Activity<ShoppingActivityAttributes>? { Activity<ShoppingActivityAttributes>.activities.first }

    static func update(total: Double, count: Int, limit: Double?, merchant: String, currency: String) {
        guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = ShoppingActivityAttributes.ContentState(total: total, count: count, limit: limit)
        Task {
            if let a = current {
                await a.update(ActivityContent(state: state, staleDate: nil))
            } else if count > 0 {
                _ = try? Activity.request(attributes: ShoppingActivityAttributes(merchant: merchant, currency: currency),
                                          content: ActivityContent(state: state, staleDate: nil))
            }
        }
    }

    static func end() {
        guard #available(iOS 16.2, *) else { return }
        Task { for a in Activity<ShoppingActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }
}
