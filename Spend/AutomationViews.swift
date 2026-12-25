import SwiftUI
import AppIntents

// MARK: - Apple Pay автоимпорт

struct AutoImportView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var step = 0

    private var lastImport: Date? { UserDefaults(suiteName: SharedStore.appGroup)?.object(forKey: "lastWalletImport") as? Date }

    private let steps: [(String, String, String)] = [
        ("apps.iphone", String(localized: "Откройте «Команды»"), String(localized: "Вкладка «Автоматизация» → кнопка «+» → «Создать автоматизацию для себя».")),
        ("wallet.pass.fill", String(localized: "Выберите «Wallet»"), String(localized: "Отметьте свои карты и «При касании». Включите «Запускать сразу» и выключите «Уведомлять».")),
        ("plus.square.on.square", String(localized: "Добавьте действие Embera"), String(localized: "«Новая пустая автоматизация» → «Добавить действие» → найдите «Wallet Import» от Embera.")),
        ("link", String(localized: "Свяжите поля"), String(localized: "Нажмите «Сумма» → «Входные данные» → «Сумма». Так же: «Продавец» → «Продавец», «Карта» → «Карта».")),
        ("checkmark.seal.fill", String(localized: "Готово"), String(localized: "Оплатите что-нибудь телефоном или часами — трата появится в Embera за секунду, с категорией по правилам.")),
    ]

    var body: some View {
        let d = store.data
        let month = d.items(in: d.thisMonth).filter { $0.source == .applePay }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s20) {
                hero
                status(d, count: month.count)
                VStack(alignment: .leading, spacing: DS.s14) {
                    Text(String(localized: "Настройка за 1 минуту")).font(.headline)
                    ForEach(steps.indices, id: \.self) { i in
                        Button { withAnimation(.snappy) { step = i } } label: { stepRow(i) }.buttonStyle(.plain)
                    }
                    PrimaryButton(title: String(localized: "Открыть «Команды»")) {
                        if let url = URL(string: "shortcuts://") { openURL(url) }
                    }
                }
                .card()
                cards(d)
                extras(d)
                sources
                VStack(alignment: .leading, spacing: DS.s8) {
                    Label(String(localized: "Почему так"), systemImage: "info.circle").font(.subheadline.weight(.semibold))
                    Text(String(localized: "Apple не даёт приложениям читать покупки напрямую. Автоматизация «Команд» — официальный способ: iOS сама передаёт в Embera сумму, место и карту в момент оплаты. Данные остаются на телефоне."))
                        .font(.caption).foregroundStyle(Palette.muted)
                }
                .card()
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Автоимпорт"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hero: some View {
        HStack(spacing: 0) {
            node("apple.logo", "Apple Pay", .white)
            arrow
            node("square.stack.3d.up.fill", String(localized: "Команды"), Palette.magenta)
            arrow
            node("circle.dashed.inset.filled", "Embera", Palette.accent)
        }
        .padding(.vertical, DS.s24)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
                .fill(LinearGradient(colors: [Palette.cyan.opacity(0.18), Palette.accent.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }

    private func node(_ symbol: String, _ title: String, _ tint: Color) -> some View {
        VStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.system(.title2, weight: .semibold)).foregroundStyle(tint == .white ? .black : tint)
                .frame(width: DS.iconXL, height: DS.iconXL)
                .background(Circle().fill(tint == .white ? Color.white : tint.opacity(0.16)))
            Text(title).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }

    private var arrow: some View {
        Image(systemName: "chevron.right.2").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted).padding(.bottom, DS.s20)
    }

    private func status(_ d: AppData, count: Int) -> some View {
        HStack(spacing: DS.s14) {
            Circle().fill(lastImport == nil ? Palette.faint : Palette.accent).frame(width: 12, height: 12)
                .shadow(color: lastImport == nil ? .clear : Palette.accent, radius: 6)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(lastImport == nil ? String(localized: "Ещё не настроено") : String(localized: "Работает")).font(.headline)
                Text(lastImport.map { String(localized: "Последняя покупка: \(DayFormat.relative($0)) · в этом месяце \(count)") } ?? String(localized: "Пока не пришло ни одной покупки"))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
        }
        .card()
    }

    private func stepRow(_ i: Int) -> some View {
        let s = steps[i]
        let open = step == i
        return HStack(alignment: .top, spacing: DS.s14) {
            ZStack {
                Circle().fill(open ? Palette.control : Palette.ink.opacity(0.08))
                Text("\(i + 1)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(open ? Palette.onControl : Palette.ink)
            }
            .frame(width: DS.iconS, height: DS.iconS)
            VStack(alignment: .leading, spacing: DS.s4) {
                HStack {
                    Text(s.1).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                    Spacer()
                    Image(systemName: s.0).foregroundStyle(open ? Palette.control : Palette.faint)
                }
                if open {
                    Text(s.2).font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
        }
        .contentShape(Rectangle())
    }

    private func cards(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Карты и счета")).font(.headline)
            Text(String(localized: "Укажите, как карта называется в Wallet, — покупки попадут на нужный счёт. Без этого — на основной счёт."))
                .font(.caption).foregroundStyle(Palette.muted)
            ForEach(d.visibleAccounts.filter { $0.kind == .card || $0.kind == .bank }) { a in
                HStack {
                    Image(systemName: a.kind.symbol).foregroundStyle(Color(hex: a.colorHex))
                    Text(a.name)
                    Spacer()
                    Text(a.walletCardName.isEmpty ? String(localized: "не связана") : "«\(a.walletCardName)»")
                        .font(.caption).foregroundStyle(a.walletCardName.isEmpty ? Palette.faint : Palette.control)
                }
            }
            NavigationLink(value: HubPage.accounts) {
                Label(String(localized: "Настроить счета"), systemImage: "building.columns").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
            }
            NavigationLink(value: HubPage.rules) {
                Label(String(localized: "Правила категорий (\(d.rules.count))"), systemImage: "wand.and.stars").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
            }
        }
        .card()
    }

    private func extras(_ d: AppData) -> some View {
        let s = d.settings
        return VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Ещё получает")).font(.headline)
            Toggle(String(localized: "Продавец в заметке"), isOn: Binding(get: { s.walletMerchantNote }, set: { v in store.updateSettings { $0.walletMerchantNote = v } }))
            Toggle(String(localized: "Карта как тег"), isOn: Binding(get: { s.walletCardTag }, set: { v in store.updateSettings { $0.walletCardTag = v } }))
            Text(String(localized: "Метка на карте: добавьте перед Embera действие «Получить текущую геопозицию» (точность — до ста метров) и передайте широту и долготу в поля «Широта» и «Долгота».")) 
                .font(.caption).foregroundStyle(Palette.muted)
        }
        .tint(Palette.control)
        .card()
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Все способы записи")).font(.headline)
            ForEach([TxSource.applePay, .widget, .siri, .text, .scan, .importCSV, .recurring], id: \.self) { s in
                HStack(spacing: DS.s12) {
                    Image(systemName: s.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Palette.amber)
                        .frame(width: DS.iconS, height: DS.iconS).background(IconPlate(tint: Palette.amber))
                    Text(s.title)
                    Spacer()
                    let n = store.data.txns.filter { $0.source == s }.count
                    if n > 0 { Text("\(n)").font(.caption).foregroundStyle(Palette.muted) }
                }
            }
        }
        .card()
    }
}

// MARK: - Siri и Команды

struct SiriView: View {
    private let items: [(String, String, String)] = [
        ("plus.circle.fill", String(localized: "Добавить трату"), String(localized: "«Привет, Siri, добавь трату в Embera» — спросит сумму и категорию.")),
        ("text.bubble.fill", String(localized: "Запись фразой"), String(localized: "«Запиши фразой в Embera» → «кофе 4,50 и такси 12».")),
        ("chart.bar.fill", String(localized: "Сколько потрачено"), String(localized: "«Сколько я потратил в Embera» — сегодня и за месяц.")),
        ("chart.pie.fill", String(localized: "Сколько осталось"), String(localized: "«Сколько осталось в Embera» — остаток бюджета и сумма на день.")),
        ("folder.fill", String(localized: "Траты по категории"), String(localized: "Есть в «Командах»: удобно для своих сценариев и виджетов.")),
        ("doc.viewfinder", String(localized: "Скан чека"), String(localized: "«Скан чека в Embera» — сразу открывает камеру.")),
        ("apple.logo", "Wallet Import", String(localized: "Для автоматизации Apple Pay — см. «Автоимпорт».")),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s20) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    Image(systemName: "waveform").font(.system(.largeTitle, weight: .semibold)).foregroundStyle(Palette.magenta)
                    Text(String(localized: "Говорите — Embera запишет")).font(.system(.title2, design: .rounded).weight(.bold))
                    Text(String(localized: "Команды работают сразу, без настройки: с Siri, в приложении «Команды», на кнопке действия и через «Коснуться задней панели»."))
                        .font(.subheadline).foregroundStyle(Palette.muted)
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s14) {
                    ForEach(items.indices, id: \.self) { i in
                        HStack(alignment: .top, spacing: DS.s14) {
                            Image(systemName: items[i].0).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Palette.magenta)
                                .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: Palette.magenta))
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(items[i].1).font(.body.weight(.semibold))
                                Text(items[i].2).font(.subheadline).foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s10) {
                    Label(String(localized: "Кнопка действия"), systemImage: "button.horizontal.top.press.fill").font(.headline)
                    Text(String(localized: "Настройки → Кнопка действия → «Команда» → Embera → «Новая трата». Одно нажатие — и вы уже вводите сумму."))
                        .font(.subheadline).foregroundStyle(Palette.muted)
                }
                .card()

                ShortcutsLink()
                    .shortcutsLinkStyle(.darkOutline)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Siri и Команды"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
