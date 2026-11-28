import SwiftUI

/// Три экрана: что умеет Spend → приватность → быстрая настройка.
struct OnboardingView: View {
    @Environment(SpendStore.self) private var store
    @State private var page = 0
    @State private var currency = DefaultData.regionCurrency
    @State private var budget: Double?
    @State private var name = ""
    @State private var appeared = false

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
              color: 0x34D399, chips: [String(localized: "☕️ Кофе 4,50"), String(localized: "🚕 Такси 25"), String(localized: "🛒 Продукты 82")]),
        Slide(symbol: "chart.pie.fill", title: String(localized: "Видно, сколько\nможно тратить"),
              text: String(localized: "Бюджет на месяц, остаток на день, прогноз и понятная аналитика."),
              color: 0x60A5FA, chips: [String(localized: "Осталось 12 € в день"), String(localized: "−18% к обычному"), String(localized: "Тихих дней: 9")]),
        Slide(symbol: "lock.shield.fill", title: String(localized: "Всё остаётся\nна iPhone"),
              text: String(localized: "Без регистрации и банковских паролей. Данные — только у вас и в вашем iCloud."),
              color: 0xA78BFA, chips: ["Face ID", String(localized: "Без аккаунта"), String(localized: "Экспорт в CSV")]),
    ]

    var body: some View {
        let tint = Color(hex: page < slides.count ? slides[page].color : 0x34D399)
        ZStack {
            Palette.bg.ignoresSafeArea()
            RadialGradient(colors: [tint.opacity(0.45), .clear], center: .top, startRadius: 10, endRadius: 520)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.6), value: page)

            VStack(spacing: 0) {
                TabView(selection: $page) {
                    ForEach(slides.indices, id: \.self) { i in
                        slide(slides[i]).tag(i)
                    }
                    setup.tag(slides.count)
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                HStack(spacing: 8) {
                    ForEach(0...slides.count, id: \.self) { i in
                        Capsule()
                            .fill(i == page ? tint : Palette.ink.opacity(0.2))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .animation(.spring(duration: 0.4), value: page)
                .padding(.bottom, 22)

                PrimaryButton(title: page < slides.count ? String(localized: "Дальше") : String(localized: "Начать"), tint: tint) {
                    if page < slides.count {
                        withAnimation { page += 1 }
                    } else {
                        store.finishOnboarding(currency: currency, budget: budget, name: name.trimmingCharacters(in: .whitespaces))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
                #if DEBUG
                // Тестовая сборка: сразу посмотреть приложение с примерными данными.
                Button(String(localized: "Посмотреть на примере")) { store.change { $0 = DemoData.make() } }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.bottom, 8)
                #endif
            }
        }
        .haptic(.selection, trigger: page)
    }

    private func slide(_ s: Slide) -> some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle().fill(Color(hex: s.color).opacity(0.12)).frame(width: 190, height: 190)
                Circle().fill(Color(hex: s.color).opacity(0.2)).frame(width: 128, height: 128)
                Image(systemName: s.symbol)
                    .font(.system(size: 54, weight: .semibold))
                    .foregroundStyle(Color(hex: s.color))
                    .symbolEffect(.bounce, value: page)
                    .symbolEffect(.breathe, options: .repeat(.continuous))
            }
            Text(s.title)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
            Text(s.text)
                .font(.body)
                .foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            VStack(spacing: 10) {
                ForEach(Array(s.chips.enumerated()), id: \.element) { i, c in
                    Text(c)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.1)))
                        .entrance(i + 2)
                }
            }
            .padding(.top, 6)
            Spacer()
        }
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text(String(localized: "Пара настроек"))
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .padding(.top, 40)
                Text(String(localized: "Всё можно поменять позже в настройках."))
                    .foregroundStyle(Palette.muted)

                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "Как к вам обращаться")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    TextField(String(localized: "Имя (необязательно)"), text: $name)
                        .textInputAutocapitalization(.words)
                        .card(padding: 16, radius: 18)
                }

                VStack(alignment: .leading, spacing: 8) {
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
                        .card(padding: 16, radius: 18)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text(String(localized: "Бюджет на месяц")).font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    AmountField(placeholder: String(localized: "Например, 1500"), value: $budget, currency: currency)
                        .font(.title3.weight(.semibold))
                        .card(padding: 16, radius: 18)
                    Text(String(localized: "С бюджетом на главной будет видно, сколько осталось и сколько можно тратить в день."))
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
