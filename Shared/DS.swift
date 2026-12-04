import SwiftUI
import UIKit

/// Токены оформления. В коде экранов — только они: никаких «магических» чисел и цветов.
enum DS {
    // MARK: Цвета (семантические; базовые лежат в Colors.xcassets со светлой, тёмной темой и повышенным контрастом)
    static var bg: Color { Palette.bg }
    static let surface = Palette.card
    static let surfaceRaised = Palette.cardHi
    static let textPrimary = Palette.ink
    static let textOnPrimary = Palette.onInk
    static let textSecondary = Palette.muted
    static let textTertiary = Palette.faint
    static let income = Palette.income
    static let expense = Palette.coral
    /// Акцент выбирается в настройках, поэтому живёт в коде, а не в каталоге.
    static var accent: Color { Palette.accent }
    /// Кнопки, ссылки и значки управления — нейтральные.
    static let control = Palette.control

    // MARK: Отступы (сетка 4/8 с полушагами 2)
    static let s2: CGFloat = 2, s4: CGFloat = 4, s6: CGFloat = 6, s8: CGFloat = 8, s10: CGFloat = 10
    static let s12: CGFloat = 12, s14: CGFloat = 14, s16: CGFloat = 16, s20: CGFloat = 20, s24: CGFloat = 24
    static let s32: CGFloat = 32, s40: CGFloat = 40, s48: CGFloat = 48

    // MARK: Скругления. Вложенный радиус = внешний − отступ.
    static let rXS: CGFloat = 4, rS: CGFloat = 8, rM: CGFloat = 12, rL: CGFloat = 16, rXL: CGFloat = 20
    static let r2XL: CGFloat = 24, rCard: CGFloat = 28, rSheet: CGFloat = 36
    static func inner(_ outer: CGFloat, inset: CGFloat) -> CGFloat { max(rXS, outer - inset) }

    // MARK: Размеры элементов
    /// Значки и плитки под значок.
    static let iconXS: CGFloat = 18, iconS: CGFloat = 30, iconM: CGFloat = 34, iconML: CGFloat = 40
    static let iconL: CGFloat = 44, iconXL: CGFloat = 56, iconXXL: CGFloat = 64
    /// Высота кнопок и полей (минимум касания — 44).
    static let controlS: CGFloat = 40, controlM: CGFloat = 48, controlL: CGFloat = 56
    /// Высота графиков.
    static let chart: CGFloat = 200, chartS: CGFloat = 130

    // MARK: Шрифт вне текстовых стилей (крупные суммы, микроподписи): растёт с Dynamic Type, но не бесконечно.
    static func fixed(_ size: CGFloat) -> CGFloat {
        min(UIFontMetrics.default.scaledValue(for: size), size * 1.35)
    }

    // MARK: Движение
    enum Motion {
        /// Перемещение и смена состояния.
        static let move = Animation.spring(duration: 0.4, bounce: 0)
        /// Листы и панели.
        static let sheet = Animation.spring(duration: 0.3, bounce: 0.2)
        /// Отклик на нажатие.
        static let press = Animation.snappy(duration: 0.12)
        static let release = Animation.spring(duration: 0.35, bounce: 0.3)
        static let snappy = Animation.snappy
        /// Только празднования.
        static let playful = Animation.bouncy
        /// Появление блоков по очереди.
        static func stagger(_ index: Int) -> Animation { .spring(duration: 0.5, bounce: 0.15).delay(Double(min(index, 7)) * 0.05) }
    }
}
