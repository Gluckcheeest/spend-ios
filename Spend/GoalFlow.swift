import SwiftUI

// MARK: - Значок цели по названию

/// Подбирает значок и цвет по названию цели на 7 языках: «Отпуск» → самолёт, «Подушка» → щит.
enum GoalIconGuess {
    private static let table: [(symbol: String, color: UInt32, words: [String])] = [
        ("airplane", 0x38BDF8, ["отпуск", "путешеств", "поездк", "отдых", "vacation", "trip", "travel", "holiday", "viaje", "vacacion", "voyage", "vacances",
                               "демалыс", "саяхат", "відпустк", "подорож", "vacanț", "vacant", "călător", "calator", "japan", "япони"]),
        ("shield.fill", 0x34D399, ["подушк", "резерв", "запас", "emergency", "safety", "rainy", "emergencia", "urgence", "coussin", "қор", "rezerv", "urgenț", "urgent"]),
        ("car.fill", 0xFB923C, ["машин", "авто", " car", "coche", "voiture", "көлік", "mașin", "masin"]),
        ("iphone", 0xA78BFA, ["телефон", "айфон", "смартфон", "iphone", "phone", "teléfono", "telefono", "téléphone", "telefon"]),
        ("laptopcomputer", 0x818CF8, ["ноутбук", "макбук", "компьютер", "laptop", "macbook", "computer", "portátil", "ordinateur", "ноутбук", "calculator"]),
        ("house.fill", 0xFBBF24, ["квартир", " дом", "жиль", "ипотек", "ремонт", "house", " home", "apartment", "flat", "casa", "piso", "maison", "appartement",
                                 "үй", "пәтер", "будин", "житл", "casă", "apartament"]),
        ("gift.fill", 0xFF6B5E, ["подар", "gift", "present", "regalo", "cadeau", "сыйлық", "подарун", "cadou"]),
        ("heart.fill", 0xF472B6, ["свадьб", "wedding", "boda", "mariage", " той ", "весілл", "nunt"]),
        ("graduationcap.fill", 0x818CF8, ["учеб", "обучен", "курс", "универ", "образован", "education", "course", "school", "university", "estudio", "étude",
                                          "оқу", "навчан", "освіт", "studii", "școal", "facultat"]),
        ("pawprint.fill", 0xFB7185, ["собак", " кот", "питом", "dog", " cat", " pet", "perro", "gato", "chien", " chat", "мысық", " ит ", "câine", "pisic"]),
        ("stroller.fill", 0xF9A8D4, ["ребён", "ребен", "малыш", "baby", "bebé", "bébé", "бала", "дитин", "copil", "bebe"]),
        ("gamecontroller.fill", 0x22D3EE, ["playstation", "xbox", "nintendo", "приставк", "консол", "console", "ойын"]),
        ("bicycle", 0xA3E635, ["велосипед", "самокат", "bike", "bicycle", "bici", "vélo", "велосипед", "bicicl"]),
        ("camera.fill", 0x94A3B8, ["камер", "фотоаппарат", "camera", "cámara", "appareil photo", "камера", "aparat"]),
        ("cross.case.fill", 0xF87171, ["лечен", "зуб", "операц", "health", "dental", "salud", "santé", "емдеу", "лікуван", "sănăt", "dentist"]),
    ]

    static func guess(_ name: String) -> (symbol: String, color: UInt32)? {
        let n = " " + name.lowercased() + " "
        guard n.trimmingCharacters(in: .whitespaces).count >= 2 else { return nil }
        return table.first { row in row.words.contains { n.contains($0) } }.map { ($0.symbol, $0.color) }
    }

    /// Первая буква названия — значок, пока по названию ничего не подобрано.
    static func letter(_ name: String) -> String? {
        name.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() }
    }
}

/// Крупный значок цели: печать цвета цели, внутри символ или первая буква.
struct GoalBadge: View {
    var symbol: String
    var letter: String?
    var color: Color
    var size: CGFloat = 92
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if !reduceTransparency {
                // Свет не шире самой плашки-витрины: иначе строка списка срезала его ровным краем.
                Circle().fill(RadialGradient(colors: [color.opacity(0.42), .clear], center: .center, startRadius: 2, endRadius: size * 0.78))
                    .frame(width: size * 1.56, height: size * 1.56)
            }
            Image(systemName: "seal.fill")
                .font(.system(size: size))
                .foregroundStyle(LinearGradient(colors: [color, color.mix(with: .black, by: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .shadow(color: color.opacity(0.5), radius: 18)
            Group {
                if symbol == "target", let letter {
                    Text(letter).font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())
                } else {
                    Image(systemName: symbol).font(.system(size: size * 0.36, weight: .bold))
                        .contentTransition(.symbolEffect(.replace))
                }
            }
            .foregroundStyle(.white)
        }
        .frame(width: size * 1.3, height: size * 1.3)
        .animation(.spring(duration: 0.45, bounce: 0.35), value: symbol)
        .animation(.spring(duration: 0.45), value: color)
        .accessibilityHidden(true)
    }
}

// MARK: - Окно суммы с клавиатурой (сумма цели)

/// Сумма цели: крупно, клавиатура NumberPad, быстрые круглые суммы. Без системной клавиатуры.
struct GoalTargetPad: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var currency: String
    var hint: ((Double) -> String?)? = nil
    var onSave: (Double) -> Void
    @State var text: String

    init(title: String, value: Double, currency: String, hint: ((Double) -> String?)? = nil, onSave: @escaping (Double) -> Void) {
        self.title = title; self.currency = currency; self.hint = hint; self.onSave = onSave
        _text = State(initialValue: value > 0 ? NumberPad.plain(value) : "")
    }

    private var value: Double { NumberPad.value(text) }

    var body: some View {
        VStack(spacing: DS.s14) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(title).font(.headline).lineLimit(1)
                Spacer()
                GlassButton(symbol: "checkmark", label: String(localized: "Сохранить")) { save() }
                    .opacity(value > 0 ? 1 : 0.35).disabled(value <= 0)
            }
            BigAmount(value: value, currency: currency, size: 56, color: value > 0 ? Palette.ink : Palette.faint, roll: false)
            if let h = hint?(value) {
                Text(h).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).monospacedDigit()
                    .multilineTextAlignment(.center).contentTransition(.numericText())
            }
            HStack(spacing: DS.s8) {
                ForEach(roundSteps, id: \.self) { v in
                    Button { text = NumberPad.plain(v) } label: {
                        Text(Money.short(v, currency)).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, DS.s14).frame(minHeight: 36)
                            .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            NumberPad(text: $text).padding(.top, DS.s8)
            PrimaryButton(title: String(localized: "Сохранить")) { save() }
                .opacity(value > 0 ? 1 : 0.4).disabled(value <= 0)
        }
        .padding(DS.s16)
        .backdrop(Palette.coral)
        .presentationDetents([.height(600), .large])
        .presentationDragIndicator(.visible)
    }

    /// Круглые суммы в масштабе валюты: 500 / 1 000 / 5 000 € или 5 000 / 10 000 / 50 000 ₸.
    private var roundSteps: [Double] {
        let unit = (Money.roundUnit(currency))
        return [unit * 5, unit * 10, unit * 50]
    }

    private func save() {
        guard value > 0 else { return }
        onSave(value)
        dismiss()
    }
}

extension Money {
    /// Порядок «круглой» суммы для валюты: 100 для евро, 1 000 для рубля, тенге и т. п.
    static func roundUnit(_ code: String) -> Double {
        switch code {
        case "RUB", "KZT", "UAH", "JPY", "HUF", "INR", "THB", "TRY", "CZK": return 1_000
        case "RON", "PLN", "SEK", "NOK", "DKK", "CNY", "MDL", "GEL", "AED": return 500
        default: return 100
        }
    }
}

// MARK: - Пополнить или снять

/// Пополнение цели: клавиатура, быстрые суммы (в месяц, остаток), дата и живое кольцо «станет».
struct GoalPad: View {
    @Environment(\.dismiss) private var dismiss
    let goal: Goal
    var onSave: (Double, Date) -> Void
    @State var deposit: Bool
    @State private var text = ""
    @State private var date = Date()
    @State private var pickDate = false

    private var value: Double { NumberPad.value(text) }
    private var after: Double { deposit ? goal.saved + value : max(0, goal.saved - value) }
    private var afterProgress: Double { goal.target > 0 ? min(1, after / goal.target) : 0 }
    private var left: Double { max(0, goal.target - goal.saved) }

    var body: some View {
        let tint = Color(hex: goal.colorHex)
        VStack(spacing: DS.s14) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(goal.name).font(.headline).lineLimit(1)
                Spacer()
                GlassButton(symbol: "checkmark", label: String(localized: "Сохранить")) { save() }
                    .opacity(value > 0 ? 1 : 0.35).disabled(value <= 0)
            }
            Spacer(minLength: 0)
            BigAmount(value: value, currency: goal.currency, size: 60, color: value > 0 ? Palette.ink : Palette.faint, roll: false)
            HStack(spacing: DS.s10) {
                ZStack {
                    TickRing(progress: afterProgress, ticks: 36, tint: tint, length: 6)
                    Image(systemName: afterProgress >= 1 ? "checkmark" : goal.symbol).font(.caption.weight(.bold)).foregroundStyle(tint)
                }
                .frame(width: 40, height: 40)
                Text(afterProgress >= 1 && deposit
                     ? String(localized: "Цель будет собрана")
                     : String(localized: "Станет: \(Money.format(after, goal.currency)) из \(Money.format(goal.target, goal.currency))"))
                    .font(.subheadline.weight(.medium)).monospacedDigit()
                    .foregroundStyle(afterProgress >= 1 && deposit ? Palette.income : Palette.muted)
                    .contentTransition(.numericText())
            }
            .animation(.snappy, value: after)
            HStack(spacing: DS.s8) {
                if deposit {
                    if let m = GoalMath.perMonth(goal), m > 0, m < left { quick(String(localized: "В месяц"), m) }
                    if left > 0 { quick(String(localized: "Остаток"), left) }
                    if left > 1 { quick(String(localized: "Половина"), left / 2) }
                } else if goal.saved > 0 {
                    quick(String(localized: "Половина"), goal.saved / 2)
                    quick(String(localized: "Всё"), goal.saved)
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: DS.s8) {
                Segments(selection: $deposit, items: [(true, String(localized: "Пополнить")), (false, String(localized: "Снять"))], height: 44)
                Button { pickDate = true } label: {
                    Label(dateTitle, systemImage: "calendar").font(.subheadline.weight(.semibold)).lineLimit(1)
                        .padding(.horizontal, DS.s12).frame(height: 44)
                        .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                }
                .buttonStyle(PressStyle())
                .fixedSize()
            }
            NumberPad(text: $text)
            PrimaryButton(title: deposit ? String(localized: "Пополнить") : String(localized: "Снять")) { save() }
                .opacity(value > 0 ? 1 : 0.4).disabled(value <= 0)
        }
        .padding(DS.s16)
        .backdrop(Palette.coral)
        .presentationDetents([.height(640), .large])
        .sheet(isPresented: $pickDate) {
            DatePicker(String(localized: "Дата"), selection: $date, in: ...Date(), displayedComponents: .date)
                .datePickerStyle(.graphical).tint(Palette.control).padding(DS.s16)
                .presentationDetents([.medium])
        }
    }

    private var dateTitle: String {
        if Cal.current.isDateInToday(date) { return String(localized: "Сегодня") }
        if Cal.current.isDateInYesterday(date) { return String(localized: "Вчера") }
        return DayFormat.dayMonth(date)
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
        guard value > 0 else { return }
        onSave(deposit ? value : -min(value, goal.saved), date)
        dismiss()
    }
}

// MARK: - Удержать, чтобы завершить

/// Кнопка, которую нужно удерживать: заливка бежит слева направо, отпустил раньше — откатывается.
/// VoiceOver завершает сразу по двойному касанию (действие по умолчанию).
struct HoldToConfirm: View {
    var title: String
    var duration: Double = 1.1
    var action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var pressing = false

    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Palette.ink.opacity(0.1))
                Capsule().fill(Palette.control).frame(width: max(0, g.size.width * progress))
                label(Palette.ink)
                label(Palette.onControl).mask(alignment: .leading) { Rectangle().frame(width: g.size.width * progress) }
            }
        }
        .frame(height: DS.controlL)
        .contentShape(Capsule())
        .scaleEffect(pressing ? 0.98 : 1)
        .onLongPressGesture(minimumDuration: duration, maximumDistance: 40, pressing: { p in
            pressing = p
            withAnimation(p ? .linear(duration: duration) : .spring(duration: 0.35)) { progress = p ? 1 : 0 }
        }, perform: {
            Haptic.success()
            action()
            progress = 0
        })
        .sensoryFeedback(.impact(weight: .light), trigger: pressing) { _, now in now }
        .accessibilityElement()
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }

    private func label(_ color: Color) -> some View {
        HStack(spacing: DS.s8) {
            Image(systemName: "hand.tap.fill")
            Text(title)
        }
        .font(.headline).foregroundStyle(color)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Идеи целей

enum GoalIdeas {
    static var list: [(name: String, symbol: String, color: UInt32)] {
        [
            (String(localized: "Отпуск"), "airplane", 0x38BDF8),
            (String(localized: "Подушка безопасности"), "shield.fill", 0x34D399),
            (String(localized: "Новая машина"), "car.fill", 0xFB923C),
            (String(localized: "Новый телефон"), "iphone", 0xA78BFA),
            (String(localized: "Своё жильё"), "house.fill", 0xFBBF24),
            (String(localized: "Подарки на праздники"), "gift.fill", 0xFF6B5E),
        ]
    }
}
