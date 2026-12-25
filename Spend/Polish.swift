import SwiftUI

// MARK: - Полоса с линейкой

/// Все линейные `ProgressView` в приложении: пройденное — сплошная линия с отметкой, остаток — деления.
struct RulerProgressStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        if let f = configuration.fractionCompleted {
            RulerBar(fraction: f)
        } else {
            ProgressView().progressViewStyle(.circular)
        }
    }
}

struct RulerBar: View {
    var fraction: Double
    var height: CGFloat = 6
    /// Отметка цели на той же шкале (0…1), например «должно быть потрачено к сегодня».
    var mark: Double? = nil
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let f = max(0, min(1, fraction))
        GeometryReader { g in
            let w: CGFloat = g.size.width
            let fc = CGFloat(f)
            let floor: CGFloat = fc > 0 ? height : 0
            let fill: CGFloat = shown ? max(floor, w * fc) : 0
            ZStack(alignment: .leading) {
                Canvas { ctx, size in Self.ticks(&ctx, size) }
                Capsule().fill(.tint).frame(width: fill, height: height)
                if f > 0.03, f < 0.995 {
                    Capsule().fill(Palette.ink).frame(width: 2.5, height: height + 6).offset(x: fill - 1)
                }
                if let m = mark, m > 0, m < 1 {
                    Capsule().fill(Palette.ink.opacity(0.55)).frame(width: 1.5, height: height + 8).offset(x: w * CGFloat(m))
                }
            }
            .frame(height: g.size.height)
        }
        .frame(height: height + 8)
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.15), value: shown)
        .animation(reduceMotion ? nil : .snappy, value: fraction)
        .onAppear { shown = true }
        .accessibilityElement()
        .accessibilityValue(Text(f.formatted(.percent.precision(.fractionLength(0)))))
    }

    private static func ticks(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let color: Color = Palette.ink.opacity(0.16)
        var x: CGFloat = 1
        while x < size.width {
            let r = CGRect(x: x, y: size.height * 0.2, width: 1.5, height: size.height * 0.6)
            ctx.fill(Path(roundedRect: r, cornerRadius: 0.75), with: .color(color))
            x += 5
        }
    }
}

// MARK: - Кольцо из делений

/// Шкала по кругу: горят деления до значения. Для итогов, целей и оценок.
struct TickRing: View {
    var progress: Double
    var ticks = 56
    var tint: Color = Palette.accent
    var length: CGFloat = 12
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TickDial(progress: shown ? max(0, min(1, progress)) : 0, ticks: ticks, tint: tint, length: length)
            .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.2), value: shown)
            .animation(reduceMotion ? nil : .snappy, value: progress)
            .onAppear { shown = true }
            .accessibilityElement()
            .accessibilityValue(Text(max(0, min(1, progress)).formatted(.percent.precision(.fractionLength(0)))))
    }
}

private struct TickDial: View, Animatable {
    var progress: Double
    var ticks: Int
    var tint: Color
    var length: CGFloat
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { ctx, size in draw(&ctx, size) }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let r: CGFloat = min(size.width, size.height) / 2
        let cx: CGFloat = size.width / 2
        let cy: CGFloat = size.height / 2
        let lit: Double = Double(ticks) * progress
        let width: CGFloat = max(1.6, r / 22)
        let off: Color = Palette.ink.opacity(0.14)
        for i in 0..<ticks {
            let a: Double = Double(i) / Double(ticks) * 2 * Double.pi - Double.pi / 2
            let on: Bool = Double(i) < lit
            // Последнее горящее деление длиннее — это «стрелка».
            let head: Bool = on && Double(i + 1) >= lit
            let len: CGFloat = head ? length * 1.35 : (on ? length : length * 0.62)
            let dx: CGFloat = CGFloat(cos(a))
            let dy: CGFloat = CGFloat(sin(a))
            var p = Path()
            p.move(to: CGPoint(x: cx + dx * (r - len), y: cy + dy * (r - len)))
            p.addLine(to: CGPoint(x: cx + dx * r, y: cy + dy * r))
            let fade: Double = lit > 0 ? 0.45 + 0.55 * Double(i) / lit : 1
            let color: Color = on ? tint.opacity(head ? 1 : fade) : off
            ctx.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }
    }
}

// MARK: - Мелкие детали

/// Пилюля состояния: «Идёт», «В норме», «Перерасход».
struct StatusPill: View {
    var text: String
    var tint: Color = Palette.income
    var live = false
    @State private var blink = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 5) {
            if live {
                Circle().fill(tint).frame(width: 6, height: 6).opacity(blink ? 0.35 : 1)
                    .onAppear {
                        guard !reduceMotion else { return }
                        withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) { blink = true }
                    }
            }
            Text(text).font(.caption.weight(.semibold)).lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, DS.s10).padding(.vertical, 5)
        .background(Capsule().fill(tint.opacity(0.14)).overlay(Capsule().strokeBorder(tint.opacity(0.3), lineWidth: 1)))
    }
}

/// Надстрочная подпись: мелко, прописными, с разрядкой.
struct Eyebrow: View {
    var text: String
    var tint: Color = Palette.muted
    init(_ text: String, tint: Color = Palette.muted) { self.text = text; self.tint = tint }
    var body: some View {
        Text(text.uppercased(with: .current)).font(.caption2.weight(.semibold)).tracking(1.1).foregroundStyle(tint).lineLimit(2)
    }
}

/// Шапка карточки: цветной значок, название и что-нибудь справа (пилюля, подпись).
struct CardHeader<Trailing: View>: View {
    var symbol: String
    var title: String
    var tint: Color
    var trailing: Trailing

    init(symbol: String, title: String, tint: Color, @ViewBuilder trailing: () -> Trailing) {
        self.symbol = symbol; self.title = title; self.tint = tint; self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(2)
            Spacer(minLength: DS.s8)
            trailing
        }
    }
}

extension CardHeader where Trailing == EmptyView {
    init(symbol: String, title: String, tint: Color) { self.init(symbol: symbol, title: title, tint: tint) { EmptyView() } }
}


// MARK: - Сегменты

/// Переключатель из нескольких пунктов: тихая дорожка-капсула и плашка, которая переезжает к выбранному.
struct Segments<T: Hashable>: View {
    @Binding var selection: T
    var items: [(T, String)]
    var height: CGFloat = 38
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(selection: Binding<T>, items: [(T, String)], height: CGFloat = 38) {
        self._selection = selection
        self.items = items
        self.height = height
    }

    var body: some View {
        let index = items.firstIndex { $0.0 == selection } ?? 0
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                let on = item.0 == selection
                Button {
                    guard !on else { return }
                    if reduceMotion { selection = item.0 } else { withAnimation(.snappy(duration: 0.28)) { selection = item.0 } }
                } label: {
                    Text(item.1)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        // Все подписи одного размера: при крупном шрифте капсула не растёт.
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        .foregroundStyle(on ? Palette.onInk : Palette.muted)
                        .padding(.horizontal, DS.s6)
                        .frame(maxWidth: .infinity).frame(height: height - 6)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
        // Одна плашка, которая переезжает под выбранный пункт: без двойного силуэта и мигания подписей.
        .background(alignment: .leading) {
            GeometryReader { geo in
                let w = geo.size.width / CGFloat(max(items.count, 1))
                Capsule().fill(Palette.ink)
                    .shadow(color: .black.opacity(0.14), radius: 4, y: 2)
                    .frame(width: w, height: geo.size.height)
                    .offset(x: w * CGFloat(index))
            }
        }
        .padding(3)
        .glassTrack(Capsule())
        .sensoryFeedback(.selection, trigger: selection)
    }
}

// MARK: - Период

/// «‹ Декабрь ›»: одна капсула вместо трёх разнесённых кнопок.
struct PeriodPill: View {
    var title: String
    var canBack = true
    var canForward = true
    var onTitle: (() -> Void)? = nil
    var back: () -> Void
    var forward: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", String(localized: "Назад"), canBack, back)
            Group {
                if let onTitle {
                    Button(action: onTitle) { label }.buttonStyle(.plain)
                } else { label }
            }
            arrow("chevron.right", String(localized: "Вперёд"), canForward, forward)
        }
        .padding(.horizontal, DS.s4)
        .frame(height: 40)
        .background(Capsule().fill(Palette.ink.opacity(0.07)))
        .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.06), lineWidth: 1))
        .frame(maxWidth: .infinity)
    }

    private var label: some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.75)
            .contentTransition(.numericText())
            .padding(.horizontal, DS.s6)
            .frame(minWidth: 96)
    }

    private func arrow(_ symbol: String, _ name: String, _ enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.footnote.weight(.bold))
                .foregroundStyle(enabled ? Palette.ink : Palette.ink.opacity(0.22))
                .frame(width: 36, height: 40).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .disabled(!enabled)
        .accessibilityLabel(Text(name))
    }
}

// MARK: - Линия-бюджет

/// Полоса лимита с меткой темпа: заливка — сколько потрачено, засечка — где стоило бы быть сегодня.
/// Тот же язык, что у кольца бюджета: видно не только «сколько», но и «быстро или медленно».
struct PaceLine: View {
    var fraction: Double
    /// Доля периода, которая уже прошла; nil — метку не показываем (прошлые периоды).
    var expected: Double? = nil
    var tint: Color = Palette.ink
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let f = CGFloat(max(0, min(1, fraction)))
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.ink.opacity(0.1)).frame(height: 6)
                Capsule().fill(LinearGradient(colors: [tint.opacity(0.65), tint], startPoint: .leading, endPoint: .trailing))
                    .frame(width: shown ? max(6, g.size.width * f) : 6, height: 6)
                if let e = expected {
                    RoundedRectangle(cornerRadius: 1).fill(Palette.ink)
                        .frame(width: 2, height: 14)
                        .offset(x: max(0, min(g.size.width - 2, g.size.width * CGFloat(max(0, min(1, e))) - 1)))
                        .opacity(shown ? 0.85 : 0)
                }
            }
            .frame(height: g.size.height)
        }
        .frame(height: 14)
        .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.15), value: shown)
        .animation(reduceMotion ? nil : .snappy, value: fraction)
        .onAppear { shown = true }
        .accessibilityElement()
        .accessibilityValue(Text(Double(f).formatted(.percent.precision(.fractionLength(0)))))
    }
}

// MARK: - Стопка аватаров

/// Кружки участников внахлёст на общей подложке-капсуле.
struct AvatarStack: View {
    var names: [String]
    var size: CGFloat = 34
    var limit = 5
    /// Свои цвета по порядку — когда экран уже раздал их участникам. Иначе цвет берётся из имени.
    var colors: [Color]? = nil

    var body: some View {
        let shown = Array(names.prefix(limit))
        HStack(spacing: -size * 0.28) {
            ForEach(Array(shown.enumerated()), id: \.offset) { i, n in
                let c = colors.flatMap { i < $0.count ? $0[i] : nil } ?? Color(hex: Palette.swatches[n.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Palette.swatches.count])
                Text(String(n.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(Circle().fill(LinearGradient(colors: [c, c.mix(with: .black, by: 0.25)], startPoint: .top, endPoint: .bottom)))
                    .overlay(Circle().strokeBorder(Palette.card, lineWidth: 2))
                    .zIndex(Double(shown.count - i))
            }
            if names.count > limit {
                Text("+\(names.count - limit)").font(.system(size: size * 0.36, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink).frame(width: size, height: size)
                    .background(Circle().fill(Palette.ink.opacity(0.1))).overlay(Circle().strokeBorder(Palette.card, lineWidth: 2))
            }
        }
        .padding(4)
        .background(Capsule().fill(Palette.ink.opacity(0.06)))
        .accessibilityElement()
        .accessibilityLabel(Text(names.joined(separator: ", ")))
    }
}

// MARK: - Цифровая клавиатура

/// Общая клавиатура суммы: одни и те же клавиши во всех окнах ввода.
struct NumberPad: View {
    @Binding var text: String
    var keyHeight: CGFloat = 54
    static let sep = Locale.current.decimalSeparator ?? ","

    static func value(_ text: String) -> Double { Double(text.replacingOccurrences(of: sep, with: ".")) ?? 0 }
    static func plain(_ v: Double) -> String {
        (v.rounded() == v ? String(Int(v)) : String(format: "%.2f", v)).replacingOccurrences(of: ".", with: sep)
    }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
            ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", Self.sep, "0", "⌫"], id: \.self) { k in
                Button { tap(k) } label: {
                    Group { if k == "⌫" { Image(systemName: "delete.left") } else { Text(k) } }
                        .font(.system(.title2, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: keyHeight)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.07)))
                        .foregroundStyle(Palette.ink)
                }
                .buttonStyle(KeyStyle())
                .accessibilityLabel(Text(k == "⌫" ? String(localized: "Стереть") : k))
            }
        }
        .sensoryFeedback(.selection, trigger: text)
    }

    private func tap(_ k: String) {
        switch k {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case Self.sep: if !text.contains(Self.sep) { text = (text.isEmpty ? "0" : text) + Self.sep }
        default:
            if let r = text.range(of: Self.sep), text[r.upperBound...].count >= 2 { return }
            if text.count >= 9 { return }
            text = text == "0" ? k : text + k
        }
    }
}

// MARK: - Долг: вернули часть или изменить сумму

struct DebtPad: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let debt: Debt
    var onDone: () -> Void = {}
    /// 0 — вернули часть, 1 — долг вырос, 2 — долг уменьшили (простили, пересчитали).
    @State private var mode = 0
    @State private var text = ""

    private var value: Double { NumberPad.value(text) }
    private var after: Double {
        switch mode {
        case 1: return debt.left + value
        default: return max(0, debt.left - value)
        }
    }

    var body: some View {
        VStack(spacing: DS.s14) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(debt.person).font(.headline).lineLimit(1)
                Spacer()
                GlassButton(symbol: "checkmark", label: String(localized: "Сохранить")) { save() }
                    .opacity(value > 0 ? 1 : 0.35).disabled(value <= 0)
            }
            Spacer(minLength: 0)
            VStack(spacing: DS.s4) {
                Eyebrow(debt.iOwe ? String(localized: "Я должен") : String(localized: "Мне должны"))
                Text(Money.format(debt.left, debt.currency)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
            }
            BigAmount(value: value, currency: debt.currency, size: 60, color: value > 0 ? Palette.ink : Palette.faint, roll: false)
            HStack(spacing: DS.s6) {
                Image(systemName: "arrow.turn.down.right").font(.caption.weight(.bold))
                Text(after <= 0.009 ? String(localized: "Долг будет закрыт") : String(localized: "Станет: осталось \(Money.format(after, debt.currency))"))
                    .contentTransition(.numericText())
            }
            .font(.subheadline.weight(.medium)).monospacedDigit()
            .foregroundStyle(after <= 0.009 ? Palette.income : Palette.muted)
            .animation(.snappy, value: after)
            if mode != 1 {
                HStack(spacing: DS.s8) {
                    quick(String(localized: "Четверть"), debt.left / 4)
                    quick(String(localized: "Половина"), debt.left / 2)
                    quick(String(localized: "Всё"), debt.left)
                }
            }
            Spacer(minLength: 0)
            Segments(selection: $mode, items: [(0, String(localized: "Вернули")), (1, String(localized: "Увеличить")), (2, String(localized: "Уменьшить"))], height: 44)
            NumberPad(text: $text)
            PrimaryButton(title: String(localized: "Сохранить")) { save() }
                .opacity(value > 0 ? 1 : 0.4).disabled(value <= 0)
        }
        .padding(DS.s16)
        .backdrop(Palette.accent)
        .presentationDetents([.large])
    }

    private func quick(_ title: String, _ v: Double) -> some View {
        Button { text = NumberPad.plain((v * 100).rounded() / 100) } label: {
            Text(title).font(.subheadline.weight(.semibold))
                .padding(.horizontal, DS.s14).frame(minHeight: 36)
                .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
        }
        .buttonStyle(PressStyle())
    }

    private func save() {
        let v = value
        guard v > 0 else { return }
        let m = mode, debt = debt
        store.change { dd in
            guard let i = dd.debts.firstIndex(where: { $0.id == debt.id }) else { return }
            switch m {
            case 0:
                // Возврат: мне вернули — деньги пришли; я вернул — ушли.
                let r = min(v, dd.debts[i].left)
                DebtEditor.moveMoney(&dd, debt: debt, amount: r, giving: debt.iOwe)
                dd.debts[i].repaid += r
                if dd.debts[i].left <= 0.009 { dd.debts[i].closed = true }
            case 1:
                dd.debts[i].amount += v
            default:
                dd.debts[i].amount = max(dd.debts[i].repaid, dd.debts[i].amount - v)
                if dd.debts[i].left <= 0.009 { dd.debts[i].closed = true }
            }
        }
        Haptic.success()
        store.show(m == 0 ? String(localized: "Возврат записан") : m == 1 ? String(localized: "Долг увеличен") : String(localized: "Долг уменьшен"))
        dismiss()
        onDone()
    }
}

// MARK: - Плавающая кнопка

/// Нижняя кнопка раздела: список заканчивается над ней, а при прокрутке уходит в фон.
struct FloatBar<Content: View>: View {
    @ViewBuilder var content: Content
    @Environment(\.inGlassSheet) private var inGlass
    var body: some View {
        content
            .padding(.top, DS.s24).padding(.bottom, DS.s8)
            .frame(maxWidth: .infinity)
            .background {
                // В стеклянном листе кнопка сама из стекла и висит над содержимым — плотной подложки нет.
                if !inGlass {
                // Плотная панель: под кнопкой ничего не просвечивает, список растворяется только у самой кромки.
                LinearGradient(stops: [.init(color: Palette.bg.opacity(0), location: 0), .init(color: Palette.bg, location: 0.24), .init(color: Palette.bg, location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                }
            }
    }
}

// MARK: - Вступление экрана-списка

/// Первая строка списка настроек: что это за раздел и зачем он. Свечение — цвета раздела.
struct ListIntro: View {
    var symbol: String
    var title: String
    var text: String
    var tint: Color
    var body: some View {
        HStack(alignment: .top, spacing: DS.s12) {
            CategoryIcon(symbol: symbol, color: tint, size: DS.iconML)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(title).font(.headline).foregroundStyle(Palette.ink)
                Text(text).font(.footnote).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .card(padding: DS.s16, radius: DS.rCard, tint: tint)
        .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Подпись под пальцем на графике

/// Плашка над выбранной точкой графика: что это за день и сколько там.
struct ScrubCallout: View {
    var title: String
    var value: String
    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.onInk.opacity(0.7))
            Text(value).font(.system(.caption, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(Palette.onInk)
        }
        .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
        .background(RoundedRectangle(cornerRadius: DS.s8, style: .continuous).fill(Palette.ink))
        .fixedSize()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Быстрые действия над «+»

/// Долгое нажатие на «+»: способы записи поднимаются столбиком над кнопкой. Обычное касание по-прежнему открывает ввод суммы.
/// Где лежат пункты веера и какой сейчас под пальцем: зажали «+» и, не отпуская, ведёте к пункту.
@Observable
final class FanTracker {
    var frames: [Int: CGRect] = [:]
    var highlight: Int?

    func item(at p: CGPoint) -> Int? {
        frames.first { $0.value.insetBy(dx: -16, dy: -8).contains(p) }?.key
    }
}

struct PlusFan: View {
    var tracker: FanTracker? = nil
    var close: () -> Void
    var pick: (Route) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    static var items: [(String, String, Color, Route)] {
        [
            ("bookmark.fill", String(localized: "Шаблоны"), Palette.violet, .hub(.templates)),
            ("text.bubble.fill", String(localized: "Фразой"), Palette.sky, .phrase),
            ("doc.viewfinder", String(localized: "Чек или выписка"), Palette.income, .scan),
            ("mic.fill", String(localized: "Голос"), Palette.coral, .voice),
        ]
    }

    var body: some View {
        let items = Self.items
        let hi = tracker?.highlight
        ZStack(alignment: .bottomTrailing) {
            Rectangle().fill(.black.opacity(shown ? 0.38 : 0))
                .background(.ultraThinMaterial.opacity(shown ? 0.6 : 0))
                .ignoresSafeArea()
                .onTapGesture(perform: close)
                .accessibilityLabel(Text(String(localized: "Закрыть")))
                .accessibilityAddTraits(.isButton)
            VStack(alignment: .trailing, spacing: DS.s12) {
                ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                    let delay = Double(items.count - 1 - i) * 0.04
                    let on = hi == i
                    Button { pick(item.3) } label: {
                        HStack(spacing: DS.s10) {
                            Text(item.1).font(.system(.subheadline, design: .rounded).weight(.semibold))
                                .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                .padding(.horizontal, DS.s14).frame(minHeight: 40)
                                .background { if on { Capsule().fill(Palette.ink) } }
                                .glassTrack(Capsule())
                            // Значок — объёмная цветная «таблетка»: градиент цвета способа, блик сверху, белый символ.
                            Image(systemName: item.0).font(.system(size: 21, weight: .semibold)).foregroundStyle(.white)
                                .symbolRenderingMode(.hierarchical)
                                .frame(width: 54, height: 54)
                                .background(
                                    Circle().fill(LinearGradient(colors: [item.2.mix(with: .white, by: 0.18), item.2.mix(with: .black, by: 0.22)],
                                                                 startPoint: .top, endPoint: .bottom))
                                )
                                .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.35), .clear], startPoint: .top, endPoint: .center)).padding(2).blendMode(.plusLighter).opacity(0.5))
                                .overlay(Circle().strokeBorder(.white.opacity(on ? 0.7 : 0.22), lineWidth: on ? 2 : 1))
                                .shadow(color: item.2.opacity(on ? 0.75 : 0.35), radius: on ? 16 : 8, y: 3)
                        }
                        .scaleEffect(on ? 1.08 : 1, anchor: .trailing)
                        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
                        .animation(.spring(duration: 0.25, bounce: 0.4), value: on)
                    }
                    .buttonStyle(PressStyle())
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { tracker?.frames[i] = $0 }
                    .opacity(shown ? 1 : 0)
                    .offset(y: shown ? 0 : 26)
                    .scaleEffect(shown ? 1 : 0.8, anchor: .bottomTrailing)
                    .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.32).delay(delay), value: shown)
                }
            }
            .padding(.trailing, 9).padding(.bottom, 62)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.2)) { shown = true } }
        .sensoryFeedback(.selection, trigger: hi)
        .accessibilityAction(.escape, close)
    }
}
