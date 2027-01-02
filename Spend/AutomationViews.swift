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
                FlowHero()
                status(d, count: month.count)
                VStack(alignment: .leading, spacing: DS.s14) {
                    TileHeader(symbol: "timer", title: String(localized: "Настройка за 1 минуту"),
                               subtitle: String(localized: "Шаг \(step + 1) из \(steps.count)"), tint: Palette.cyan)
                    // Полоса прогресса по шагам.
                    GeometryReader { g in
                        Capsule().fill(Palette.ink.opacity(0.07))
                            .overlay(alignment: .leading) {
                                Capsule().fill(LinearGradient(colors: [Palette.cyan, Palette.accent], startPoint: .leading, endPoint: .trailing))
                                    .frame(width: g.size.width * CGFloat(step + 1) / CGFloat(steps.count))
                            }
                    }
                    .frame(height: 6)
                    .animation(.spring(duration: 0.45, bounce: 0.2), value: step)
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(steps.indices, id: \.self) { i in
                            Button { withAnimation(.spring(duration: 0.4, bounce: 0.2)) { step = i } } label: { stepRow(i) }.buttonStyle(.plain)
                        }
                    }
                    // Главное действие — открыть «Команды» во всю ширину; «Дальше» — круглая кнопка рядом.
                    HStack(spacing: DS.s10) {
                        Button { if let url = URL(string: "shortcuts://") { openURL(url) } } label: {
                            HStack(spacing: DS.s8) {
                                Image(systemName: "square.stack.3d.up.fill").font(.body.weight(.semibold))
                                Text(String(localized: "Открыть «Команды»")).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .font(.headline).foregroundStyle(.white)
                            .padding(.horizontal, DS.s16)
                            .frame(maxWidth: .infinity).frame(height: 52)
                            .background(Capsule().fill(LinearGradient(colors: [Palette.cyan, Palette.violet], startPoint: .leading, endPoint: .trailing)))
                            .shadow(color: Palette.cyan.opacity(0.35), radius: 12, y: 5)
                        }
                        .buttonStyle(PressStyle())
                        if step < steps.count - 1 {
                            Button { withAnimation(.spring(duration: 0.4, bounce: 0.2)) { step += 1 } } label: {
                                Image(systemName: "arrow.right").font(.headline).foregroundStyle(Palette.ink)
                                    .frame(width: 52, height: 52)
                                    .background(Circle().fill(Palette.ink.opacity(0.08)))
                                    .overlay(Circle().strokeBorder(Palette.ink.opacity(0.08)))
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel(String(localized: "Дальше"))
                            .transition(.scale.combined(with: .opacity))
                        }
                    }
                }
                .card()
                .sensoryFeedback(.selection, trigger: step)
                cards(d)
                extras(d)
                sources
                VStack(alignment: .leading, spacing: DS.s10) {
                    TileHeader(symbol: "lock.shield.fill", title: String(localized: "Почему так"), tint: Palette.income)
                    Text(String(localized: "Apple не даёт приложениям читать покупки напрямую. Автоматизация «Команд» — официальный способ: iOS сама передаёт в Embera сумму, место и карту в момент оплаты. Данные остаются на телефоне."))
                        .font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
                .card()
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.cyan)
        .navigationTitle(String(localized: "Автоимпорт"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func status(_ d: AppData, count: Int) -> some View {
        let on = lastImport != nil
        return HStack(spacing: DS.s14) {
            ZStack {
                if on {
                    Circle().stroke(Palette.income.opacity(0.5), lineWidth: 2)
                        .frame(width: 30, height: 30)
                        .modifier(PulseRing())
                }
                Circle().fill(on ? Palette.income : Palette.amber).frame(width: 12, height: 12)
                    .shadow(color: on ? Palette.income : Palette.amber, radius: 6)
            }
            .frame(width: 30, height: 30)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(on ? String(localized: "Работает") : String(localized: "Ещё не настроено")).font(.headline)
                Text(lastImport.map { String(localized: "Последняя покупка: \(DayFormat.relative($0)) · в этом месяце \(count)") } ?? String(localized: "Пока не пришло ни одной покупки"))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            if on {
                Text(verbatim: "\(count)").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.income)
            }
        }
        .card()
    }

    private func stepRow(_ i: Int) -> some View {
        let s = steps[i]
        let open = step == i
        let done = i < step
        let colors: [Color] = [Palette.blue, Palette.ink, Palette.violet, Palette.magenta, Palette.income]
        return HStack(alignment: .top, spacing: DS.s14) {
            VStack(spacing: 0) {
                ZStack {
                    Circle().fill(open ? Palette.ink : done ? Palette.income : Palette.ink.opacity(0.08))
                    if done {
                        Image(systemName: "checkmark").font(.system(.footnote, weight: .bold)).foregroundStyle(.white)
                            .transition(.scale.combined(with: .opacity))
                    } else {
                        Text(verbatim: "\(i + 1)").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(open ? Palette.onInk : Palette.ink)
                    }
                }
                .frame(width: DS.iconS, height: DS.iconS)
                .shadow(color: open ? Palette.cyan.opacity(0.5) : .clear, radius: 8)
                if i < steps.count - 1 {
                    Rectangle().fill(done ? Palette.income.opacity(0.6) : Palette.ink.opacity(0.1))
                        .frame(width: 2).frame(minHeight: 14).frame(maxHeight: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: DS.s6) {
                HStack {
                    Text(s.1).font(.body.weight(.medium)).foregroundStyle(done ? Palette.muted : Palette.ink)
                    Spacer()
                    Image(systemName: s.0).font(.subheadline.weight(.semibold))
                        .foregroundStyle(open ? colors[i] : Palette.faint)
                        .symbolEffect(.bounce, value: open)
                }
                if open {
                    Text(s.2).font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                        .padding(DS.s12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(colors[i].opacity(0.1)))
                        .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
            .padding(.bottom, DS.s14)
        }
        .contentShape(Rectangle())
    }

    private func cards(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            TileHeader(symbol: "creditcard.fill", title: String(localized: "Карты и счета"),
                       subtitle: String(localized: "Укажите, как карта называется в Wallet, — покупки попадут на нужный счёт. Без этого — на основной счёт."), tint: Palette.blue)
            ForEach(d.visibleAccounts.filter { $0.kind == .card || $0.kind == .bank }) { a in
                HStack(spacing: DS.s12) {
                    Image(systemName: a.kind.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(Color(hex: a.colorHex))
                        .frame(width: DS.iconS, height: DS.iconS)
                        .background(Circle().fill(Color(hex: a.colorHex).opacity(0.16)))
                    Text(a.name).font(.body.weight(.medium))
                    Spacer()
                    Text(a.walletCardName.isEmpty ? String(localized: "не связана") : "«\(a.walletCardName)»")
                        .font(.caption.weight(.semibold)).foregroundStyle(a.walletCardName.isEmpty ? Palette.amber : Palette.income)
                        .padding(.horizontal, DS.s10).padding(.vertical, DS.s4)
                        .background(Capsule().fill((a.walletCardName.isEmpty ? Palette.amber : Palette.income).opacity(0.12)))
                }
            }
            HStack(spacing: DS.s8) {
                NavigationLink(value: HubPage.accounts) {
                    Label(String(localized: "Настроить счета"), systemImage: "building.columns").font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                        .padding(.horizontal, DS.s12).padding(.vertical, DS.s8).background(Capsule().fill(Palette.ink.opacity(0.08)))
                }
                NavigationLink(value: HubPage.rules) {
                    Label(String(localized: "Правила категорий (\(d.rules.count))"), systemImage: "wand.and.stars").font(.footnote.weight(.semibold)).foregroundStyle(Palette.ink)
                        .padding(.horizontal, DS.s12).padding(.vertical, DS.s8).background(Capsule().fill(Palette.ink.opacity(0.08)))
                }
            }
        }
        .card()
    }

    private func extras(_ d: AppData) -> some View {
        let s = d.settings
        return VStack(alignment: .leading, spacing: DS.s10) {
            TileHeader(symbol: "tray.and.arrow.down.fill", title: String(localized: "Ещё получает"), tint: Palette.violet)
            Toggle(String(localized: "Продавец в заметке"), isOn: Binding(get: { s.walletMerchantNote }, set: { v in store.updateSettings { $0.walletMerchantNote = v } }))
            Toggle(String(localized: "Карта как тег"), isOn: Binding(get: { s.walletCardTag }, set: { v in store.updateSettings { $0.walletCardTag = v } }))
            Label {
                Text(String(localized: "Метка на карте: добавьте перед Embera действие «Получить текущую геопозицию» (точность — до ста метров) и передайте широту и долготу в поля «Широта» и «Долгота»."))
            } icon: { Image(systemName: "mappin.and.ellipse").foregroundStyle(Palette.coral) }
                .font(.caption).foregroundStyle(Palette.muted)
                .padding(DS.s12)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
        }
        .tint(Palette.income)
        .card()
    }

    private var sources: some View {
        let list: [(TxSource, Color)] = [(.applePay, Palette.ink), (.widget, Palette.blue), (.siri, Palette.magenta), (.text, Palette.violet), (.scan, Palette.cyan), (.importCSV, Palette.amber), (.recurring, Palette.income)]
        let counts = list.map { p in store.data.txns.filter { $0.source == p.0 }.count }
        let total = max(1, counts.reduce(0, +))
        return VStack(alignment: .leading, spacing: DS.s12) {
            TileHeader(symbol: "square.grid.3x3.fill", title: String(localized: "Все способы записи"), tint: Palette.amber)
            ForEach(list.indices, id: \.self) { i in
                let s = list[i].0
                let c = list[i].1
                HStack(spacing: DS.s12) {
                    Image(systemName: s.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(c == Palette.ink ? Palette.onInk : .white)
                        .frame(width: DS.iconS, height: DS.iconS)
                        .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(c))
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(s.title).font(.body.weight(.medium))
                        if counts[i] > 0 {
                            GeometryReader { g in
                                Capsule().fill(c.opacity(0.8)).frame(width: max(6, g.size.width * CGFloat(counts[i]) / CGFloat(total)))
                            }
                            .frame(height: 4)
                        }
                    }
                    Spacer()
                    if counts[i] > 0 { Text(verbatim: "\(counts[i])").font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted) }
                }
            }
        }
        .card()
    }
}

/// Шапка автоимпорта: оплата «летит» от Apple Pay через «Команды» в Embera, узлы вспыхивают по очереди.
private struct FlowHero: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { tl in
            let t = reduceMotion ? 1.0 : tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3) / 3
            GeometryReader { g in
                let w = g.size.width
                let xs = [w / 6, w / 2, w * 5 / 6]
                ZStack {
                    // Пунктирная дорожка.
                    Path { p in p.move(to: CGPoint(x: xs[0], y: 40)); p.addLine(to: CGPoint(x: xs[2], y: 40)) }
                        .stroke(Palette.ink.opacity(0.15), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 7]))
                    // Огонёк-покупка.
                    let x: CGFloat = xs[0] + (xs[2] - xs[0]) * CGFloat(min(1, t / 0.8))
                    Capsule().fill(LinearGradient(colors: [Palette.cyan.opacity(0), Palette.cyan], startPoint: .leading, endPoint: .trailing))
                        .frame(width: 46, height: 4)
                        .position(x: x - 20, y: 40)
                        .opacity(t < 0.8 ? 1 : 0)
                    Circle().fill(Color.white).frame(width: 8, height: 8)
                        .shadow(color: Palette.cyan, radius: 8)
                        .position(x: x, y: 40)
                        .opacity(t < 0.8 ? 1 : 0)
                    node("apple.logo", "Apple Pay", .white, glow: t < 0.12).position(x: xs[0], y: 52)
                    node("square.stack.3d.up.fill", String(localized: "Команды"), Palette.magenta, glow: abs(t - 0.4) < 0.08).position(x: xs[1], y: 52)
                    node("circle.dashed.inset.filled", "Embera", Palette.accent, glow: t > 0.78).position(x: xs[2], y: 52)
                }
            }
            .frame(height: 112)
        }
        .padding(.vertical, DS.s14)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
                .fill(LinearGradient(colors: [Palette.cyan.opacity(0.2), Palette.accent.opacity(0.08)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(Palette.cyan.opacity(0.2)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "Apple Pay → " + String(localized: "Команды") + " → Embera"))
    }

    private func node(_ symbol: String, _ title: String, _ tint: Color, glow: Bool) -> some View {
        VStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.system(.title2, weight: .semibold)).foregroundStyle(tint == .white ? .black : tint)
                .frame(width: 64, height: 64)
                .background(Circle().fill(tint == .white ? Color.white : tint.opacity(0.18)))
                .overlay(Circle().strokeBorder(tint.opacity(glow ? 0.9 : 0), lineWidth: 2).padding(-4))
                .scaleEffect(glow ? 1.08 : 1)
                .shadow(color: tint.opacity(glow ? 0.6 : 0), radius: 14)
                .animation(.spring(duration: 0.3, bounce: 0.4), value: glow)
            Text(title).font(.caption.weight(.semibold))
        }
    }
}

/// Расходящееся кольцо — «живой» индикатор.
struct PulseRing: ViewModifier {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .scaleEffect(on ? 1.6 : 0.6)
            .opacity(on ? 0 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { on = true }
            }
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
        ("apple.logo", String(localized: "Импорт из Wallet"), String(localized: "Для автоматизации Apple Pay — см. «Автоимпорт».")),
    ]

    private let colors: [Color] = [Palette.accent, Palette.violet, Palette.blue, Palette.income, Palette.amber, Palette.cyan, Palette.magenta]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s20) {
                SiriDemo()

                VStack(alignment: .leading, spacing: DS.s14) {
                    TileHeader(symbol: "quote.bubble.fill", title: String(localized: "Что можно сказать"), tint: Palette.magenta)
                    // Ровный список: значок, название и фраза под ним — без пёстрых пузырей.
                    VStack(spacing: 0) {
                        ForEach(items.indices, id: \.self) { i in
                            if i > 0 { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 54) }
                            HStack(alignment: .top, spacing: DS.s14) {
                                CategoryIcon(symbol: items[i].0, color: colors[i], size: 40)
                                VStack(alignment: .leading, spacing: DS.s4) {
                                    Text(items[i].1).font(.body.weight(.semibold))
                                    Text(items[i].2).font(.subheadline).foregroundStyle(Palette.muted)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, DS.s12)
                        }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s12) {
                    TileHeader(symbol: "button.horizontal.top.press.fill", title: String(localized: "Кнопка действия"), tint: Palette.amber)
                    ActionButtonDemo()
                    Text(String(localized: "Настройки → Кнопка действия → «Команда» → Embera → «Новая трата». Одно нажатие — и вы уже вводите сумму."))
                        .font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
                .card()

                ShortcutsLink()
                    .shortcutsLinkStyle(.automaticOutline)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.magenta)
        .navigationTitle(String(localized: "Siri и Команды"))
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// Живая демонстрация Siri: фраза печатается, волна «слушает», затем появляется записанная трата.
private struct SiriDemo: View {
    @State private var shown = ""
    @State private var recorded = false
    @State private var listening = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var phrases: [(String, String, String, String)] {
        [(String(localized: "Привет, Siri, добавь трату в Embera"), "cup.and.saucer.fill", String(localized: "Кофе"), "4,50"),
         (String(localized: "Запиши фразой: такси 12 и обед 18"), "car.fill", String(localized: "Такси"), "12"),
         (String(localized: "Сколько осталось в Embera?"), "chart.pie.fill", String(localized: "Можно в день"), "42")]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s14) {
            HStack(spacing: DS.s12) {
                Waveform(active: listening).frame(width: 64, height: 36)
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(String(localized: "Говорите — Embera запишет")).font(.system(.title3, design: .rounded).weight(.bold))
                    Text(String(localized: "Без настройки")).font(.caption.weight(.semibold)).foregroundStyle(Palette.magenta)
                }
            }
            // Пузырь с фразой.
            // Значок стоит на одной линии с первой строкой фразы: под текст зарезервированы две строки.
            HStack(alignment: .firstTextBaseline, spacing: DS.s8) {
                Image(systemName: "mic.fill").font(.footnote.weight(.bold)).foregroundStyle(Palette.magenta)
                Text(verbatim: shown.isEmpty ? " " : shown).font(.subheadline.weight(.medium))
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentTransition(.interpolate)
            }
            .padding(.horizontal, DS.s14).padding(.vertical, DS.s12)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.ink.opacity(0.07)))
            // Ответ. Место под него занято всегда — карточка не прыгает, пока фраза печатается.
            if let p = current {
                // Пока фраза звучит — «Слушаю…», затем готовая запись. Пустого окна больше нет.
                ZStack {
                    HStack(spacing: DS.s10) {
                        Image(systemName: "waveform").font(.system(.subheadline, weight: .bold)).foregroundStyle(Palette.magenta)
                            .symbolEffect(.variableColor.iterative, isActive: listening && !reduceMotion)
                            .frame(width: 34, height: 34).background(Circle().fill(Palette.magenta.opacity(0.15)))
                        Text(String(localized: "Слушаю…")).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                        Spacer()
                    }
                    .opacity(recorded ? 0 : 1)
                    HStack(spacing: DS.s10) {
                        Image(systemName: p.1).font(.system(.subheadline, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 34, height: 34).background(Circle().fill(Palette.magenta))
                        Text(p.2).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(verbatim: p.3).font(.system(.headline, design: .rounded).weight(.bold)).monospacedDigit()
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.income)
                    }
                    .opacity(recorded ? 1 : 0)
                    .offset(y: recorded ? 0 : 8)
                }
                .padding(DS.s12)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.magenta.opacity(0.10)))
            }
            Text(String(localized: "Команды работают сразу, без настройки: с Siri, в приложении «Команды», на кнопке действия и через «Коснуться задней панели»."))
                .font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
        }
        .padding(DS.s16)
        .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
            .fill(SurfaceGradient(colors: [Palette.magenta.opacity(0.2), Palette.violet.opacity(0.1)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(Palette.magenta.opacity(0.2)))
        .animation(.spring(duration: 0.45, bounce: 0.25), value: recorded)
        .task { await loop() }
    }

    @State private var index = 0
    private var current: (String, String, String, String)? { phrases.indices.contains(index) ? phrases[index] : nil }

    private func loop() async {
        if reduceMotion { shown = phrases[0].0; recorded = true; return }
        while !Task.isCancelled {
            for i in phrases.indices {
                index = i; recorded = false; shown = ""; listening = true
                for ch in phrases[i].0 {
                    shown.append(ch)
                    try? await Task.sleep(for: .milliseconds(38))
                }
                listening = false
                try? await Task.sleep(for: .milliseconds(350))
                recorded = true
                try? await Task.sleep(for: .seconds(2.2))
                if Task.isCancelled { return }
            }
        }
    }
}

/// Столбики голосовой волны.
private struct Waveform: View {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            HStack(spacing: 3) {
                ForEach(0..<9, id: \.self) { i in
                    let h = active ? 0.3 + 0.7 * abs(sin(t * 6 + Double(i) * 0.7)) : 0.25 + 0.1 * Double(i % 3)
                    Capsule().fill(LinearGradient(colors: [Palette.magenta, Palette.violet], startPoint: .top, endPoint: .bottom))
                        .frame(width: 4).frame(maxHeight: .infinity).scaleEffect(y: h)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Кнопка действия: бок телефона, кнопка нажимается — открывается ввод суммы.
private struct ActionButtonDemo: View {
    @State private var pressed = false
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: DS.s16) {
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.ink.opacity(0.08))
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Palette.ink.opacity(0.2), lineWidth: 2))
                    .frame(width: 62, height: 110)
                Capsule().fill(Palette.amber)
                    .frame(width: 5, height: 18)
                    .offset(x: pressed ? -1 : -4, y: 22)
                    .shadow(color: Palette.amber.opacity(0.8), radius: pressed ? 8 : 0)
                if opened {
                    VStack(spacing: 4) {
                        Text(verbatim: "0").font(.system(.title3, design: .rounded).weight(.bold))
                        Capsule().fill(Palette.ink.opacity(0.2)).frame(width: 30, height: 4)
                        Capsule().fill(Palette.ink.opacity(0.12)).frame(width: 22, height: 4)
                    }
                    .frame(width: 62, height: 110)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
            }
            VStack(alignment: .leading, spacing: DS.s6) {
                stepChip("1", String(localized: "Нажать кнопку"), on: pressed || opened)
                stepChip("2", String(localized: "Ввести сумму"), on: opened)
            }
            Spacer(minLength: 0)
        }
        .animation(.spring(duration: 0.35, bounce: 0.3), value: pressed)
        .animation(.spring(duration: 0.45, bounce: 0.25), value: opened)
        .task {
            guard !reduceMotion else { opened = true; return }
            while !Task.isCancelled {
                pressed = false; opened = false
                try? await Task.sleep(for: .seconds(1))
                pressed = true
                try? await Task.sleep(for: .milliseconds(300))
                pressed = false; opened = true
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .accessibilityHidden(true)
    }

    private func stepChip(_ n: String, _ title: String, on: Bool) -> some View {
        HStack(spacing: DS.s8) {
            Text(verbatim: n).font(.caption.weight(.bold)).foregroundStyle(on ? Palette.onInk : Palette.ink)
                .frame(width: 22, height: 22).background(Circle().fill(on ? Palette.ink : Palette.ink.opacity(0.08)))
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(on ? Palette.ink : Palette.muted)
        }
    }
}

/// Строки списка выезжают по очереди при появлении экрана.
private struct AppearStagger: ViewModifier {
    let index: Int
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(on || reduceMotion ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : 14)
            .onAppear { withAnimation(DS.Motion.stagger(index)) { on = true } }
    }
}

private extension View {
    func appearStagger(_ i: Int) -> some View { modifier(AppearStagger(index: i)) }
}
