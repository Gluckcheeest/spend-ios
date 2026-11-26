import Foundation
import WidgetKit

/// Хранилище, общее для приложения, виджетов и «Команд» (через App Group).
enum SharedStore {
    static let appGroup = "group.com.gluckcheeest.spend"
    static let currencies = ["RON", "EUR", "USD"]

    private static var fileURL: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("expenses.json")
    }

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: appGroup) ?? .standard
    }

    static func load() -> [Expense] {
        guard let data = try? Data(contentsOf: fileURL),
              let list = try? JSONDecoder().decode([Expense].self, from: data) else { return [] }
        return list
    }

    static func save(_ list: [Expense]) {
        if let data = try? JSONEncoder().encode(list) {
            try? data.write(to: fileURL, options: .atomic)
        }
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func add(_ expense: Expense) {
        var list = load()
        list.insert(expense, at: 0)
        save(list)
    }

    static func remove(id: UUID) {
        var list = load()
        list.removeAll { $0.id == id }
        save(list)
    }

    static var currency: String {
        get { defaults.string(forKey: "currency") ?? "RON" }
        set {
            defaults.set(newValue, forKey: "currency")
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}

enum Stats {
    static func today(_ list: [Expense]) -> Double {
        list.filter { Calendar.current.isDateInToday($0.date) }.reduce(0) { $0 + $1.amount }
    }

    static func month(_ list: [Expense], of date: Date = Date()) -> [Expense] {
        list.filter { Calendar.current.isDate($0.date, equalTo: date, toGranularity: .month) }
    }

    static func monthTotal(_ list: [Expense], of date: Date = Date()) -> Double {
        month(list, of: date).reduce(0) { $0 + $1.amount }
    }

    static func byCategory(_ list: [Expense]) -> [(category: ExpenseCategory, sum: Double)] {
        var sums: [ExpenseCategory: Double] = [:]
        for e in list { sums[e.category, default: 0] += e.amount }
        return sums.map { (category: $0.key, sum: $0.value) }.sorted { $0.sum > $1.sum }
    }
}

enum Money {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ru_RU")
        f.minimumFractionDigits = 2
        f.maximumFractionDigits = 2
        return f
    }()

    private static let shortFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ru_RU")
        f.maximumFractionDigits = 0
        return f
    }()

    static func format(_ value: Double, _ currency: String) -> String {
        (formatter.string(from: NSNumber(value: value)) ?? "\(value)") + " " + currency
    }

    static func short(_ value: Double) -> String {
        shortFormatter.string(from: NSNumber(value: value)) ?? "\(Int(value))"
    }
}

enum DayFormat {
    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "d MMMM"
        return f
    }()

    private static let monthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "LLLL yyyy"
        return f
    }()

    static func label(_ day: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(day) { return "Сегодня" }
        if cal.isDateInYesterday(day) { return "Вчера" }
        return dayFormatter.string(from: day)
    }

    static func month(_ date: Date) -> String {
        monthFormatter.string(from: date).capitalized
    }
}
