import SwiftUI

/// Счета стопкой, как карты в кошельке: верхняя — целиком, следующие выглядывают справа.
/// Свайп листает, нажатие открывает счета.
struct WalletDeck: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var accounts: [Account]
    var onOpen: (Account) -> Void
    var onAdd: () -> Void
    @State private var index = 0
    @State private var drag: CGFloat = 0

    var body: some View {
        let d = store.data
        VStack(spacing: DS.s12) {
            ZStack {
                ForEach(Array(accounts.enumerated()).reversed(), id: \.element.id) { i, a in
                    let pos = i - index
                    if pos >= -1 && pos <= 2 {
                        WalletCard(account: a, d: d)
                            .scaleEffect(pos > 0 ? 1 - CGFloat(pos) * 0.06 : 1)
                            .offset(x: offset(pos))
                            .opacity(pos < 0 ? 0 : pos > 2 ? 0 : 1)
                            .zIndex(Double(-pos))
                            .allowsHitTesting(pos == 0)
                            .onTapGesture { onOpen(a) }
                            .accessibilityHidden(pos != 0)
                    }
                }
            }
            .padding(.trailing, accounts.count > 1 ? 24 : 0)
            .gesture(
                DragGesture(minimumDistance: 12)
                    .onChanged { drag = $0.translation.width }
                    .onEnded { v in
                        let target = v.translation.width < -60 ? index + 1 : v.translation.width > 60 ? index - 1 : index
                        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.82)) {
                            index = min(max(0, target), accounts.count - 1)
                            drag = 0
                        }
                    }
            )
            .sensoryFeedback(.selection, trigger: index)
            .accessibilityElement(children: .contain)
            .accessibilityAdjustableAction { dir in
                switch dir {
                case .increment: index = min(index + 1, accounts.count - 1)
                case .decrement: index = max(index - 1, 0)
                @unknown default: break
                }
            }
            HStack(spacing: 6) {
                ForEach(accounts.indices, id: \.self) { i in
                    Capsule().fill(i == index ? Palette.ink : Palette.faint)
                        .frame(width: i == index ? 18 : 6, height: 6)
                        .animation(.snappy, value: index)
                }
                Button(action: onAdd) {
                    Image(systemName: "plus").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                        .frame(width: 22, height: 22).background(Circle().strokeBorder(Palette.faint))
                }
                .padding(.leading, DS.s4)
                .accessibilityLabel(Text(String(localized: "Добавить счёт")))
            }
        }
    }

    private func offset(_ pos: Int) -> CGFloat {
        if pos == 0 { return drag }
        if pos < 0 { return -400 }
        return CGFloat(pos) * 14 + (drag < 0 ? max(drag * 0.15, -14) : 0)
    }
}

/// Одна карта: цвет счёта с «шлифованным металлом», баланс крупно, доход и траты месяца внизу.
struct WalletCard: View {
    @Environment(SpendStore.self) private var store
    var account: Account
    var d: AppData

    var body: some View {
        let c = d.settings.accountsStyle == 1 ? Color(hex: 0x3F3F46) : Color(hex: account.colorHex)
        let month = Period.month.interval(containing: Date())
        let mine = d.txns.filter { $0.accountID == account.id && month.contains($0.date) }
        let income = mine.filter { $0.kind == .income }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: account.currency) }
        let spent = mine.filter { $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: account.currency) }
        let balance = d.balance(of: account)
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DS.s10) {
                Image(systemName: account.kind.symbol).font(.headline)
                    .frame(width: 36, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.white.opacity(0.18)))
                VStack(alignment: .leading, spacing: 0) {
                    Text(account.name).font(.headline).lineLimit(1)
                    Text(account.kind.title).font(.caption).opacity(0.75)
                }
                Spacer()
                if account.isDefault { Image(systemName: "star.fill").font(.caption).opacity(0.8) }
            }
            Spacer(minLength: DS.s12)
            Text(Money.format(balance, account.currency))
                .font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.5)
                .contentTransition(.numericText())
                .moneyPrivacy(store.hide)
            Spacer(minLength: DS.s12)
            HStack(spacing: 0) {
                stat(String(localized: "Доход за месяц"), income)
                Rectangle().fill(.white.opacity(0.25)).frame(width: 1, height: 28).padding(.horizontal, DS.s12)
                stat(String(localized: "Траты за месяц"), spent)
            }
        }
        .foregroundStyle(.white)
        .padding(DS.s20)
        .frame(maxWidth: .infinity)
        .frame(height: 200)
        .background {
            ZStack {
                LinearGradient(colors: [c.mix(with: .white, by: 0.12), c, c.mix(with: .black, by: 0.45)], startPoint: .topLeading, endPoint: .bottomTrailing)
                // Тонкие горизонтальные штрихи — «шлифованный металл», без картинок.
                Canvas { ctx, size in
                    var y: CGFloat = 0
                    var n = 0
                    while y < size.height {
                        let a = 0.025 + Double((n * 37) % 7) * 0.006
                        ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1)), with: .color(.white.opacity(a)))
                        y += 2; n += 1
                    }
                }
                // Блик по диагонали.
                LinearGradient(colors: [.white.opacity(0.0), .white.opacity(0.16), .white.opacity(0.0)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .blendMode(.plusLighter)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(.white.opacity(0.18)))
        .shadow(color: c.opacity(0.35), radius: 18, y: 10)
        .accessibilityElement(children: .combine)
    }

    private func stat(_ title: String, _ v: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).opacity(0.75).lineLimit(1).minimumScaleFactor(0.8)
            Text(Money.format(v, account.currency)).font(.subheadline.weight(.medium)).monospacedDigit().lineLimit(1)
                .moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Карта для стопки счетов на главной: непрозрачная, шапка (значок, название, остаток) читается,
/// даже когда карту накрывает следующая.
struct StackAccountCard: View {
    @Environment(SpendStore.self) private var store
    static let height: CGFloat = 132
    static let peek: CGFloat = 58
    var account: Account
    var d: AppData
    var neutral = false
    var isLast = false

    var body: some View {
        let c = neutral ? Color(hex: 0x3F3F46) : Color(hex: account.colorHex)
        let balance = d.balance(of: account)
        let foreign = account.currency != d.base
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DS.s10) {
                Image(systemName: account.kind.symbol).font(.subheadline.weight(.semibold))
                    .frame(width: 32, height: 32)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white.opacity(0.2)))
                Text(account.name).font(.headline).lineLimit(1)
                if account.isDefault { Image(systemName: "star.fill").font(.caption2).opacity(0.8) }
                Spacer(minLength: DS.s8)
                Text(Money.format(balance, account.currency))
                    .font(.system(.headline, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                    .moneyPrivacy(store.hide)
            }
            .frame(height: Self.peek - DS.s10, alignment: .center)
            Spacer(minLength: 0)
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(account.kind.title).font(.caption).opacity(0.75)
                    if let l4 = account.last4 { Text(verbatim: "•••• \(l4)").font(.caption.monospacedDigit()).opacity(0.75) }
                }
                Spacer()
                if foreign {
                    Text(verbatim: "≈ " + Money.format(d.convert(balance, from: account.currency, to: d.base), d.base))
                        .font(.caption.weight(.semibold)).monospacedDigit().opacity(0.8)
                        .moneyPrivacy(store.hide)
                }
            }
            .opacity(isLast ? 1 : 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, DS.s16).padding(.top, DS.s6).padding(.bottom, DS.s14)
        .frame(maxWidth: .infinity)
        .frame(height: Self.height)
        .background(
            RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                .fill(LinearGradient(colors: [c.mix(with: .white, by: 0.1), c.mix(with: .black, by: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(.white.opacity(0.16)))
        // Тень сверху отделяет карту от той, что под ней.
        .shadow(color: .black.opacity(0.28), radius: 8, y: -3)
        .accessibilityElement(children: .combine)
    }
}
