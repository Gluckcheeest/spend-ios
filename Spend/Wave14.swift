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
            Text(String(localized: "Три месяца подряд около \(guess.day)-го числа. Следующий: \(DayFormat.chip(guess.next))"))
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

// MARK: - Капсула текущего дела на главной

struct HomeCapsule: View {
    @Environment(SpendStore.self) private var store
    let matter: AppData.Matter
    var open: (HubPage) -> Void
    var dismiss: () -> Void

    private var page: HubPage {
        switch matter {
        case .overBudget: return .budgets
        case .payment: return .recurring
        case .overdueDebt: return .debts
        }
    }
    private var symbol: String {
        switch matter {
        case .overBudget: return "exclamationmark.circle.fill"
        case .payment: return "arrow.triangle.2.circlepath"
        case .overdueDebt: return "clock.badge.exclamationmark"
        }
    }
    private var tint: Color {
        switch matter {
        case .overBudget: return Palette.coral
        case .payment: return Palette.accent
        case .overdueDebt: return Palette.amber
        }
    }
    private var text: String {
        switch matter {
        case .overBudget(let over):
            return String(localized: "Бюджет превышен на \(Money.format(over, store.data.base))")
        case .payment(let name, let amount, let currency, let today):
            return today ? String(localized: "Сегодня спишется \(name) · \(Money.format(amount, currency))")
                         : String(localized: "Завтра спишется \(name) · \(Money.format(amount, currency))")
        case .overdueDebt(let person, let amount, let currency):
            return String(localized: "Просрочен долг: \(person) · \(Money.format(amount, currency))")
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Button { open(page) } label: {
                HStack(spacing: 10) {
                    Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                    Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.8).monospacedDigit().moneyPrivacy(store.hide)
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(String(localized: "Скрыть до завтра"))
        }
        .padding(.leading, 16).padding(.trailing, 2)
        .frame(minHeight: 48)
        .glass(Capsule())
        .padding(.horizontal, 16).padding(.bottom, 6)
    }
}

// MARK: - Платёж без автозаписи: прошёл ли он

struct UnconfirmedPaymentCard: View {
    @Environment(SpendStore.self) private var store
    let payment: RecurringPayment

    private func update(_ f: @escaping (inout RecurringPayment) -> Void, record: Bool = false) {
        let r = payment
        withAnimation(.snappy) {
            store.change { d in
                if record {
                    d.add(Txn(kind: r.kind, amount: r.amount, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                              categoryID: r.categoryID, note: r.name, date: r.unconfirmed ?? Date(), source: .recurring))
                }
                if let i = d.recurring.firstIndex(where: { $0.id == r.id }) { f(&d.recurring[i]) }
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(String(localized: "Прошёл ли платёж?"), systemImage: "questionmark.circle")
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
            HStack(alignment: .firstTextBaseline) {
                Text(payment.name).font(.headline).lineLimit(1)
                Spacer()
                Text(Money.format(payment.amount, payment.currency)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
            }
            if let day = payment.unconfirmed {
                Text(String(localized: "Ожидался \(DayFormat.chip(day)) — записи о нём нет"))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
            Button {
                update({ $0.unconfirmed = nil }, record: true)
                store.show(String(localized: "Платёж записан"))
            } label: { Text(String(localized: "Оплачено — записать")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity) }
                .buttonStyle(.borderedProminent).tint(Palette.accent).foregroundStyle(.black)
            HStack(spacing: 10) {
                Button { update({ $0.unconfirmed = nil }) } label: {
                    Text(String(localized: "В этот раз не было")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Palette.muted)
                Button { update({ $0.unconfirmed = nil; $0.isActive = false }) } label: {
                    Text(String(localized: "Отменил совсем")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Palette.coral)
            }
        }
        .card()
    }
}
