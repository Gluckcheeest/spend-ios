import CoreSpotlight
import UniformTypeIdentifiers

/// Траты в поиске iPhone: название, место, категория и дата. Суммы в индекс не попадают.
enum SpotlightIndex {
    static let domain = "com.gluckcheeest.spend.txn"

    static func reindex(_ d: AppData) {
        let index = CSSearchableIndex.default()
        guard d.settings.spotlight else {
            index.deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in }
            return
        }
        let items: [CSSearchableItem] = d.txns.sorted { $0.date > $1.date }.prefix(1500).map { t in
            let a = CSSearchableItemAttributeSet(contentType: .content)
            let category = d.category(t.categoryID)
            a.title = d.title(of: t)
            a.contentDescription = [category?.name, DayFormat.full(t.date), t.merchant.isEmpty ? nil : t.merchant]
                .compactMap { $0 }.joined(separator: " · ")
            a.keywords = ([category?.name, d.topCategory(t.categoryID)?.name, t.merchant, t.note, "Spend"].compactMap { $0 } + t.tags).filter { !$0.isEmpty }
            a.contentCreationDate = t.date
            a.displayName = a.title
            let item = CSSearchableItem(uniqueIdentifier: t.id.uuidString, domainIdentifier: domain, attributeSet: a)
            item.expirationDate = Calendar.current.date(byAdding: .year, value: 2, to: Date())
            return item
        }
        index.deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in
            index.indexSearchableItems(items) { _ in }
        }
    }

    static func removeAll() {
        CSSearchableIndex.default().deleteSearchableItems(withDomainIdentifiers: [domain]) { _ in }
    }
}
