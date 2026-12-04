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

/// Пробные периоды подписок: живая активность за 3 дня до первого списания.
enum LiveTrials {
    static func sync(_ d: AppData) {
        guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let now = Date()
        let soon = d.recurring.filter { r in
            guard r.isActive, let t = r.trialEnds else { return false }
            return t > now && t.timeIntervalSince(now) < 3 * 86_400
        }
        Task {
            for a in Activity<TrialActivityAttributes>.activities {
                if let r = soon.first(where: { $0.id == a.attributes.subscriptionID }), let t = r.trialEnds {
                    if a.content.state.ends != t { await a.update(ActivityContent(state: .init(ends: t), staleDate: t)) }
                } else {
                    await a.end(nil, dismissalPolicy: .immediate)
                }
            }
            let running = Set(Activity<TrialActivityAttributes>.activities.map(\.attributes.subscriptionID))
            for r in soon where !running.contains(r.id) {
                guard let t = r.trialEnds else { continue }
                _ = try? Activity.request(attributes: TrialActivityAttributes(subscriptionID: r.id, name: r.name, amount: r.amount, currency: r.currency),
                                          content: ActivityContent(state: .init(ends: t), staleDate: t))
            }
        }
    }
}
