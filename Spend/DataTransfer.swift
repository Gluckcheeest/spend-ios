import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Экспорт и импорт: CSV (для таблиц и других приложений) и полная резервная копия JSON.
enum DataTransfer {
    static let header = ["date", "type", "amount", "currency", "category", "subcategory", "account", "note", "merchant", "tags", "pets"]

    private static let isoF: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f
    }()

    // MARK: CSV экспорт

    /// Пример файла для импорта: заголовок и несколько строк.
    /// Собран из обычных строк, а не из демо-данных: демо есть только в тестовой сборке.
    static var sampleCSV: String {
        let cal = Cal.current, now = Date()
        func day(_ n: Int, _ h: Int) -> String {
            let d = cal.date(byAdding: .day, value: -n, to: now) ?? now
            return isoF.string(from: cal.date(bySettingHour: h, minute: 15, second: 0, of: d) ?? d)
        }
        let rows: [[String]] = [
            [day(0, 9), "expense", "4.50", "EUR", String(localized: "Кафе и рестораны"), String(localized: "Кофе"), String(localized: "Карта"), "", "Starbucks", "", ""],
            [day(0, 19), "expense", "38.00", "EUR", String(localized: "Продукты"), String(localized: "Супермаркет"), String(localized: "Карта"), "", "Lidl", "", ""],
            [day(1, 8), "expense", "2.07", "EUR", String(localized: "Транспорт"), String(localized: "Общественный"), String(localized: "Карта"), String(localized: "Метро"), "", "", ""],
            [day(2, 21), "expense", "86.50", "RON", String(localized: "Кафе и рестораны"), String(localized: "Бары"), String(localized: "Наличные"), "", "Beer Point", String(localized: "друзья"), ""],
            [day(4, 10), "income", "2900.00", "EUR", String(localized: "Зарплата"), "", String(localized: "Карта"), String(localized: "Зарплата"), "", "", ""],
            [day(6, 13), "expense", "15.99", "EUR", String(localized: "Подписки"), "", String(localized: "Карта"), "", "Netflix", "", ""],
        ]
        return ([header] + rows).map { $0.map(escape).joined(separator: ",") }.joined(separator: "\n")
    }

    static func csv(_ d: AppData) -> String {
        var rows = [header.joined(separator: ",")]
        for t in d.txns.sorted(by: { $0.date > $1.date }) {
            let cat = d.category(t.categoryID)
            let top = cat?.parentID.flatMap { d.category($0) } ?? cat
            let sub = cat?.parentID != nil ? cat?.name ?? "" : ""
            let fields: [String] = [
                isoF.string(from: t.date),
                t.kind.rawValue,
                String(format: "%.2f", t.amount),
                t.currency,
                top?.name ?? "",
                sub,
                d.account(t.accountID)?.name ?? "",
                t.note,
                t.merchant,
                t.tags.joined(separator: " "),
                (t.petIDs ?? []).compactMap { id in d.pets.first { $0.id == id }?.name }.joined(separator: "; "),
            ]
            rows.append(fields.map(escape).joined(separator: ","))
        }
        return rows.joined(separator: "\n")
    }

    private static func escape(_ s: String) -> String {
        if s.contains(",") || s.contains("\"") || s.contains("\n") {
            return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return s
    }

    static func writeTemp(_ text: String, name: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { return nil }
    }

    static func exportCSV(_ d: AppData) -> URL? {
        writeTemp(csv(d), name: "Embera-\(stamp()).csv")
    }

    static func exportBackup(_ d: AppData) -> URL? {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        guard let data = try? enc.encode(d), let s = String(data: data, encoding: .utf8) else { return nil }
        return writeTemp(s, name: "Embera-backup-\(stamp()).json")
    }

    private static func stamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    // MARK: CSV импорт

    struct ImportResult {
        var txns: [Txn]
        var skipped: Int
    }

    /// Разбор строк CSV с кавычками.
    static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var quoted = false
        let delimiter: Character = {
            let first = text.split(separator: "\n").first ?? ""
            return first.filter { $0 == ";" }.count > first.filter { $0 == "," }.count ? ";" : ","
        }()
        var it = Array(text).makeIterator()
        var pending: Character?
        while let c = pending ?? it.next() {
            pending = nil
            if quoted {
                if c == "\"" {
                    if let n = it.next() {
                        if n == "\"" { field.append("\"") } else { quoted = false; pending = n }
                    } else { quoted = false }
                } else { field.append(c) }
            } else if c == "\"" {
                quoted = true
            } else if c == delimiter {
                row.append(field); field = ""
            } else if c == "\n" || c == "\r\n" {
                row.append(field); field = ""
                if !row.allSatisfy({ $0.isEmpty }) { rows.append(row) }
                row = []
            } else if c != "\r" {
                field.append(c)
            }
        }
        row.append(field)
        if !row.allSatisfy({ $0.isEmpty }) { rows.append(row) }
        return rows
    }

    /// Понимает собственный формат Spend и простые выписки банков (дата, сумма, описание).
    static func parse(_ text: String, into d: AppData) -> ImportResult {
        let all = rows(text)
        guard let head = all.first?.map({ $0.lowercased().trimmingCharacters(in: .whitespaces) }) else { return ImportResult(txns: [], skipped: 0) }
        func col(_ names: [String]) -> Int? { head.firstIndex { h in names.contains { h.contains($0) } } }
        let iDate = col(["date", "дата", "data"])
        let iAmount = col(["amount", "сумма", "suma", "betrag", "importe"])
        let iCurrency = col(["currency", "валюта", "moneda", "währung"])
        let iType = col(["type", "тип"])
        let iCat = head.firstIndex { $0 == "category" || $0 == "категория" }
        let iSub = col(["subcategory", "подкатегория"])
        let iAccount = col(["account", "счёт", "счет", "cont"])
        let iNote = col(["note", "заметка", "description", "описание", "details", "детали"])
        let iMerchant = col(["merchant", "место", "payee", "получатель", "comerciant"])
        let iTags = col(["tags", "теги"])
        let iPets = col(["pets", "питомц"])
        guard let iDate, let iAmount else { return ImportResult(txns: [], skipped: max(0, all.count - 1)) }

        let formats = ["yyyy-MM-dd HH:mm", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd", "dd.MM.yyyy HH:mm", "dd.MM.yyyy", "dd/MM/yyyy", "MM/dd/yyyy", "d MMM yyyy"]
        let fmts = formats.map { f -> DateFormatter in
            let x = DateFormatter(); x.locale = Locale(identifier: "en_US_POSIX"); x.dateFormat = f; return x
        }
        func date(_ s: String) -> Date? {
            let s = s.trimmingCharacters(in: .whitespaces)
            if let d = ISO8601DateFormatter().date(from: s) { return d }
            for f in fmts { if let d = f.date(from: s) { return d } }
            return nil
        }

        var out: [Txn] = []
        var skipped = 0
        for r in all.dropFirst() {
            func v(_ i: Int?) -> String { guard let i, i < r.count else { return "" }; return r[i].trimmingCharacters(in: .whitespaces) }
            guard let dt = date(v(iDate)), var amount = AmountParser.parse(v(iAmount)) else { skipped += 1; continue }
            let rawAmount = v(iAmount)
            var kind: TxKind = rawAmount.hasPrefix("-") || rawAmount.hasPrefix("−") ? .expense : (iType == nil ? .income : .expense)
            if let k = TxKind(rawValue: v(iType).lowercased()) { kind = k }
            else if ["расход", "expense", "debit"].contains(v(iType).lowercased()) { kind = .expense }
            else if ["доход", "income", "credit"].contains(v(iType).lowercased()) { kind = .income }
            amount = abs(amount)
            guard amount > 0 else { skipped += 1; continue }
            let currency = AmountParser.currency(in: v(iCurrency)) ?? AmountParser.currency(in: rawAmount) ?? d.base
            let note = v(iNote), merchant = v(iMerchant)
            // Категория: по имени подкатегории/категории, иначе по правилам и ключевым словам.
            let subName = v(iSub).lowercased(), catName = v(iCat).lowercased()
            let catID = d.categories.first { !subName.isEmpty && $0.name.lowercased() == subName }?.id
                ?? d.categories.first { !catName.isEmpty && $0.name.lowercased() == catName && $0.parentID == nil }?.id
                ?? d.rule(for: merchant.isEmpty ? note : merchant)?.categoryID
                ?? d.matchCategory(merchant.isEmpty ? note : merchant, kind: kind)?.id
            let accName = v(iAccount).lowercased()
            let accID = d.accounts.first { !accName.isEmpty && $0.name.lowercased() == accName }?.id ?? d.defaultAccount?.id
            let tags = v(iTags).split(separator: " ").map(String.init).filter { !$0.isEmpty }
            var t = Txn(kind: kind == .transfer ? .expense : kind, amount: amount, currency: currency, accountID: accID, categoryID: catID,
                        note: note, merchant: merchant, tags: tags, date: dt, source: .importCSV)
            // Питомцы — по имени; незнакомые имена пропускаем.
            let petNames = v(iPets).split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            let petIDs = petNames.compactMap { n in d.pets.first { $0.name.lowercased() == n }?.id }
            if !petIDs.isEmpty { t.petIDs = petIDs }
            out.append(t)
        }
        return ImportResult(txns: out, skipped: skipped)
    }

    /// Убирает дубликаты: та же сумма, валюта и минута.
    static func dedupe(_ new: [Txn], against existing: [Txn]) -> [Txn] {
        let keys = Set(existing.map { key($0) })
        return new.filter { !keys.contains(key($0)) }
    }

    private static func key(_ t: Txn) -> String {
        "\(Int(t.date.timeIntervalSince1970 / 60))-\(String(format: "%.2f", t.amount))-\(t.currency)-\(t.kind.rawValue)"
    }

    // MARK: Резервная копия

    static func restore(from data: Data) -> AppData? {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        if let d = try? dec.decode(AppData.self, from: data), !d.categories.isEmpty { return d }
        return nil
    }
}
