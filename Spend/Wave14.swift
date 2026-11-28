import SwiftUI

// MARK: - Память цен в походах

enum PriceBook {
    static func norm(_ s: String) -> String { s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Последняя известная цена товара; походы идут от нового к старому.
    static func last(_ name: String, in trips: [ShopTrip]) -> Double? {
        let k = norm(name)
        guard k.count >= 2 else { return nil }
        for t in trips { if let it = t.items.first(where: { norm($0.name) == k }) { return it.price } }
        return nil
    }

    static func estimate(_ names: [String], in trips: [ShopTrip]) -> (sum: Double, known: Int) {
        var sum = 0.0, known = 0
        for n in names { if let p = last(n, in: trips) { sum += p; known += 1 } }
        return (sum, known)
    }

    static func typical(_ trips: [ShopTrip]) -> Double? {
        trips.count >= 3 ? Stats.median(trips.map(\.total)) : nil
    }
}

// MARK: - Похоже на регулярный платёж

struct RecurringGuessCard: View {
    @Environment(SpendStore.self) private var store
    let guess: AppData.RecurringGuess
    var onDone: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "Похоже на регулярный платёж"), systemImage: "sparkle.magnifyingglass")
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.accent)
            HStack(alignment: .firstTextBaseline) {
                Text(guess.title).font(.headline).lineLimit(1)
                Spacer()
                Text(Money.format(guess.amount, guess.currency)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
            }
            Text(String(localized: "Три месяца подряд около \(guess.day)-го числа. Следующий — \(DayFormat.chip(guess.next))."))
                .font(.subheadline).foregroundStyle(Palette.muted)
            HStack(spacing: 10) {
                Button {
                    store.change { d in
                        d.recurring.append(RecurringPayment(name: guess.title, amount: guess.amount, currency: guess.currency,
                                                            categoryID: guess.categoryID, accountID: guess.accountID, nextDate: guess.next))
                    }
                    store.show(String(localized: "Добавлено в платежи"), symbol: "arrow.triangle.2.circlepath")
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Добавить в платежи")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.borderedProminent).tint(Palette.accent).foregroundStyle(.black)
                Button {
                    AppData.dismissGuess(guess.key)
                    withAnimation(.snappy) { onDone() }
                } label: { Text(String(localized: "Это не платёж")).font(.subheadline.weight(.semibold)) }
                    .buttonStyle(.bordered).tint(Palette.muted)
            }
        }
        .card()
    }
}

// MARK: - Взаимозачёт долгов

struct DebtNetCard: View {
    @Environment(SpendStore.self) private var store
    let nets: [AppData.DebtNet]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(String(localized: "С учётом встречных долгов")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                .explained(String(localized: "С этим человеком есть долги в обе стороны. Здесь они вычтены друг из друга — видно, кто кому должен в итоге."))
            ForEach(nets) { n in
                HStack {
                    Text(n.person).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(abs(n.net) < 0.01 ? String(localized: "вы в расчёте")
                         : n.net > 0 ? String(localized: "в итоге должен вам \(Money.format(n.net, n.currency))")
                         : String(localized: "в итоге вы должны \(Money.format(-n.net, n.currency))"))
                        .font(.subheadline).foregroundStyle(abs(n.net) < 0.01 ? Palette.muted : n.net > 0 ? Palette.income : Palette.coral)
                        .moneyPrivacy(store.hide)
                }
            }
        }
        .card(padding: 14, radius: 22)
    }
}

// MARK: - Объединение категорий

extension SpendStore {
    /// Все операции, платежи и правила категории переходят в другую; сама категория исчезает.
    func mergeCategory(_ c: SpendCategory, into target: SpendCategory) {
        change { d in
            let ids = Set([c.id] + d.children(of: c.id).map(\.id))
            guard !ids.contains(target.id) else { return }
            for i in d.txns.indices where ids.contains(d.txns[i].categoryID ?? "") { d.txns[i].categoryID = target.id }
            for i in d.recurring.indices where ids.contains(d.recurring[i].categoryID ?? "") { d.recurring[i].categoryID = target.id }
            for i in d.rules.indices where ids.contains(d.rules[i].categoryID ?? "") { d.rules[i].categoryID = target.id }
            d.categories.removeAll { ids.contains($0.id) }
            for id in ids { d.settings.categoryLimits[id] = nil }
            d.log(.deleted, type: String(localized: "Категория"), title: "\(c.name) → \(target.name)", symbol: c.symbol, color: c.colorHex)
        }
    }
}
