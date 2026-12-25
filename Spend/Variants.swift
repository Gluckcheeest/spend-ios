import SwiftUI

/// Выбранные на этапе 2 варианты экранов: компактная главная, категории плитками, свайп удаления, контур пустых экранов.

// MARK: - Главная

private struct HeroNumbers {
    var spent: Double, budget: Double?, left: Double, over: Bool, expected: Double, base: String

    init(_ d: AppData) {
        spent = d.familySpent(mode: d.settings.familyHomeMode)
        budget = d.budget
        left = (d.budget ?? 0) - spent
        over = d.budget != nil && left < 0
        let span = d.budgetSpan
        expected = min(1, max(0, Date().timeIntervalSince(span.start) / span.duration))
        base = d.base
    }

    var title: String {
        budget == nil ? String(localized: "Потрачено за \(DayFormat.monthName(Date()))") : over ? String(localized: "Перерасход") : String(localized: "Осталось")
    }
}

/// Главная: маленькое кольцо рядом с цифрой, список трат сразу под ним.
struct HomeHeroCompact: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let n = HeroNumbers(store.data)
        HStack(spacing: DS.s20) {
            ZStack {
                ProgressRing(progress: n.budget.map { n.spent / $0 } ?? n.expected, lineWidth: 14,
                             tint: n.over ? Palette.coral : Palette.accent, tint2: n.over ? nil : Palette.accent3)
                if let b = n.budget, b > 0 {
                    Text("\(Int((n.spent / b * 100).rounded()))%")
                        .font(.system(.headline, design: .rounded)).monospacedDigit()
                }
            }
            .frame(width: 104, height: 104)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(n.title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                BigAmount(value: n.budget == nil ? n.spent : abs(n.left), currency: n.base, size: 44, color: n.over ? Palette.coral : Palette.ink)
                    .moneyPrivacy(store.hide)
                if let b = n.budget {
                    Text(String(localized: "из \(Money.short(b, n.base))")).font(.footnote).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, DS.s24)
    }
}

// MARK: - Ввод: категории плитками

struct CategoryPlates: View {
    var categories: [SpendCategory]
    @Binding var selection: String?
    var onPick: () -> Void
    @Environment(\.squareIcons) private var squareIcons

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: DS.s10) {
                ForEach(categories) { c in
                    let on = selection == c.id
                    Button {
                        withAnimation(DS.Motion.sheet) { selection = on ? nil : c.id }
                        onPick()
                    } label: {
                        VStack(spacing: DS.s6) {
                            CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconL)
                                .symbolEffect(.bounce, value: on)
                                .overlay((squareIcons ? AnyShape(Squircle()) : AnyShape(Circle())).stroke(on ? Palette.ink : .clear, lineWidth: 2).padding(-3))
                                .shadow(color: Color(hex: c.colorHex).opacity(on ? 0.45 : 0), radius: DS.s10)
                                .scaleEffect(on ? 1.06 : 1)
                            Text(c.name).font(.caption2.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center).minimumScaleFactor(0.85).fixedSize(horizontal: false, vertical: true)
                                .foregroundStyle(on ? Palette.ink : Palette.muted)
                        }
                        .frame(width: 64)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            // Запас под рамку, увеличение и свечение выбранной плитки: иначе их обрезает край ленты.
            .padding(.vertical, DS.s12)
            .padding(.horizontal, DS.s6)
        }
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
        .padding(.vertical, -DS.s8)
        .haptic(.selection, trigger: selection)
    }
}

// MARK: - Список: свайп для удаления

/// Строка уезжает влево за пальцем с резиновым сопротивлением; дальний свайп удаляет (с «Вернуть» в тосте).
struct SwipeDelete: ViewModifier {
    var action: () -> Void
    @State private var x: CGFloat = 0
    @State private var armed = false

    func body(content: Content) -> some View {
        content
            .offset(x: x)
            .background(alignment: .trailing) {
                Image(systemName: "trash.fill")
                    .font(.subheadline.weight(.bold)).foregroundStyle(.white)
                    .frame(width: DS.iconML, height: DS.iconML)
                    .background(Circle().fill(Palette.coral))
                    .scaleEffect(armed ? 1.15 : min(1, 0.5 + -x / 160))
                    .opacity(Double(min(1, -x / 50)))
                    .accessibilityHidden(true)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 20)
                    .onChanged { v in
                        guard abs(v.translation.width) > abs(v.translation.height) * 1.5, v.translation.width < 0 else { return }
                        let t = -v.translation.width
                        // Резиновый край после 120 pt.
                        x = -(t < 120 ? t : 120 + (t - 120) * 0.35)
                        let now = x < -110
                        if now != armed { withAnimation(DS.Motion.press) { armed = now } }
                    }
                    .onEnded { _ in
                        if armed {
                            withAnimation(DS.Motion.move) { x = -600 }
                            action()
                        } else {
                            withAnimation(DS.Motion.sheet) { x = 0 }
                        }
                        armed = false
                    }
            )
            .haptic(.impact(weight: .light), trigger: armed)
            .accessibilityAction(named: Text(String(localized: "Удалить"))) { action() }
    }
}

extension View {
    func swipeDelete(_ action: @escaping () -> Void) -> some View { modifier(SwipeDelete(action: action)) }
}

// MARK: - Пустой экран: контур будущего содержимого

struct GhostRows: View {
    var symbol: String
    var tint: Color

    var body: some View {
        VStack(spacing: DS.s14) {
            ForEach(0..<3, id: \.self) { i in
                HStack(spacing: DS.s12) {
                    ZStack {
                        Squircle().fill(i == 0 ? Palette.cardHi.mix(with: tint, by: 0.25) : Palette.ink.opacity(0.07))
                        if i == 0 { Image(systemName: symbol).font(.headline).foregroundStyle(tint).bounceOnAppear() }
                    }
                    .frame(width: DS.iconL, height: DS.iconL)
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Capsule().fill(Palette.ink.opacity(0.12)).frame(width: CGFloat(130 - i * 24), height: DS.s10)
                        Capsule().fill(Palette.ink.opacity(0.07)).frame(width: CGFloat(80 - i * 10), height: DS.s8)
                    }
                    Spacer()
                    Capsule().fill(Palette.ink.opacity(0.1)).frame(width: 56, height: DS.s10)
                }
                .opacity(1 - Double(i) * 0.33)
            }
        }
        .padding(DS.s16)
        .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(Palette.ink.opacity(0.1), style: StrokeStyle(lineWidth: 1, dash: [6, 5])))
        .accessibilityHidden(true)
    }
}


#if DEBUG
private func previewStore() -> SpendStore {
    let store = SpendStore()
    store.change { $0 = DemoData.make() }
    return store
}

#Preview("Главная — герой") {
    HomeHeroCompact().padding(DS.s16).background(Palette.bg).environment(previewStore())
}

#Preview("Ввод — категории плитками") {
    @Previewable @State var sel: String?
    CategoryPlates(categories: previewStore().data.recentCategories(.expense, limit: 10), selection: $sel) {}
        .padding(DS.s16).background(Palette.bg)
}

#Preview("Пустой экран — контур") {
    GhostRows(symbol: "target", tint: Palette.accent).padding(DS.s16).background(Palette.bg)
}

#Preview("Загрузка и ошибка") {
    VStack(spacing: DS.s24) {
        SkeletonRows()
        ErrorNote(title: "Курсы не обновились", text: "Нет связи с сервисом курсов.") {}
    }
    .padding(DS.s16).background(Palette.bg)
}

#Preview("Формы — герой") {
    VStack(spacing: DS.s24) {
        EditorHeader(symbol: "target", color: Palette.coral, title: "Подушка", amount: 6000, currency: "EUR")
        EditorHeader(symbol: "creditcard.fill", color: Palette.blue, title: "Карта", amount: 1240, currency: "EUR", card: true)
    }
    .padding(DS.s16).background(Palette.bg)
}

#Preview("Долги — весы") {
    DebtScale(owedToMe: 80, iOwe: 120).padding(DS.s16).background(Palette.bg)
}

#Preview("Активы — доли") {
    AssetMix(parts: [(.deposit, 5000), (.stocks, 3240), (.crypto, 860)]).padding(DS.s16).background(Palette.bg)
}
#endif
