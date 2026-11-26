import SwiftUI
import AppIntents

// MARK: - Apple Pay автоимпорт

struct AutoImportView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.openURL) private var openURL
    @State private var step = 0

    private var lastImport: Date? { UserDefaults(suiteName: SharedStore.appGroup)?.object(forKey: "lastWalletImport") as? Date }

    private let steps: [(String, String, String)] = [
        ("apps.iphone", "Откройте «Команды»", "Вкладка «Автоматизация» → кнопка «+» → «Создать автоматизацию для себя»."),
        ("wallet.pass.fill", "Выберите «Wallet»", "Отметьте свои карты и «При касании». Включите «Запускать сразу» и выключите «Уведомлять»."),
        ("plus.square.on.square", "Добавьте действие Spend", "«Новая пустая автоматизация» → «Добавить действие» → найдите «Wallet Import» от Spend."),
        ("link", "Свяжите поля", "Нажмите «Сумма» → «Входные данные» → «Сумма». Так же: «Продавец» → «Продавец», «Карта» → «Карта»."),
        ("checkmark.seal.fill", "Готово", "Оплатите что-нибудь телефоном или часами — трата появится в Spend за секунду, с категорией по правилам."),
    ]

    var body: some View {
        let d = store.data
        let month = d.items(in: d.thisMonth).filter { $0.source == .applePay }
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                hero
                status(d, count: month.count)
                VStack(alignment: .leading, spacing: 14) {
                    Text("Настройка за 1 минуту").font(.headline)
                    ForEach(steps.indices, id: \.self) { i in
                        Button { withAnimation(.snappy) { step = i } } label: { stepRow(i) }.buttonStyle(.plain)
                    }
                    PrimaryButton(title: "Открыть «Команды»") {
                        if let url = URL(string: "shortcuts://") { openURL(url) }
                    }
                }
                .card()
                cards(d)
                sources
                VStack(alignment: .leading, spacing: 8) {
                    Label("Почему так", systemImage: "info.circle").font(.subheadline.weight(.semibold))
                    Text("Apple не даёт приложениям читать покупки напрямую. Автоматизация «Команд» — официальный способ: iOS сама передаёт в Spend сумму, место и карту в момент оплаты. Данные остаются на телефоне.")
                        .font(.caption).foregroundStyle(Palette.muted)
                }
                .card()
            }
            .padding(.horizontal, 16).padding(.bottom, 30)
        }
        .navigationTitle("Автоимпорт")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var hero: some View {
        HStack(spacing: 0) {
            node("apple.logo", "Apple Pay", .white)
            arrow
            node("square.stack.3d.up.fill", "Команды", Color(hex: 0xE879F9))
            arrow
            node("circle.dashed.inset.filled", "Spend", Palette.accent)
        }
        .padding(.vertical, 22)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x22D3EE).opacity(0.18), Palette.accent.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
    }

    private func node(_ symbol: String, _ title: String, _ tint: Color) -> some View {
        VStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 24, weight: .semibold)).foregroundStyle(tint == .white ? .black : tint)
                .frame(width: 58, height: 58)
                .background(Circle().fill(tint == .white ? Color.white : tint.opacity(0.16)))
            Text(title).font(.caption.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
    }

    private var arrow: some View {
        Image(systemName: "chevron.right.2").font(.footnote.weight(.bold)).foregroundStyle(Palette.muted).padding(.bottom, 20)
    }

    private func status(_ d: AppData, count: Int) -> some View {
        HStack(spacing: 14) {
            Circle().fill(lastImport == nil ? Palette.faint : Palette.accent).frame(width: 12, height: 12)
                .shadow(color: lastImport == nil ? .clear : Palette.accent, radius: 6)
            VStack(alignment: .leading, spacing: 2) {
                Text(lastImport == nil ? "Ещё не настроено" : "Работает").font(.headline)
                Text(lastImport.map { "Последняя покупка: \(DayFormat.relative($0)) · в этом месяце \(count)" } ?? "Пока не пришло ни одной покупки")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
        }
        .card()
    }

    private func stepRow(_ i: Int) -> some View {
        let s = steps[i]
        let open = step == i
        return HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle().fill(open ? Palette.accent : Color.white.opacity(0.08))
                Text("\(i + 1)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(open ? .black : .white)
            }
            .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(s.1).font(.body.weight(.semibold)).foregroundStyle(.white)
                    Spacer()
                    Image(systemName: s.0).foregroundStyle(open ? Palette.accent : Palette.faint)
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
        VStack(alignment: .leading, spacing: 12) {
            Text("Карты и счета").font(.headline)
            Text("Укажите, как карта называется в Wallet, — покупки попадут на нужный счёт. Без этого — на основной счёт.")
                .font(.caption).foregroundStyle(Palette.muted)
            ForEach(d.visibleAccounts.filter { $0.kind == .card || $0.kind == .bank }) { a in
                HStack {
                    Image(systemName: a.kind.symbol).foregroundStyle(Color(hex: a.colorHex))
                    Text(a.name)
                    Spacer()
                    Text(a.walletCardName.isEmpty ? "не связана" : "«\(a.walletCardName)»")
                        .font(.caption).foregroundStyle(a.walletCardName.isEmpty ? Palette.faint : Palette.accent)
                }
            }
            NavigationLink(value: HubPage.accounts) {
                Label("Настроить счета", systemImage: "building.columns").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
            }
            NavigationLink(value: HubPage.rules) {
                Label("Правила категорий (\(d.rules.count))", systemImage: "wand.and.stars").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent)
            }
        }
        .card()
    }

    private var sources: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Все способы записи").font(.headline)
            ForEach([TxSource.applePay, .widget, .siri, .text, .scan, .importCSV, .recurring], id: \.self) { s in
                HStack(spacing: 12) {
                    Image(systemName: s.symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(Palette.amber)
                        .frame(width: 32, height: 32).background(Circle().fill(Palette.amber.opacity(0.14)))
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
        ("plus.circle.fill", "Добавить трату", "«Привет, Siri, добавь трату в Spend» — спросит сумму и категорию."),
        ("text.bubble.fill", "Запись фразой", "«Запиши фразой в Spend» → «кофе 4,50 и такси 12»."),
        ("chart.bar.fill", "Сколько потрачено", "«Сколько я потратил в Spend» — сегодня и за месяц."),
        ("chart.pie.fill", "Сколько осталось", "«Сколько осталось в Spend» — остаток бюджета и сумма на день."),
        ("folder.fill", "Траты по категории", "Есть в «Командах»: удобно для своих сценариев и виджетов."),
        ("doc.viewfinder", "Скан чека", "«Скан чека в Spend» — сразу открывает камеру."),
        ("apple.logo", "Wallet Import", "Для автоматизации Apple Pay — см. «Автоимпорт»."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 12) {
                    Image(systemName: "waveform").font(.system(size: 34, weight: .semibold)).foregroundStyle(Color(hex: 0xE879F9))
                    Text("Говорите — Spend запишет").font(.system(.title2, design: .rounded).weight(.bold))
                    Text("Команды работают сразу, без настройки: с Siri, в приложении «Команды», на кнопке действия и через «Коснуться задней панели».")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                }
                .card()

                SiriTipView(intent: AddExpenseIntent())
                    .siriTipViewStyle(.dark)

                VStack(alignment: .leading, spacing: 14) {
                    ForEach(items.indices, id: \.self) { i in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: items[i].0).font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: 0xE879F9))
                                .frame(width: 34, height: 34).background(Circle().fill(Color(hex: 0xE879F9).opacity(0.14)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(items[i].1).font(.body.weight(.semibold))
                                Text(items[i].2).font(.subheadline).foregroundStyle(Palette.muted)
                            }
                        }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: 10) {
                    Label("Кнопка действия", systemImage: "button.horizontal.top.press.fill").font(.headline)
                    Text("Настройки → Кнопка действия → «Команда» → Spend → «Новая трата». Одно нажатие — и вы уже вводите сумму.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                }
                .card()

                ShortcutsLink()
                    .shortcutsLinkStyle(.darkOutline)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16).padding(.bottom, 30)
        }
        .navigationTitle("Siri и Команды")
        .navigationBarTitleDisplayMode(.inline)
    }
}
