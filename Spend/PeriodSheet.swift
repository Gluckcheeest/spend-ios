import SwiftUI

extension Period {
    var symbol: String {
        switch self {
        case .day: return "sun.max"
        case .week: return "calendar.day.timeline.left"
        case .last7: return "7.circle"
        case .twoWeeks: return "14.circle"
        case .month: return "calendar"
        case .last30: return "30.circle"
        case .year: return "calendar.badge.clock"
        case .all: return "infinity"
        case .custom: return "calendar.badge.plus"
        }
    }
}

/// Выбор периода аналитики: плитки периодов, быстрые действия и сохранённые диапазоны — в компактном листе.
struct PeriodSheet: View {
    enum Action { case period(Period), now, month, saved(SavedRange), save }
    @Environment(\.dismiss) private var dismiss
    let period: Period
    let anchor: Date
    let saved: [SavedRange]
    let canSave: Bool
    let onAction: (Action) -> Void

    private func run(_ a: Action) { onAction(a); dismiss() }

    var body: some View {
        let height: CGFloat = 430 + (saved.isEmpty ? 0 : 64)
        VStack(alignment: .leading, spacing: DS.s16) {
            Text(String(localized: "Период")).font(.system(.title3, design: .rounded, weight: .semibold))
                .frame(maxWidth: .infinity).padding(.top, DS.s20)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
                ForEach(Period.allCases) { p in
                    let on = p == period
                    Button { run(.period(p)) } label: {
                        VStack(spacing: DS.s6) {
                            Image(systemName: p.symbol).font(.title3.weight(.medium))
                            Text(p.title).font(.footnote.weight(.medium)).lineLimit(1).minimumScaleFactor(0.75)
                        }
                        .foregroundStyle(on ? Palette.onInk : Palette.ink)
                        .frame(maxWidth: .infinity).frame(height: 72)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                            .fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.06))))
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            HStack(spacing: DS.s8) {
                chip("calendar", String(localized: "К месяцу")) { run(.month) }
                chip("clock.arrow.circlepath", String(localized: "Сейчас")) { run(.now) }
                if canSave { chip("bookmark", String(localized: "Сохранить")) { run(.save) } }
            }
            if !saved.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s8) {
                        ForEach(saved) { r in
                            Button { run(.saved(r)) } label: {
                                Label(r.name, systemImage: "bookmark.fill").font(.subheadline.weight(.medium)).lineLimit(1)
                                    .foregroundStyle(Palette.ink).padding(.horizontal, DS.s14).frame(height: 40)
                                    .background(Capsule().fill(Palette.violet.opacity(0.16)))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, DS.s20)
        .presentationDetents([.height(height)])
        .presentationDragIndicator(.visible)
    }

    private func chip(_ symbol: String, _ title: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                .foregroundStyle(Palette.ink).frame(maxWidth: .infinity).frame(height: 44)
                .glass(Capsule())
        }
        .buttonStyle(PressStyle())
    }
}
