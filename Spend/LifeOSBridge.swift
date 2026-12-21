import Foundation

/// Связь с Life OS через общий App Group: траты на питомцев туда, список питомцев оттуда.
/// Выключено, пока у приложений нет общей команды Apple Developer и общей группы.
/// Что настроить перед включением — README, раздел «Связь с Life OS».
enum LifeOSBridge {
    /// Главный выключатель. Включать только вместе с правами на группу `groupID` в обоих приложениях.
    static let enabled = false
    /// Общая группа обоих приложений (не группа виджетов Spend).
    static let groupID = "group.com.gluckcheeest.shared"
    /// Пишет Spend, читает Life OS.
    static let spendFile = "pets_spend.json"
    /// Пишет Life OS, читает Spend.
    static let lifeOSFile = "lifeos_pets.json"

    // MARK: Форматы файлов (версия 1)

    struct PetsSpend: Codable, Equatable {
        var version = 1
        var month: String          // «2026-12»
        var currency: String       // основная валюта Spend
        var pets: [Item]
        var shared: Double         // траты «Общее», ни на кого конкретно
        var total: Double
        struct Item: Codable, Equatable {
            var id: UUID
            var name: String
            var species: String    // dog, cat, bird, rodent, fish, reptile, other
            var amount: Double     // за текущий месяц; траты на нескольких — поровну
        }
    }

    struct LifeOSPets: Codable {
        var version: Int?
        var pets: [Item]
        struct Item: Codable {
            var name: String
            var species: String?
        }
    }

    private static var container: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
    }

    // MARK: Spend → Life OS

    /// Сводка за текущий месяц. Отдельно от записи, чтобы её можно было проверить без файлов.
    static func summary(_ d: AppData, now: Date = Date()) -> PetsSpend {
        let month = Period.month.interval(containing: now)
        let items = d.pets.filter { !$0.isArchived }.map {
            PetsSpend.Item(id: $0.id, name: $0.name, species: $0.species.rawValue, amount: (d.petSpend($0.id, in: month) * 100).rounded() / 100)
        }
        let total = d.petTxns(in: month).reduce(0) { $0 + d.baseAmount($1) }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM"
        return PetsSpend(month: f.string(from: now), currency: d.base, pets: items,
                         shared: (d.petSpend(nil, in: month) * 100).rounded() / 100, total: (total * 100).rounded() / 100)
    }

    private static var lastWritten: PetsSpend?

    /// Вызывается после каждого изменения данных; пишет файл, только если сводка изменилась.
    static func push(_ d: AppData) {
        guard enabled, let dir = container else { return }
        let s = summary(d)
        guard s != lastWritten else { return }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(s) else { return }
        do {
            try data.write(to: dir.appendingPathComponent(spendFile), options: .atomic)
            lastWritten = s
        } catch {}
    }

    // MARK: Life OS → Spend

    /// Имена питомцев из Life OS, которых ещё нет в «Моих питомцах» (сравнение как у ссылок: без регистра и ё/е).
    static func missingPets(from file: LifeOSPets, in d: AppData) -> [Pet] {
        var known = d.pets
        var out: [Pet] = []
        for item in file.pets {
            let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty, PetLink.match(name, in: known) == nil else { continue }
            let p = Pet(name: name, species: item.species.flatMap(PetSpecies.init(rawValue:)) ?? .other,
                        colorHex: PetStyle.swatches[(d.pets.count + out.count) % PetStyle.swatches.count], createdAt: Date())
            out.append(p); known.append(p)
        }
        return out
    }

    /// При возвращении в приложение: добавить питомцев, которых завели в Life OS.
    static func pull(into store: SpendStore) {
        guard enabled, let dir = container,
              let data = try? Data(contentsOf: dir.appendingPathComponent(lifeOSFile)),
              let file = try? JSONDecoder().decode(LifeOSPets.self, from: data) else { return }
        let new = missingPets(from: file, in: store.data)
        guard !new.isEmpty else { return }
        store.change { d in
            d.pets.append(contentsOf: new)
            for p in new { d.log(.added, type: String(localized: "Питомец"), title: p.name, symbol: "pawprint.fill", color: p.tint) }
        }
    }
}
