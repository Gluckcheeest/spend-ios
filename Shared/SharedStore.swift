import Foundation
import WidgetKit

/// Один JSON-файл в App Group: его читают приложение, виджеты и «Команды».
enum SharedStore {
    static let appGroup = "group.com.gluckcheeest.spend"

    static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static var dataURL: URL { containerURL.appendingPathComponent("spend-data.json") }
    private static var legacyURL: URL { containerURL.appendingPathComponent("expenses.json") }
    private static let queue = DispatchQueue(label: "spend.store")

    static func load() -> AppData {
        queue.sync { loadUnlocked() }
    }

    static func save(_ data: AppData) {
        queue.sync { saveUnlocked(data) }
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Прочитать → изменить → записать, атомарно относительно других вызовов в этом процессе.
    @discardableResult
    static func mutate<T>(_ change: (inout AppData) -> T) -> T {
        let result: T = queue.sync {
            // Координация между процессами: приложение, виджет, «Поделиться» и Siri пишут в один файл.
            var out: T?
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: dataURL, options: .forMerging, error: &err) { _ in
                var data = loadUnlocked()
                out = change(&data)
                saveUnlocked(data)
            }
            if let out { return out }
            var data = loadUnlocked()
            let r = change(&data)
            saveUnlocked(data)
            return r
        }
        WidgetCenter.shared.reloadAllTimelines()
        return result
    }

    /// Последнее прочитанное или записанное состояние файла. Если файл с тех пор не менялся
    /// (та же дата изменения и размер), не разбираем JSON заново: при большой истории это главный расход
    /// на каждой записи траты. Доступ только внутри `queue`.
    private nonisolated(unsafe) static var cache: (stamp: Stamp, data: AppData)?

    private struct Stamp: Equatable { var date: Date; var size: Int }

    private static func stamp() -> Stamp? {
        guard let a = try? FileManager.default.attributesOfItem(atPath: dataURL.path),
              let date = a[.modificationDate] as? Date, let size = (a[.size] as? NSNumber)?.intValue else { return nil }
        return Stamp(date: date, size: size)
    }

    private static func loadUnlocked() -> AppData {
        let now = stamp()
        if let now, let cache, cache.stamp == now { return cache.data }
        let decoder = JSONDecoder()
        if let raw = try? Data(contentsOf: dataURL), let data = try? decoder.decode(AppData.self, from: raw) {
            if let now { cache = (now, data) }
            return data
        }
        // Файл есть, но не читается — сохраняем копию, чтобы ничего не потерять.
        if FileManager.default.fileExists(atPath: dataURL.path) {
            let backup = containerURL.appendingPathComponent("spend-data-backup-\(Int(Date().timeIntervalSince1970)).json")
            try? FileManager.default.copyItem(at: dataURL, to: backup)
        }
        // Первый запуск или переход со старой версии.
        var data = AppData()
        let currency = UserDefaults(suiteName: appGroup)?.string(forKey: "currency") ?? DefaultData.regionCurrency
        data.settings.baseCurrency = currency
        data.accounts = DefaultData.accounts(currency: currency)
        migrateLegacy(into: &data)
        // Сразу сохраняем: иначе каждый процесс создал бы свои счета с разными id.
        saveUnlocked(data)
        return data
    }

    private static func saveUnlocked(_ data: AppData) {
        let encoder = JSONEncoder()
        guard let raw = try? encoder.encode(data) else { return }
        do {
            try raw.write(to: dataURL, options: .atomic)
            if let now = stamp() { cache = (now, data) } else { cache = nil }
        } catch {
            cache = nil
        }
    }

    /// Старый формат: [{id, amount, category, note, date}].
    private struct LegacyExpense: Decodable {
        var amount: Double
        var category: String
        var note: String?
        var date: Date
    }

    private static func migrateLegacy(into data: inout AppData) {
        guard let raw = try? Data(contentsOf: legacyURL),
              let list = try? JSONDecoder().decode([LegacyExpense].self, from: raw), !list.isEmpty else { return }
        let account = data.defaultAccount?.id
        for e in list {
            data.txns.append(Txn(kind: .expense, amount: e.amount, currency: data.settings.baseCurrency,
                                 accountID: account, categoryID: data.category(e.category)?.id ?? "other",
                                 note: e.note ?? "", date: e.date))
        }
        data.settings.onboardingDone = true
        try? FileManager.default.removeItem(at: legacyURL)
    }
}
