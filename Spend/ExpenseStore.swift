import Foundation
import Observation

@Observable
final class ExpenseStore {
    var expenses: [Expense] = []
    var currency: String = "RON"

    init() { reload() }

    func reload() {
        expenses = SharedStore.load().sorted { $0.date > $1.date }
        currency = SharedStore.currency
    }

    func add(_ expense: Expense) {
        SharedStore.add(expense)
        reload()
    }

    func delete(_ expense: Expense) {
        SharedStore.remove(id: expense.id)
        reload()
    }

    func setCurrency(_ value: String) {
        SharedStore.currency = value
        currency = value
    }
}
