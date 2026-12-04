import SwiftUI

/// Три экрана: что умеет Spend → приватность → быстрая настройка.
struct OnboardingView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    // `-onb-setup` открывает сразу страницу настроек (она идёт после слайдов) — для снимков.
    @State private var page = DebugFlags.args.contains("-onb-setup") ? 3 : 0
    @State private var currency = DefaultData.regionCurrency
    @State private var budget: Double?
    @State private var name = ""
    @State private var appeared = false
    @State private var firstAmount: Double?
    @State private var firstCategory: String?

    private struct Slide {
        var symbol: String
        var title: String
        var text: String
        var color: UInt32
        var chips: [String]
    }

    private let slides: [Slide] = [
        Slide(symbol: "bolt.fill", title: String(localized: "Записывай\nза секунду"),
              text: String(localized: "Калькулятор, голос, скан чека или Apple Pay — трата появится сама."),
              color: 0xFFB27A, chips: [String(localized: "☕️ Кофе 4,50"), String(localized: "🚕 Такси 25"), String(localized: "🛒 Продукты 82")].map(\.noEmoji)),
        Slide(symbol: "chart.pie.fill", title: String(localized: "Видно, сколько\nможно тратить"),
              text: String(localized: "Бюджет на месяц, остаток на день, прогноз и понятная аналитика."),
              color: 0x60A5FA, chips: [String(localized: "Осталось 12 € в день"), String(localized: "−18% к обычному"), String(localized: "Тихих дней: 9")].map(\.noEmoji)),
        Slide(symbol: "lock.shield.fill", title: String(localized: "Всё остаётся\nна iPhone"),
              text: String(localized: "Без регистрации и банковских паролей. Данные — только у вас и в вашем iCloud."),
              color: 0xA78BFA, chips: ["Face ID", String(localized: "Без аккаунта"), String(localized: "Экспорт в CSV")].map(\.noEmoji)),
    ]

    var body: some View {
        let tint = Color(hex: page < slides.count ? slides[page].color : 0xFFB27A)
        ZStack {
            Palette.bg.ignoresSafeArea()
            RadialGradient(colors: [tint.opacity(0.45), .clear], center: .top, startRadius: 10, endRadius: 520)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.6), value: page)

            VStack(spacing: 0) {
                HStack {
                    if page > 0 {
                        GlassButton(symbol: "chevron.left", size: 40, label: String(localized: "Назад")) { withAnimation(DS.Motion.move) { page -= 1 } }
                            .transition(.scale.combined(with: .opacity))
                    }
                    Spacer()
                    if page < slides.count {
                        Button(String(localized: "Пропустить")) { withAnimation(DS.Motion.move) { page = slides.count } }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                            .frame(minHeight: 44)
                            .transition(.opacity)
                    }
                }
                .frame(height: 44)
                .padding(.horizontal, DS.s20).padding(.top, DS.s4)
                .animation(.snappy, value: page)

                TabView(selection: $page) {
                    ForEach(slides.indices, id: \.self) { i in
                        slide(slides[i], index: i).tag(i)
                    }
                    setup.tag(slides.count)
                    FirstExpenseStep(currency: currency, amount: $firstAmount, categoryID: $firstCategory).tag(slides.count + 1)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: DS.s8) {
                    ForEach(0...(slides.count + 1), id: \.self) { i in
                        Capsule()
                            .fill(i == page ? tint : Palette.ink.opacity(0.2))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .animation(.spring(duration: 0.4), value: page)
                .padding(.bottom, DS.s24)

                PrimaryButton(title: page <= slides.count ? String(localized: "Дальше")
                              : (firstAmount ?? 0) > 0 ? String(localized: "Записать и начать") : String(localized: "Начать")) {
                    if page <= slides.count {
                        withAnimation(DS.Motion.move) { page += 1 }
                    } else {
                        finish()
                    }
                }
                .padding(.horizontal, DS.s24)
                .padding(.bottom, DS.s12)
                #if DEBUG
                // Тестовая сборка: сразу посмотреть приложение с примерными данными.
                Button(String(localized: "Посмотреть на примере")) { store.change { $0 = DemoData.make() } }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.bottom, DS.s8)
                #endif
            }
        }
        .haptic(.selection, trigger: page)
    }

    private func finish() {
        store.finishOnboarding(currency: currency, budget: budget, name: name.trimmingCharacters(in: .whitespaces))
        if let v = firstAmount, v > 0 {
            var t = Txn(kind: .expense, amount: v, currency: currency, accountID: store.data.accounts.first?.id)
            t.categoryID = firstCategory
            store.save(t, isNew: true)
        }
    }

    /// Сначала содержимое (живой пример), потом короткий текст слева — без «приветствия по центру».
    private func slide(_ s: Slide, index: Int) -> some View {
        VStack(alignment: .leading, spacing: DS.s20) {
            Spacer()
            // При крупном шрифте пример уходит совсем: текст и подсказки важнее.
            if !typeSize.isAccessibilitySize && typeSize < .xxLarge {
                OnboardingDemo(index: index, color: Color(hex: s.color), active: page == index)
                    .frame(maxWidth: .infinity)
                    .layoutPriority(-1)
                Spacer(minLength: DS.s8)
            }
            Text(s.title)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .multilineTextAlignment(.leading)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)
            Text(s.text)
                .font(.body)
                .foregroundStyle(Palette.muted)
                .fixedSize(horizontal: false, vertical: true)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.s8) { chips(s) }
                VStack(alignment: .leading, spacing: DS.s8) { chips(s) }
            }
            .padding(.bottom, DS.s8)
        }
        .padding(.horizontal, DS.s24)
    }

    @ViewBuilder
    private func chips(_ s: Slide) -> some View {
        ForEach(Array(s.chips.enumerated()), id: \.element) { i, c in
            Text(c)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                .background(Capsule().fill(Palette.ink.opacity(0.08)))
                .entrance(i + 2)
        }
    }


    /// Круглые суммы в масштабе выбранной валюты.
    private var budgetPresets: [Double] {
        let scale: [String: Double] = ["RON": 5, "UAH": 40, "KZT": 500, "PLN": 4, "CZK": 25, "HUF": 400, "TRY": 40, "SEK": 10, "NOK": 10, "DKK": 7, "JPY": 150, "CNY": 7, "ILS": 4, "BGN": 2]
        let k = scale[currency] ?? 1
        return [500, 1000, 1500, 2500].map { $0 * k }
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if !typeSize.isAccessibilitySize {
                    OnboardingMosaic(active: page == slides.count)
                        .padding(.horizontal, -DS.s24)
                }
                Text(String(localized: "Пара настроек"))
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .padding(.top, DS.s8)
                Text(String(localized: "Всё можно поменять позже в настройках."))
                    .foregroundStyle(Palette.muted)

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Как к вам обращаться")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    TextField(String(localized: "Имя (необязательно)"), text: $name)
                        .textInputAutocapitalization(.words)
                        .card(padding: DS.s16, radius: DS.rXL)
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Основная валюта")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    Menu {
                        ForEach(DefaultData.currencies, id: \.self) { c in
                            Button("\(Currencies.flag(c)) \(c) — \(Currencies.name(c))") { currency = c }
                        }
                    } label: {
                        HStack {
                            Text(Currencies.flag(currency)).font(.title2)
                            VStack(alignment: .leading) {
                                Text(currency).font(.headline).foregroundStyle(Palette.ink)
                                Text(Currencies.name(currency)).font(.footnote).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(Palette.muted)
                        }
                        .card(padding: DS.s16, radius: DS.rXL)
                    }
                }

                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Бюджет на месяц")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    AmountField(placeholder: String(localized: "Например, 1500"), value: $budget, currency: currency)
                        .font(.title3.weight(.semibold))
                        .card(padding: DS.s16, radius: DS.rXL)
                    HStack(spacing: DS.s8) {
                        ForEach(budgetPresets, id: \.self) { v in
                            let on = budget == v
                            Button { withAnimation(.snappy) { budget = on ? nil : v } } label: {
                                Text(Money.short(v, currency))
                                    .font(.system(.footnote, design: .rounded).weight(.semibold)).monospacedDigit()
                                    .lineLimit(1).minimumScaleFactor(0.7)
                                    .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                    .frame(maxWidth: .infinity).frame(minHeight: 40)
                                    .background(Capsule().fill(on ? Palette.ink : Palette.ink.opacity(0.08)))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    Text(String(localized: "С бюджетом на главной будет видно, сколько осталось и сколько можно тратить в день."))
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
            }
            .padding(.horizontal, DS.s24)
            .padding(.bottom, DS.s24)
        }
        // Низ страницы растворяется: длинный перевод не обрывается на полуслове над точками.
        .mask(LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.93), .init(color: .clear, location: 1)],
                             startPoint: .top, endPoint: .bottom))
        .scrollDismissesKeyboard(.interactively)
    }
}


// MARK: - Мозаика категорий

/// Два ряда значков категорий над настройками: сразу видно, чем наполнится приложение.
private struct OnboardingMosaic: View {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    private static let top: [(String, Color)] = [
        ("fork.knife", Palette.coral), ("cart.fill", Palette.income), ("car.fill", Palette.sky), ("house.fill", Palette.violet),
        ("cup.and.saucer.fill", Palette.amber), ("airplane", Palette.cyan), ("heart.fill", Palette.magenta),
    ]
    private static let bottom: [(String, Color)] = [
        ("bag.fill", Palette.orange), ("film.fill", Palette.violet), ("cross.case.fill", Palette.coral), ("gift.fill", Palette.magenta),
        ("bolt.fill", Palette.amber), ("pawprint.fill", Palette.lime), ("book.fill", Palette.blue),
    ]

    var body: some View {
        VStack(spacing: DS.s10) {
            row(Self.top, shift: 0, from: 0)
            row(Self.bottom, shift: 27, from: Self.top.count)
        }
        .frame(maxWidth: .infinity)
        .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.14), .init(color: .black, location: 0.86), .init(color: .clear, location: 1)],
                             startPoint: .leading, endPoint: .trailing))
        .accessibilityHidden(true)
        .onAppear { if active { shown = true } }
        .onChange(of: active) { _, on in if on { shown = true } }
    }

    private func row(_ items: [(String, Color)], shift: CGFloat, from: Int) -> some View {
        HStack(spacing: DS.s10) {
            ForEach(items.indices, id: \.self) { i in
                let on = shown || reduceMotion
                CategoryIcon(symbol: items[i].0, color: items[i].1, size: 44)
                    .scaleEffect(on ? 1 : 0.4)
                    .opacity(on ? 1 : 0)
                    .animation(reduceMotion ? nil : .spring(duration: 0.5, bounce: 0.35).delay(Double(from + i) * 0.035), value: shown)
            }
        }
        .fixedSize()
        .offset(x: shift)
    }
}
