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
        Slide(symbol: "bolt.fill", title: "Записывай\nза секунду",
              text: "Калькулятор, голос, скан чека или Apple Pay — трата появится сама.",
              color: 0x34D399, chips: ["☕️ Кофе 4,50", "🚕 Такси 25", "🛒 Продукты 82"]),
        Slide(symbol: "chart.pie.fill", title: "Видно, сколько\nможно тратить",
              text: "Бюджет на месяц, остаток на день, прогноз и понятная аналитика.",
              color: 0x60A5FA, chips: ["Осталось 12 € в день", "−18% к обычному", "Тихих дней: 9"]),
        Slide(symbol: "lock.shield.fill", title: "Всё остаётся\nна iPhone",
              text: "Без регистрации и банковских паролей. Данные — только у вас и в вашем iCloud.",
              color: 0xA78BFA, chips: ["Face ID", "Без аккаунта", "Экспорт в CSV"]),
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
                            .fill(i == page ? tint : Color.white.opacity(0.2))
                            .frame(width: i == page ? 22 : 7, height: 7)
                    }
                }
                .animation(.spring(duration: 0.4), value: page)
                .padding(.bottom, 22)

                PrimaryButton(title: page < slides.count ? "Дальше" : "Начать", tint: tint) {
                    if page < slides.count {
                        withAnimation { page += 1 }
                    } else {
                        store.finishOnboarding(currency: currency, budget: budget, name: name.trimmingCharacters(in: .whitespaces))
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 12)
            }
        }
        .sensoryFeedback(.selection, trigger: page)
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
                ForEach(s.chips, id: \.self) { c in
                    Text(c)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().strokeBorder(Color.white.opacity(0.1)))
                }
            }
            .padding(.top, 6)
            Spacer()
        }
    }

    private var setup: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Пара настроек")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .padding(.top, 40)
                Text("Всё можно поменять позже в настройках.")
                    .foregroundStyle(Palette.muted)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Как к вам обращаться").font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    TextField("Имя (необязательно)", text: $name)
                        .textInputAutocapitalization(.words)
                        .card(padding: 16, radius: 18)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Основная валюта").font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    Menu {
                        ForEach(DefaultData.currencies, id: \.self) { c in
                            Button("\(Currencies.flag(c)) \(c) — \(Currencies.name(c))") { currency = c }
                        }
                    } label: {
                        HStack {
                            Text(Currencies.flag(currency)).font(.title2)
                            VStack(alignment: .leading) {
                                Text(currency).font(.headline).foregroundStyle(.white)
                                Text(Currencies.name(currency)).font(.footnote).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down").foregroundStyle(Palette.muted)
                        }
                        .card(padding: 16, radius: 18)
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Бюджет на месяц").font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    AmountField(placeholder: "Например, 1500", value: $budget, currency: currency)
                        .font(.title3.weight(.semibold))
                        .card(padding: 16, radius: 18)
                    Text("С бюджетом на главной будет видно, сколько осталось и сколько можно тратить в день.")
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }
}
