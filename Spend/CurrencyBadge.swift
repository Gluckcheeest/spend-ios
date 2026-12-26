import SwiftUI

/// Знак валюты: флаг страны, официальный логотип монеты или металлический жетон.
struct CurrencyBadge: View {
    var code: String
    var size: CGFloat = 28

    private static let coins: [String: (String, UInt32)] = [
        "BTC": ("₿", 0xF7931A), "ETH": ("Ξ", 0x627EEA), "USDT": ("₮", 0x26A17B), "USDC": ("$", 0x2775CA),
        "SOL": ("◎", 0x9945FF), "TON": ("T", 0x0098EA), "BNB": ("B", 0xF0B90B), "XRP": ("X", 0x23292F),
        "TRX": ("T", 0xEB0029), "ZEC": ("Z", 0xECB244),
    ]
    private static let metals: [String: (String, [Color])] = [
        "XAU": ("Au", [Color(hex: 0xFFE9A3), Color(hex: 0xE8B84A), Color(hex: 0xB9862A)]),
        "XAG": ("Ag", [Color(hex: 0xF4F6F8), Color(hex: 0xC5CBD3), Color(hex: 0x8D96A1)]),
        "XPT": ("Pt", [Color(hex: 0xEEF1F4), Color(hex: 0xB7C0C9), Color(hex: 0x7F8A96)]),
        "XPD": ("Pd", [Color(hex: 0xF1EEEA), Color(hex: 0xC9C1B7), Color(hex: 0x948A7E)]),
    ]

    var body: some View {
        Group {
            if UIImage(named: "coin-" + code.lowercased()) != nil {
                // Логотип монеты, если владелец положил его в ресурсы как «coin-<код>».
                Image("coin-" + code.lowercased()).resizable().scaledToFit().frame(width: size, height: size)
            } else if let c = Self.coins[code] {
                // Свой жетон монеты: фирменный цвет и знак валюты, без чужих логотипов.
                Circle()
                    .fill(LinearGradient(colors: [Color(hex: c.1).mix(with: .white, by: 0.12), Color(hex: c.1).mix(with: .black, by: 0.12)], startPoint: .top, endPoint: .bottom))
                    .overlay(Text(verbatim: c.0).font(.system(size: size * (c.0.count > 1 ? 0.34 : 0.56), weight: .heavy, design: .rounded)).foregroundStyle(.white)
                        .minimumScaleFactor(0.5).lineLimit(1).padding(size * 0.1))
                    .frame(width: size, height: size)
            } else if let m = Self.metals[code] {
                Circle()
                    .fill(LinearGradient(colors: m.1, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay(Circle().strokeBorder(.white.opacity(0.55), lineWidth: max(1, size / 18)).padding(size * 0.08))
                    .overlay(Text(verbatim: m.0).font(.system(size: size * 0.38, weight: .heavy, design: .rounded))
                        .foregroundStyle(m.1[2].mix(with: .black, by: 0.35)))
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.18), radius: 1, y: 0.5)
            } else {
                Text(verbatim: Currencies.flag(code))
                    .font(.system(size: size * 0.86))
                    .frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Плитка-«папка» группы валют: четыре знака сеткой 2×2, как папка на домашнем экране.
struct CurrencyFolderIcon: View {
    var codes: [String]
    var tint: Color
    var side: CGFloat = DS.iconML

    var body: some View {
        let cell = (side - 12) / 2
        let items = Array(codes.prefix(4))
        RoundedRectangle(cornerRadius: DS.rM, style: .continuous)
            .fill(tint.opacity(0.18))
            .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).strokeBorder(tint.opacity(0.32)))
            .overlay {
                VStack(spacing: 2) {
                    ForEach(0..<2, id: \.self) { r in
                        HStack(spacing: 2) {
                            ForEach(0..<2, id: \.self) { c in
                                let i = r * 2 + c
                                if i < items.count { CurrencyBadge(code: items[i], size: cell) } else { Color.clear.frame(width: cell, height: cell) }
                            }
                        }
                    }
                }
            }
            .frame(width: side, height: side)
    }
}

/// Пункты выбора валюты: сначала свои (основная, счета, избранные), потом все остальные.
struct CurrencyPickerItems: View {
    var current: String
    var data: AppData
    var body: some View {
        let mine = ([data.base, current] + data.accounts.map(\.currency) + data.settings.favoriteCurrencies).filter { !$0.isEmpty }.uniqued()
        Section {
            ForEach(mine, id: \.self) { c in Text(verbatim: "\(Currencies.flag(c)) \(c) · \(Money.symbol(c))").tag(c) }
        }
        Section(String(localized: "Все валюты")) {
            ForEach(Currencies.all.filter { !mine.contains($0) }, id: \.self) { c in
                Text(verbatim: "\(Currencies.flag(c)) \(c) · \(Currencies.name(c))").tag(c)
            }
        }
    }
}
