import Foundation
import SwiftUI

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable {
    case food, cafe, transport, home, bills, shopping, health, fun, travel, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: return "Продукты"
        case .cafe: return "Кафе и бары"
        case .transport: return "Транспорт"
        case .home: return "Дом"
        case .bills: return "Счета"
        case .shopping: return "Покупки"
        case .health: return "Здоровье"
        case .fun: return "Развлечения"
        case .travel: return "Путешествия"
        case .other: return "Другое"
        }
    }

    var emoji: String {
        switch self {
        case .food: return "🛒"
        case .cafe: return "🍺"
        case .transport: return "🚕"
        case .home: return "🏠"
        case .bills: return "🧾"
        case .shopping: return "🛍️"
        case .health: return "💊"
        case .fun: return "🎬"
        case .travel: return "✈️"
        case .other: return "📦"
        }
    }

    var color: Color {
        switch self {
        case .food: return Color(hex: 0x4ADE80)
        case .cafe: return Color(hex: 0xFBBF24)
        case .transport: return Color(hex: 0x60A5FA)
        case .home: return Color(hex: 0xA78BFA)
        case .bills: return Color(hex: 0xF472B6)
        case .shopping: return Color(hex: 0xFB923C)
        case .health: return Color(hex: 0x2DD4BF)
        case .fun: return Color(hex: 0xF87171)
        case .travel: return Color(hex: 0x38BDF8)
        case .other: return Color(hex: 0x94A3B8)
        }
    }
}

struct Expense: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var amount: Double
    var category: ExpenseCategory
    var note: String = ""
    var date: Date = Date()
}

enum Palette {
    static let bg = Color(hex: 0x0B0B0F)
    static let card = Color(hex: 0x17171E)
    static let border = Color(hex: 0x2A2A35)
    static let muted = Color(hex: 0x8E8E9A)
    static let accent = Color(hex: 0xB8F35A)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
