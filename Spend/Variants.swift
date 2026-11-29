import SwiftUI

/// Варианты экранов на выбор (этап 2). После выбора лишние удаляются.
enum Variant {
    /// Выбранные варианты; «A» — прежний вид, оставлен для сравнения по ключу запуска.
    static let defaults = ["home": "C", "entry": "B", "list": "B", "stats": "B", "empty": "B"]
    static func of(_ key: String) -> String {
        if let v = DebugFlags.value("-v"),
           let part = v.split(separator: ",").first(where: { $0.hasPrefix(key + "=") }) {
            return String(part.dropFirst(key.count + 1))
        }
        return UserDefaults.standard.string(forKey: "variant." + key) ?? defaults[key] ?? "A"
    }
}

// MARK: - Главная

/// «Горизонт»: бюджет — одна линия во всю ширину с отметкой «где должны быть сегодня».
struct HorizonBar: View {
    var progress: Double
    var expected: Double
    var tint: Color

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.ink.opacity(0.08))
                Capsule()
                    .fill(LinearGradient(colors: [Palette.accent3, tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(DS.s10, w * min(1, max(0, progress))))
                    .shadow(color: tint.opacity(0.5), radius: DS.s8)
                    .growIn()
                Capsule().fill(Palette.ink)
                    .frame(width: 3, height: 22)
                    .offset(x: w * min(1, max(0, expected)) - 1.5)
            }
            .frame(height: DS.s10)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 22)
        .accessibilityHidden(true)
    }
}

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

/// Вариант B — «Редакционный»: крупная цифра слева, заголовок с засечками, бюджет линией-горизонтом.
struct HomeHeroEditorial: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let n = HeroNumbers(store.data)
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(n.title).font(.system(.title2, design: .serif)).foregroundStyle(Palette.muted)
            BigAmount(value: n.budget == nil ? n.spent : abs(n.left), currency: n.base, size: 68, color: n.over ? Palette.coral : Palette.ink)
                .moneyPrivacy(store.hide)
            if let b = n.budget {
                HorizonBar(progress: n.spent / b, expected: n.expected, tint: n.over ? Palette.coral : Palette.accent)
                    .padding(.top, DS.s8)
                HStack {
                    Text(String(localized: "Потрачено \(Money.format(n.spent, n.base))"))
                    Spacer()
                    Text(String(localized: "из \(Money.short(b, n.base))"))
                }
                .font(.footnote).foregroundStyle(Palette.muted)
                .moneyPrivacy(store.hide)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DS.s32).padding(.bottom, DS.s16)
    }
}

/// Вариант C — «Плотный»: маленькое кольцо рядом с цифрой, список трат сразу под ним.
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
                            CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: 48)
                                .symbolEffect(.bounce, value: on)
                                .overlay(Squircle().stroke(on ? Palette.ink : .clear, lineWidth: 2).padding(-3))
                                .shadow(color: Color(hex: c.colorHex).opacity(on ? 0.45 : 0), radius: DS.s10)
                                .scaleEffect(on ? 1.06 : 1)
                            Text(c.name).font(.caption2.weight(.semibold)).lineLimit(1)
                                .foregroundStyle(on ? Palette.ink : Palette.muted)
                        }
                        .frame(width: 64)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.vertical, DS.s4)
        }
        .scrollIndicators(.hidden)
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
                    .frame(width: 40, height: 40)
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
                    .frame(width: 44, height: 44)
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
#Preview("Главная — варианты") {
    let store = SpendStore()
    store.change { $0 = DemoData.make() }
    return ScrollView {
        VStack(spacing: DS.s32) {
            HomeHeroCompact()
            HomeHeroEditorial()
        }
        .padding(DS.s16)
    }
    .background(Palette.bg)
    .environment(store)
}

#Preview("Пустой экран — контур") {
    GhostRows(symbol: "target", tint: Palette.accent).padding(DS.s16).background(Palette.bg)
}
#endif
