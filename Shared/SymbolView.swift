import SwiftUI

extension String {
    /// Значок категории может быть эмодзи вместо SF Symbol: у имён символов есть только латиница, точки и цифры.
    var isEmojiIcon: Bool {
        guard !isEmpty, count <= 2 else { return false }
        return unicodeScalars.contains { $0.properties.isEmojiPresentation || ($0.properties.isEmoji && $0.value > 0x2300) }
    }
}

/// Значок по имени: SF Symbol или эмодзи. Ведёт себя как Image(systemName:) — размер задаётся шрифтом.
struct SymbolView: View {
    let name: String
    init(_ name: String) { self.name = name }

    var body: some View {
        if name.isEmojiIcon {
            Text(name).lineLimit(1).minimumScaleFactor(0.5)
        } else {
            Image(systemName: name)
        }
    }
}

/// Подпись с значком для меню и списков выбора: эмодзи встаёт в начало текста (меню показывают только картинки-символы).
@ViewBuilder
func SymbolLabel(_ title: String, _ symbol: String) -> some View {
    if symbol.isEmojiIcon {
        Text(symbol + " " + title)
    } else {
        Label(title, systemImage: symbol)
    }
}
