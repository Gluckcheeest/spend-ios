import SwiftUI
import PhotosUI

/// Экран ввода: калькулятор с клавишей «Категория», лента опций и свайп для подтверждения.
struct EntrySheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let config: EntryConfig

    @State private var kind: TxKind = .expense
    @State private var expr = ""
    @State private var currency = ""
    @State private var accountID: UUID?
    @State private var toAccountID: UUID?
    @State private var categoryID: String?
    @State private var note = ""
    @State private var merchant = ""
    @State private var tags: [String] = []
    /// nil — по настройке семьи; true/false — выбор пользователя.
    @State private var shared: Bool?
    @State private var tripID: UUID?
    @State private var tripTouched = false
    /// Для кого трата на питомцев; пусто — «Общее».
    @State private var petIDs: [UUID] = []
    @State private var petsTouched = false
    @State private var date = Date()
    /// Сумма зачисления при переводе между валютами; nil — по курсу.
    @State private var toAmount: Double?
    @State private var editingToAmount = false
    @State private var toAmountText = ""

    @State private var sheet: SubSheet?
    @State private var repeatEvery: RepeatInterval?
    @State private var photo: String?
    /// Скидка по карте лояльности: из чека или как было в трате.
    @State private var discount: Double?
    /// Позиции чека с фото — уйдут в «Цены товаров» при сохранении.
    @State private var receiptItems: [(name: String, price: Double)] = []
    @State private var photoPick: PhotosPickerItem?
    @State private var excluded = false
    @State private var split: [SplitShare] = []
    @State private var splitMine = false
    @State private var splitPayer: String?
    @State private var keyTick = 0
    @State private var errorTick = 0
    @State private var saved = false
    @State private var savedCard: SuccessBurst.Card?
    @State private var ready = false

    private enum SubSheet: String, Identifiable {
        case category, toAccount, note, tags, date, split, debt, newPet
        var id: String { rawValue }
    }

    private var value: Double { Calc.evaluate(expr) }
    private var isEditing: Bool { config.existing != nil }
    private var tint: Color {
        switch kind {
        // Свет экрана — цвета выбранной категории: выбрали «Кофе» — экран теплеет, «Такси» — синеет.
        case .expense: return store.data.category(categoryID).map { Color(hex: $0.colorHex) } ?? Palette.indigo
        case .income: return Palette.income
        case .transfer: return Palette.blue
        }
    }

    private var canSave: Bool {
        guard value > 0 else { return false }
        if kind == .transfer { return accountID != nil && toAccountID != nil && accountID != toAccountID }
        return true
    }

    var body: some View { entryBody }

    @ViewBuilder private var entryBody: some View {
        let d = store.data
        ZStack {
            Palette.bg.ignoresSafeArea()
            SheetGlow(tint: tint)
                .animation(.easeInOut(duration: 0.5), value: kind)
                .animation(.easeInOut(duration: 0.6), value: categoryID)

            VStack(spacing: DS.s14) {
                topBar
                Spacer(minLength: 0)
                amountDisplay(d)
                    // Сумма лежит на мягком пятне света цвета категории — «уголёк» под цифрами.
                    .background {
                        Ellipse().fill(RadialGradient(colors: [tint.opacity(0.28), tint.opacity(0.06), .clear], center: .center, startRadius: 4, endRadius: 170))
                            .frame(width: 340, height: 180)
                            .blur(radius: 10)
                            .animation(.easeInOut(duration: 0.6), value: categoryID)
                            .allowsHitTesting(false)
                    }
                accountPicker(d)
                optionsStrip(d)
                if kind == .transfer {
                    categoryKey(d)
                } else {
                    let recent = d.recentCategories(kind, limit: 10)
                    CategoryDial(categories: recent + d.topCategories(kind).filter { c in !recent.contains { $0.id == c.id } },
                                 selection: $categoryID) { sheet = .category }
                }
                if kind == .expense, d.isPetCategory(categoryID) {
                    PetPickerRow(selection: Binding(get: { petIDs }, set: { petIDs = $0; petsTouched = true })) { sheet = .newPet }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
                keypad(d)
                if store.settings.quickAdd || isEditing {
                    Button { save() } label: {
                        Text(isEditing ? String(localized: "Сохранить изменения") : String(localized: "Записать"))
                            .font(.headline).foregroundStyle(Palette.onControl)
                            .frame(maxWidth: .infinity).frame(height: 60)
                            .background(Capsule().fill(Palette.control.opacity(canSave ? 1 : 0.35)))
                    }
                    .disabled(!canSave)
                } else {
                    SwipeToConfirm(title: isEditing ? String(localized: "Сдвиньте, чтобы сохранить") : String(localized: "Сдвиньте, чтобы записать"),
                                   tint: Palette.control, enabled: canSave) { save() }
                        .id(canSave)
                }
                if !isEditing && !store.settings.entryBottom.isEmpty { bottomBar }
            }
            .padding(.horizontal, DS.s20)
            .padding(.bottom, DS.s8)

            if saved {
                SuccessBurst(tint: tint, card: savedCard).transition(.opacity)
            }
        }
        .animation(DS.Motion.move, value: kind == .expense && d.isPetCategory(categoryID))
        .onChange(of: categoryID) { _, new in
            // Трата на питомцев: подставляем, для кого была прошлая — ввод быстрее.
            if !isEditing, !petsTouched, store.data.isPetCategory(new) {
                let active = Set(store.data.activePets.map(\.id))
                petIDs = (store.settings.lastPetIDs ?? []).filter { active.contains($0) }
            }
            guard !isEditing, let extra = store.data.category(new)?.defaultTags else { return }
            for t in extra where !tags.contains(t) { tags.append(t) }
        }
        .sheet(item: $sheet) { s in
            subSheet(s)
                .environment(store)
                
                .themedSheet(Palette.indigo)
        }
        .haptic(.impact(weight: .light, intensity: 0.6), trigger: keyTick)
        .haptic(.error, trigger: errorTick)
        .onAppear(perform: setup)
    }

    // MARK: Начальные значения

    private func setup() {
        guard !ready else { return }
        ready = true
        // `-tags-demo` открывает ввод тегов с двумя плашками — для снимков.
        if DebugFlags.args.contains("-tags-demo") {
            tags = ["друзья", "ужин"]
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { sheet = .tags }
        }
        // `-split-demo` открывает раздел счёта с двумя участниками — для снимков.
        if DebugFlags.args.contains("-split-demo") {
            split = [SplitShare(name: "Maria", amount: 28), SplitShare(name: "Max", amount: 28)]
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { sheet = .split }
        }
        let d = store.data
        if let t = config.existing {
            kind = t.kind
            expr = Calc.string(t.amount)
            currency = t.currency
            accountID = t.accountID
            toAccountID = t.toAccountID
            toAmount = t.toAmount
            shared = t.shared
            categoryID = t.categoryID
            note = t.note
            merchant = t.merchant
            tags = t.tags
            date = t.date
            photo = t.photo
            discount = t.loyaltySaved
            excluded = t.excluded == true
            petIDs = t.petIDs ?? []
        } else {
            kind = config.kind
            if let a = config.amount { expr = Calc.string(a) }
            accountID = config.accountID ?? d.defaultAccount?.id
            currency = config.currency ?? d.account(accountID)?.currency ?? d.base
            categoryID = config.categoryID
            note = config.note
            merchant = config.merchant
            discount = config.loyaltySaved
            date = config.date ?? Date()
            if kind == .transfer { toAccountID = config.toAccountID ?? d.visibleAccounts.first { $0.id != accountID }?.id }
            if categoryID == nil, !merchant.isEmpty {
                categoryID = d.rule(for: merchant)?.categoryID ?? d.matchCategory(merchant)?.id
            }
            if d.isPetCategory(categoryID) {
                let active = Set(d.activePets.map(\.id))
                petIDs = (d.settings.lastPetIDs ?? []).filter { active.contains($0) }
            }
        }
    }

    // MARK: Верх

    private var topBar: some View {
        HStack {
            GlassButton(symbol: "xmark", size: 44) { dismiss() }
            Spacer()
            if isEditing {
                // Правка: сразу видно, что меняется существующая запись, а не создаётся новая.
                VStack(spacing: 2) {
                    Text(String(localized: "Изменение операции")).font(.headline).foregroundStyle(Palette.ink)
                    if let t = config.existing {
                        Text(DayFormat.full(t.date)).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                    }
                }
            } else {
                // Вид операции — сразу в шапке: одно касание вместо меню.
                Segments(selection: Binding(get: { kind }, set: { setKind($0) }),
                         items: TxKind.allCases.map { ($0, $0.title) }, height: 40)
                    .frame(maxWidth: 250)
            }
            Spacer()
            Menu {
                if value > 0 {
                    Button { saveTemplate() } label: { Label(String(localized: "Сохранить как шаблон"), systemImage: "bookmark") }
                }
                if !store.data.templates.isEmpty {
                    Section(String(localized: "Шаблоны")) {
                        ForEach(store.data.templates) { tpl in
                            Button { apply(tpl) } label: { Label("\(tpl.name) · \(Money.short(tpl.amount, tpl.currency))", systemImage: store.data.category(tpl.categoryID)?.symbol ?? "bookmark") }
                        }
                    }
                }
                Button { sheet = .date } label: { Label(String(localized: "Дата и время"), systemImage: "calendar") }
            } label: {
                // Такое же стекло и размер, как у крестика слева.
                Image(systemName: "ellipsis")
                    .font(.system(size: 44 * 0.38, weight: .semibold))
                    .foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .glass(Circle())
        }
        .padding(.top, DS.s14)
    }

    // MARK: Сумма

    /// Целая часть в полный цвет, копейки приглушены — как во всех суммах приложения.
    private func amountText(_ shown: String, color: Color) -> Text {
        guard let r = shown.range(of: AppLocale.decimalSeparator) else { return Text(shown).foregroundStyle(color) }
        return Text(shown[..<r.lowerBound]).foregroundStyle(color) + Text(shown[r.lowerBound...]).foregroundStyle(color.opacity(0.45))
    }

    /// Свои валюты сверху, остальные — в подменю «Все валюты».
    @ViewBuilder private func currencyMenu(_ d: AppData) -> some View {
        let mine = (DefaultData.currencies + [d.base] + d.accounts.map(\.currency) + d.settings.favoriteCurrencies).uniqued()
        ForEach(mine, id: \.self) { c in
            Button("\(Currencies.flag(c)) \(c) — \(Currencies.name(c))") { currency = c }
        }
        Menu(String(localized: "Все валюты")) {
            ForEach(Currencies.all.filter { !mine.contains($0) }, id: \.self) { c in
                Button("\(Currencies.flag(c)) \(c) — \(Currencies.name(c))") { currency = c }
            }
        }
    }

    private func amountDisplay(_ d: AppData) -> some View {
        VStack(spacing: DS.s6) {
            if Calc.hasOperator(expr) {
                Text(Calc.pretty(expr))
                    .font(.system(.title3, design: .rounded).weight(.medium))
                    .foregroundStyle(Palette.muted)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
            HStack(alignment: .firstTextBaseline, spacing: DS.s6) {
                if Money.symbolFirst(currency) {
                    // Нажатие на знак валюты — сразу выбор валюты.
                    Menu { currencyMenu(d) } label: {
                        Text(Money.symbol(currency))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .foregroundStyle(Palette.muted)
                    }
                    .accessibilityLabel(String(localized: "Валюта"))
                }
                amountText(Calc.hasOperator(expr) ? Calc.pretty(Calc.string(value)) : (expr.isEmpty ? "0" : Calc.pretty(expr)),
                           color: expr.isEmpty ? Palette.faint : kind == .income ? Palette.income : Palette.ink)
                    .font(.system(size: DS.fixed(76), weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: expr)
                if !Money.symbolFirst(currency) {
                    // Нажатие на знак валюты — сразу выбор валюты.
                    Menu { currencyMenu(d) } label: {
                        Text(Money.symbol(currency))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .foregroundStyle(Palette.muted)
                    }
                    .accessibilityLabel(String(localized: "Валюта"))
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.4)
            .modifier(Shake(animatableData: CGFloat(errorTick)))
            if kind == .expense, !isEditing, value > 0, let b = d.budget {
                let left = b - d.spent(in: d.budgetSpan) - d.convert(value, from: currency, to: d.base)
                HStack(spacing: DS.s8) {
                    ZStack {
                        Circle().stroke(Palette.ink.opacity(0.12), lineWidth: 3)
                        Circle().trim(from: 0, to: max(0, min(1, left / b)))
                            .stroke(left >= 0 ? Palette.accent : Palette.coral, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: DS.iconXS, height: DS.iconXS)
                    .accessibilityHidden(true)
                    Text(left >= 0 ? String(localized: "В бюджете останется \(Money.format(left, d.base))")
                         : String(localized: "Превысит бюджет на \(Money.format(-left, d.base))"))
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(left >= 0 ? Palette.muted : Palette.coral)
                        .contentTransition(.numericText())
                }
                .animation(.snappy(duration: 0.2), value: expr)
            }
            // Цена в часах работы: трата становится ощутимой, пока её ещё можно передумать.
            if kind == .expense, value > 0, let h = d.workHours(value, currency) {
                Label(h, systemImage: "clock.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
                    .padding(.horizontal, DS.s10).padding(.vertical, DS.s4)
                    .background(Capsule().fill(Palette.amber.opacity(0.12)))
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: expr)
            }
            if kind == .transfer, !isEditing, let to = d.account(toAccountID), value > 0 {
                let got = to.currency == currency ? value : (toAmount ?? d.convert(value, from: currency, to: to.currency))
                Text(String(localized: "На «\(to.name)» станет \(Money.format(d.balance(of: to) + got, to.currency))"))
                    .font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
                    .lineLimit(1).minimumScaleFactor(0.7).contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: expr)
            }
            if kind == .transfer, let to = d.account(toAccountID), to.currency != currency, value > 0 {
                let received = toAmount ?? d.convert(value, from: currency, to: to.currency)
                Button {
                    toAmountText = Calc.string(received).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator)
                    editingToAmount = true
                } label: {
                    HStack(spacing: DS.s6) {
                        Image(systemName: "arrow.right")
                        Text(Money.format(received, to.currency))
                        Text(toAmount == nil ? String(localized: "по курсу") : String(localized: "вручную"))
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                            .background(Capsule().fill(Palette.ink.opacity(0.08)))
                        Image(systemName: "pencil").font(.caption)
                    }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.blue)
                }
                .buttonStyle(.plain)
                .accessibilityHint(String(localized: "Изменить сумму зачисления"))
            } else if currency != d.base, value > 0 {
                Text("≈ " + Money.format(d.convert(value, from: currency, to: d.base), d.base))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .alert(String(localized: "Сколько пришло"), isPresented: $editingToAmount) {
            TextField(String(localized: "Сумма"), text: $toAmountText).keyboardType(.decimalPad)
            Button(String(localized: "По курсу")) { toAmount = nil }
            Button(String(localized: "Готово")) {
                toAmount = Double(toAmountText.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: " ", with: ""))
            }
        } message: {
            Text(String(localized: "Банк мог списать комиссию или дать свой курс — укажите точную сумму зачисления."))
        }
    }

    // MARK: Счёт

    private func accountPicker(_ d: AppData) -> some View {
        Menu {
            ForEach(d.visibleAccounts) { a in
                Button {
                    accountID = a.id
                    if !isEditing { currency = a.currency }
                    if toAccountID == a.id { toAccountID = d.visibleAccounts.first { $0.id != a.id }?.id }
                } label: {
                    Label("\(a.name) · \(Money.format(d.balance(of: a), a.currency))", systemImage: a.kind.symbol)
                }
            }
        } label: {
            let a = d.account(accountID)
            HStack(spacing: DS.s10) {
                Image(systemName: a?.kind.symbol ?? "creditcard")
                    .font(.system(.subheadline, weight: .semibold))
                    .foregroundStyle(Color(hex: a?.colorHex ?? 0x94A3B8))
                    .frame(width: DS.iconS, height: DS.iconS)
                    .background(Circle().fill(Palette.ink.opacity(0.08)))
                Text(kind == .transfer ? String(localized: "Откуда: \(a?.name ?? String(localized: "Счёт"))") : (a?.name ?? String(localized: "Без счёта")))
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(Palette.ink)
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
            }
            .padding(.leading, DS.s6).padding(.trailing, DS.s16)
            .frame(height: 44)
            .background(Capsule().fill(Palette.ink.opacity(0.07)))
        }
    }

    // MARK: Лента опций

    private func optionsStrip(_ d: AppData) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s8) {
                // Вид операции выбирается в шапке; здесь остаётся только долг.
                if !isEditing {
                    Button { sheet = .debt } label: {
                        Chip(title: String(localized: "Долг"), symbol: "arrow.left.arrow.right.circle")
                    }
                    .buttonStyle(PressStyle())
                }

                Menu { currencyMenu(d) } label: {
                    Chip(title: currency, symbol: "dollarsign.circle")
                }

                ForEach(EntryChips.ordered(store.settings), id: \.self) { id in optionChip(id, d) }
                if kind == .expense, let v = discount {
                    // Скидка из чека: видно сразу, нажатие убирает.
                    Button { withAnimation(.snappy) { discount = nil } } label: {
                        Chip(title: String(localized: "Скидка \(Money.format(v, currency))"), symbol: "xmark.circle.fill", active: true, tint: Palette.income)
                    }
                    .accessibilityHint(Text(String(localized: "Убрать скидку")))
                }
            }
            // Лента доходит до краёв экрана, а не обрывается у отступа: в начале и в конце — тот же отступ, что у экрана.
            .padding(.horizontal, DS.s20)
        }
        .padding(.horizontal, -DS.s20)
        .scrollIndicators(.hidden)
        .buttonStyle(PressStyle())
        .onChange(of: photoPick) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                    photo = ReceiptPhotos.save(ui)
                    // В чеке может быть скидка по карте магазина — подставим сами.
                    if discount == nil {
                        let r = await Task.detached(priority: .utility) { ReceiptParser.parse(OCR.recognize(ui)) }.value
                        if let v = r.discount { withAnimation(.snappy) { discount = v } }
                        receiptItems = r.items.map { ($0.name, $0.amount) }
                        if merchant.isEmpty, let m = r.merchant { merchant = m }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func optionChip(_ id: String, _ d: AppData) -> some View {
        switch id {
        case "note":
            Button { sheet = .note } label: {
                Chip(title: noteTitle, symbol: "text.alignleft", active: !note.isEmpty || !merchant.isEmpty, tint: Palette.ink.opacity(0.85))
            }
        case "tags":
            if show("tags") {
            Button { sheet = .tags } label: {
                Chip(title: tags.isEmpty ? String(localized: "Теги") : tags.map { "#\($0)" }.joined(separator: " "), symbol: "tag", active: !tags.isEmpty, tint: Palette.blue)
            }
            }
        case "family":
            if d.family.enabled && kind != .transfer {
                let on = shared ?? d.family.shareByDefault
                Button { shared = !on } label: {
                    Chip(title: String(localized: "В семью"), symbol: on ? "person.2.fill" : "person.2", active: on, tint: Palette.violet)
                }
            }
        case "trip":
            if !d.trips.isEmpty && kind != .transfer {
                let current = tripTouched ? tripID : (config.existing?.tripID ?? d.activeTrip?.id)
                Menu {
                    Button(String(localized: "Без поездки")) { tripID = nil; tripTouched = true }
                    ForEach(d.trips.sorted { $0.start > $1.start }) { trip in
                        Button(trip.emoji + " " + trip.name) { tripID = trip.id; tripTouched = true }
                    }
                } label: {
                    Chip(title: d.trip(current).map { $0.emoji + " " + $0.name } ?? String(localized: "Поездка"), symbol: "airplane", active: current != nil, tint: Palette.sky)
                }
            }
        case "date":
            Button { sheet = .date } label: {
                Chip(title: DayFormat.chip(date) + (Cal.current.isDateInToday(date) ? "" : ", " + DayFormat.time(date)), symbol: "calendar",
                     active: !Cal.current.isDateInToday(date), tint: Palette.amber)
            }
        case "repeat":
            if kind != .transfer && !isEditing && show("repeat") {
                Menu {
                    Button(String(localized: "Не повторяется")) { repeatEvery = nil }
                    ForEach([RepeatInterval.daily, .weekly, .biweekly, .monthly, .bimonthly, .quarterly, .yearly]) { i in
                        Button(i.title) { repeatEvery = i }
                    }
                } label: {
                    Chip(title: repeatEvery?.title ?? String(localized: "Повтор"), symbol: "repeat", active: repeatEvery != nil, tint: Palette.violet)
                }
            }
        case "photo":
            if show("photo") {
                PhotosPicker(selection: $photoPick, matching: .images) {
                    Chip(title: photo == nil ? String(localized: "Фото") : String(localized: "Фото ✓"), symbol: "photo", active: photo != nil, tint: Palette.blue)
                }
            }
        case "split":
            if kind == .expense && !isEditing && show("split") {
                Button { sheet = .split } label: {
                    Chip(title: split.isEmpty ? String(localized: "Разделить") : String(localized: "Разделено · \(split.count + 1)"),
                         symbol: "person.2.wave.2", active: !split.isEmpty, tint: Palette.coral)
                }
            }
        case "exclude":
            if kind != .transfer && show("exclude") {
                Button { excluded.toggle() } label: {
                    Chip(title: String(localized: "Исключить"), symbol: excluded ? "minus.circle.fill" : "minus.circle", active: excluded, tint: Color.gray)
                }
                .accessibilityHint(String(localized: "Не учитывать в аналитике и бюджетах"))
            }
        default: EmptyView()
        }
    }

    /// Кнопки под клавиатурой: скан, голос, фраза, шаблоны.
    private var bottomBar: some View {
        HStack(spacing: DS.s24) {
            ForEach(store.settings.entryBottom, id: \.self) { id in
                switch id {
                case "templates":
                    Menu {
                        ForEach(store.data.templates) { tpl in
                            Button { apply(tpl) } label: { Label("\(tpl.name) · \(Money.short(tpl.amount, tpl.currency))", systemImage: "bookmark") }
                        }
                        if value > 0 { Button { saveTemplate() } label: { Label(String(localized: "Сохранить как шаблон"), systemImage: "plus") } }
                    } label: { bottomIcon("bookmark.fill", String(localized: "Шаблоны")) }
                default:
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { PendingRoute.set(id) }
                    } label: {
                        bottomIcon(id == "scan" ? "doc.viewfinder" : id == "voice" ? "mic.fill" : "text.bubble.fill",
                                   id == "scan" ? String(localized: "Скан") : id == "voice" ? String(localized: "Голос") : String(localized: "Фразой"))
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .padding(.top, DS.s2)
    }

    private func bottomIcon(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: DS.s4) {
            Image(systemName: symbol.outlineSymbol).font(.system(.body, weight: .regular))
            Text(title).font(.caption2)
        }
        .foregroundStyle(Palette.muted)
        .frame(minWidth: 54)
    }

    private func show(_ id: String) -> Bool { !store.settings.entryHidden.contains(id) }

    private var noteTitle: String {
        if !merchant.isEmpty { return merchant }
        if !note.isEmpty { return note }
        return String(localized: "Заметка")
    }

    private func setKind(_ k: TxKind) {
        kind = k
        let d = store.data
        if let c = d.category(categoryID), c.kind != k { categoryID = nil }
        if k == .transfer, toAccountID == nil || toAccountID == accountID {
            toAccountID = d.visibleAccounts.first { $0.id != accountID }?.id
        }
    }

    // MARK: Клавиатура

    /// Компактная клавиатура: цифры в три столбца, действия — узким столбцом справа.
    /// Долгое нажатие на «⌫» стирает всё.
    private func keypad(_ d: AppData) -> some View {
        Grid(horizontalSpacing: 6, verticalSpacing: 6) {
            GridRow { key("1"); key("2"); key("3"); op("+") }
            GridRow { key("4"); key("5"); key("6"); op("−") }
            GridRow { key("7"); key("8"); key("9"); op("×") }
            GridRow { key(".", label: AppLocale.decimalSeparator, quiet: true); key("0"); key("⌫", symbol: "delete.left", quiet: true); op("÷") }
        }
    }

    private var keyShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: store.settings.squareKeys ? 10 : 14, style: .continuous)
    }

    private func key(_ k: String, symbol: String? = nil, label: String? = nil, quiet: Bool = false) -> some View {
        Button { press(k) } label: {
            Group {
                if let symbol { Image(systemName: symbol).font(.system(.title3, weight: .medium)) }
                else { Text(label ?? k).font(.system(.title2, design: .rounded, weight: .medium)).lineLimit(1).minimumScaleFactor(0.5) }
            }
            .foregroundStyle(Palette.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(keyShape.fill(Palette.ink.opacity(quiet ? 0.03 : 0.07)))
        }
        .buttonStyle(KeyStyle())
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in if k == "⌫" { press("C") } })
        .accessibilityLabel(Text(k == "⌫" ? String(localized: "Стереть") : (label ?? k)))
    }

    /// Клавиша действия: уже и тише цифр; выбранное действие подсвечено.
    private func op(_ k: String) -> some View {
        let on = expr.last.map { String($0) == k } ?? false
        return Button { press(k) } label: {
            Text(k).font(.system(.title3, design: .rounded, weight: .medium))
                .foregroundStyle(on ? Palette.onInk : Palette.ink)
                .frame(width: 56, height: 50)
                .background(keyShape.fill(on ? Palette.ink : Palette.ink.opacity(0.03)))
        }
        .buttonStyle(KeyStyle())
        .gridColumnAlignment(.trailing)
    }

    @ViewBuilder
    private func categoryKey(_ d: AppData) -> some View {
        if kind == .transfer {
            let to = d.account(toAccountID)
            Button { sheet = .toAccount } label: {
                // Название — чернилами, как на остальных клавишах; цвет счёта несут значок и подложка.
                VStack(spacing: DS.s4) {
                    Image(systemName: to?.kind.symbol ?? "arrow.right.circle").font(.system(.title3, weight: .semibold))
                        .foregroundStyle((to.map { Color(hex: $0.colorHex) } ?? Palette.blue).mix(with: Palette.ink, by: 0.3))
                    Text(to?.name ?? String(localized: "Куда")).font(.caption2.weight(.semibold)).lineLimit(1).foregroundStyle(Palette.ink)
                }
                .frame(maxWidth: .infinity).frame(height: DS.controlL)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill((to.map { Color(hex: $0.colorHex) } ?? Palette.blue).opacity(0.2)))
            }
            .buttonStyle(KeyStyle())
        } else if let c = d.category(categoryID) {
            Button { sheet = .category } label: {
                VStack(spacing: DS.s4) {
                    SymbolView(c.symbol).font(.system(.title3, weight: .semibold))
                    Text(c.name).font(.caption2.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                }
                .foregroundStyle(Color(hex: c.colorHex))
                .padding(.horizontal, DS.s4)
                .frame(maxWidth: .infinity).frame(height: DS.controlL)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Color(hex: c.colorHex).opacity(0.16)))
            }
            .buttonStyle(KeyStyle())
        } else {
            Button { sheet = .category } label: {
                VStack(spacing: DS.s4) {
                    Image(systemName: "folder.badge.plus").font(.system(.title3, weight: .semibold))
                    Text(String(localized: "Категория")).font(.caption2.weight(.semibold))
                }
                .foregroundStyle(Palette.control)
                .frame(maxWidth: .infinity).frame(height: DS.controlL)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5])).foregroundStyle(Palette.faint))
            }
            .buttonStyle(KeyStyle())
        }
    }

    private func press(_ k: String) {
        let before = expr
        expr = Calc.apply(k, to: expr)
        if expr == before && k != "C" { errorTick += 1 } else { keyTick += 1 }
    }

    // MARK: Подлисты

    @ViewBuilder
    private func subSheet(_ s: SubSheet) -> some View {
        switch s {
        case .category:
            CategoryPickerSheet(kind: kind, selection: $categoryID)
        case .toAccount:
            AccountPickerSheet(exclude: accountID, selection: $toAccountID)
                .presentationDetents([.medium])
        case .note:
            NoteSheet(note: $note, merchant: $merchant)
                .presentationDetents([.medium, .large])
        case .tags:
            TagsSheet(tags: $tags, categoryID: categoryID)
                .presentationDetents([.medium, .large])
        case .date:
            DateSheet(date: $date)
                .presentationDetents([.large])
        case .split:
            SplitSheet(total: value, currency: currency, shares: $split, onlyMine: $splitMine, payer: $splitPayer)
                .presentationDetents([.large])
        case .newPet:
            PetEditor(pet: Pet(name: "", species: .dog, colorHex: PetStyle.swatches[0]), isNew: true) { p in
                petIDs.append(p.id); petsTouched = true
            }
        case .debt:
            DebtEditor(debt: nil, presetAmount: value > 0 ? value : nil, presetCurrency: currency, presetNote: note)
                .onDisappear { if store.data.debts.contains(where: { Date().timeIntervalSince($0.date) < 5 }) { dismiss() } }
        }
    }

    // MARK: Сохранение

    private func save() {
        guard canSave else { return }
        let d = store.data
        var t = config.existing ?? Txn(kind: kind, amount: value, currency: currency, accountID: accountID)
        t.kind = kind
        t.amount = value
        t.currency = currency
        t.accountID = accountID
        t.toAccountID = kind == .transfer ? toAccountID : nil
        if let shared { t.shared = shared } else if config.existing == nil, d.family.enabled, d.family.shareByDefault { t.shared = true }
        if tripTouched { t.tripID = tripID }
        if kind == .transfer { t.tripID = nil; t.shared = nil }
        if kind == .transfer, let to = d.account(toAccountID), to.currency != currency {
            t.toAmount = toAmount ?? d.convert(value, from: currency, to: to.currency)
        } else {
            t.toAmount = nil
        }
        var cat = kind == .transfer ? nil : categoryID
        if cat == nil, kind != .transfer {
            let hint = merchant.isEmpty ? note : merchant
            if !hint.isEmpty { cat = d.rule(for: hint)?.categoryID ?? d.matchCategory(hint, kind: kind)?.id }
        }
        t.categoryID = cat
        // Питомцы — только у трат на питомцев; выбор запоминаем для следующей.
        let isPet = kind == .expense && d.isPetCategory(cat)
        t.petIDs = isPet && !petIDs.isEmpty ? petIDs : nil
        if isPet, !isEditing, petsTouched || d.settings.lastPetIDs != petIDs {
            let chosen = petIDs
            store.updateSettings { $0.lastPetIDs = chosen }
        }
        t.note = note.trimmingCharacters(in: .whitespacesAndNewlines)
        t.merchant = merchant.trimmingCharacters(in: .whitespacesAndNewlines)
        t.tags = tags
        t.date = date
        t.photo = photo
        t.loyaltySaved = kind == .expense ? discount : nil
        if !receiptItems.isEmpty {
            let items = receiptItems, shop = merchant, cur = currency, when = date
            store.change { $0.logPrices(items, merchant: shop, currency: cur, date: when) }
        }
        t.excluded = excluded ? true : nil
        if !isEditing { t.source = config.source }
        // «Твоя доля»: в статистику идёт только своя часть, остальное — отдельной операцией вне статистики.
        let othersPart = split.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
        // «Платил не я»: записываем только свою долю и не трогаем счёт — деньги уйдут при возврате долга.
        let paidByOther = !isEditing && kind == .expense && !split.isEmpty && othersPart > 0 && othersPart < value ? splitPayer : nil
        let splitMine = self.splitMine && paidByOther == nil
        if paidByOther != nil {
            t.amount = value - othersPart
            t.accountID = nil
        }
        if splitMine, !split.isEmpty, !isEditing, othersPart > 0, othersPart < value {
            t.amount = value - othersPart
        }
        let twin = isEditing ? nil : d.txns.first { $0.id != t.id && $0.kind == t.kind && $0.currency == t.currency
            && abs($0.amount - t.amount) < 0.005 && Cal.current.isDate($0.date, inSameDayAs: t.date) && $0.merchant == t.merchant }
        store.save(t, isNew: !isEditing)
        if splitMine, !split.isEmpty, !isEditing, othersPart > 0, othersPart < value {
            var rest = Txn(kind: .expense, amount: othersPart, currency: currency, accountID: accountID,
                           note: String(localized: "Доли других · \(t.merchant.isEmpty ? (d.category(t.categoryID)?.name ?? "") : t.merchant)"), source: t.source)
            rest.date = date
            rest.excluded = true
            store.change { $0.add(rest) }
        }
        if let every = repeatEvery, !isEditing {
            let r = RecurringPayment(name: t.merchant.isEmpty ? (d.category(cat)?.name ?? kind.title) : t.merchant, kind: kind, amount: value,
                                     currency: currency, categoryID: cat, accountID: accountID, interval: every,
                                     nextDate: every.next(after: date), isSubscription: false, autoRecord: true,
                                     colorHex: d.category(cat)?.colorHex ?? 0x818CF8)
            store.change { $0.recurring.append(r) }
        }
        if !split.isEmpty, !isEditing {
            let title = t.merchant.isEmpty ? (d.category(cat)?.name ?? "") : t.merchant
            store.change { data in
                if let p = paidByOther {
                    data.debts.append(Debt(person: p, iOwe: true, amount: value - othersPart, currency: currency, note: title, date: Date()))
                    return
                }
                for s in split where !s.name.trimmingCharacters(in: .whitespaces).isEmpty && s.amount > 0 {
                    data.debts.append(Debt(person: s.name, iOwe: false, amount: s.amount, currency: currency, note: title, date: Date()))
                }
            }
        }
        let name = d.category(cat)?.name ?? kind.title
        let c = d.category(cat)
        savedCard = SuccessBurst.Card(
            symbol: c?.symbol ?? (kind == .income ? "arrow.down.circle.fill" : kind == .transfer ? "arrow.left.arrow.right" : "creditcard.fill"),
            color: c.map { Color(hex: $0.colorHex) } ?? tint,
            title: name,
            amount: (kind == .income ? "+" : kind == .expense ? "−" : "") + Money.format(value, currency),
            amountColor: kind == .income ? Palette.income : Palette.ink)
        withAnimation(.spring(duration: 0.35)) { saved = true }
        if twin != nil {
            let id = t.id
            store.show(String(localized: "Похоже на дубль: такая операция сегодня уже есть"), symbol: "doc.on.doc.fill", tint: 0xFBBF24,
                       actionTitle: String(localized: "Убрать")) { if let x = store.data.txns.first(where: { $0.id == id }) { store.delete(x) } }
        } else {
            store.show(isEditing ? String(localized: "Сохранено") : String(localized: "Записано · \(name) · \(Money.format(value, currency))"))
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) { dismiss() }
    }

    private func saveTemplate() {
        let d = store.data
        if FreeLimits.blocks(.templates, count: store.data.templates.count) {
            store.show(FreeLimits.reason(.templates), symbol: "lock.fill", tint: 0xFBBF24)
            return
        }
        let name = d.category(categoryID)?.name ?? (note.isEmpty ? kind.title : note)
        store.change { data in
            data.templates.append(TxnTemplate(name: merchant.isEmpty ? name : merchant, kind: kind, amount: value, currency: currency,
                                              categoryID: categoryID, accountID: accountID, note: note))
        }
        store.show(String(localized: "Шаблон сохранён"), symbol: "bookmark.fill")
    }

    private func apply(_ tpl: TxnTemplate) {
        kind = tpl.kind
        expr = Calc.string(tpl.amount)
        currency = tpl.currency
        categoryID = tpl.categoryID
        if let a = tpl.accountID { accountID = a }
        note = tpl.note
        keyTick += 1
    }
}

// MARK: - Калькулятор

enum Calc {
    static let ops: Set<Character> = ["+", "−", "×", "÷"]
    static let cycle: [Character] = ["+", "−", "×", "÷"]

    static func hasOperator(_ s: String) -> Bool { s.dropFirst().contains { ops.contains($0) } }

    /// Текущее (последнее) число в выражении.
    static func lastNumber(_ s: String) -> Substring {
        if let i = s.lastIndex(where: { ops.contains($0) }) { return s[s.index(after: i)...] }
        return s[...]
    }

    static func apply(_ key: String, to s: String) -> String {
        var s = s
        switch key {
        case "C": return ""
        case "⌫":
            if !s.isEmpty { s.removeLast() }
            return s
        case "±":
            guard let last = s.last else { return s }
            if ops.contains(last) {
                s.removeLast()
                let i = cycle.firstIndex(of: last) ?? 0
                s.append(cycle[(i + 1) % cycle.count])
            } else {
                if last == "." { s.removeLast() }
                s.append("+")
            }
            return s
        case "+", "−", "×", "÷":
            // Отдельные клавиши действий: повторное нажатие меняет действие, а не добавляет второе.
            guard let last = s.last, let op = key.first else { return s }
            if ops.contains(last) || last == "." { s.removeLast() }
            s.append(op)
            return s
        case ".":
            let n = lastNumber(s)
            if n.contains(".") { return s }
            return s + (n.isEmpty ? "0." : ".")
        default:
            guard key.count == 1, let ch = key.first, ch.isNumber else { return s }
            let n = lastNumber(s)
            if let dot = n.firstIndex(of: ".") , n.distance(from: dot, to: n.endIndex) > 2 { return s }
            if n.filter({ $0 != "." }).count >= 9 { return s }
            if n == "0" { s.removeLast() }
            if n.isEmpty && ch == "0" && s.isEmpty { return "0" }
            return s + key
        }
    }

    /// Сначала × и ÷, потом + и −. Деление на ноль даёт 0.
    static func evaluate(_ s: String) -> Double {
        var terms: [Double] = []
        var signs: [Double] = []
        var term: Double? = nil
        var pendingMul: Character? = nil
        var sign = 1.0
        var current = ""
        func number() -> Double? { defer { current = "" }; return Double(current) }
        func apply(_ v: Double) {
            if let t = term, let op = pendingMul { term = op == "×" ? t * v : (v == 0 ? 0 : t / v) }
            else { term = v }
            pendingMul = nil
        }
        func closeTerm() {
            if let t = term { terms.append(t); signs.append(sign) }
            term = nil
        }
        for ch in s {
            if ops.contains(ch) {
                if let v = number() { apply(v) }
                if ch == "×" || ch == "÷" { pendingMul = ch }
                else { closeTerm(); sign = ch == "+" ? 1 : -1 }
            } else {
                current.append(ch)
            }
        }
        if let v = number() { apply(v) }
        closeTerm()
        let total = zip(terms, signs).reduce(0) { $0 + $1.0 * $1.1 }
        return (total * 100).rounded() / 100
    }

    static func string(_ v: Double) -> String {
        if v == v.rounded() { return String(Int(v)) }
        return String(format: "%.2f", v).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }

    /// «12345.5+3» → «12 345,5 + 3»
    static func pretty(_ s: String) -> String {
        var out = ""
        var number = ""
        func flushNumber() {
            guard !number.isEmpty else { return }
            let parts = number.split(separator: ".", omittingEmptySubsequences: false)
            var whole = String(parts[0])
            var grouped = ""
            while whole.count > 3 {
                grouped = "\u{2009}" + whole.suffix(3) + grouped
                whole = String(whole.dropLast(3))
            }
            out += whole + grouped
            if parts.count > 1 { out += AppLocale.decimalSeparator + parts[1] }
            number = ""
        }
        for ch in s {
            if ops.contains(ch) {
                flushNumber()
                out += " \(ch) "
            } else {
                number.append(ch)
            }
        }
        flushNumber()
        return out
    }
}

struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .brightness(configuration.isPressed ? 0.14 : 0)
            .animation(configuration.isPressed ? .snappy(duration: 0.08) : .spring(duration: 0.38, bounce: 0.5), value: configuration.isPressed)
    }
}

struct Shake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(animatableData * .pi * 4), y: 0))
    }
}

/// Сохранение: карточка операции выпрыгивает над размытым экраном, из значка разлетаются искры цвета категории,
/// по кругу проходит волна, отмечается галочка — и карточка «уезжает» вверх, в ленту.
struct SuccessBurst: View {
    struct Card {
        var symbol: String
        var color: Color
        var title: String
        var amount: String
        var amountColor: Color
    }
    var tint: Color
    var card: Card?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var shown = false
    @State private var burst = false
    @State private var checked = false
    @State private var leaving = false

    private let sparks = 16

    var body: some View {
        let color = card?.color ?? tint
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
                .opacity(shown ? 1 : 0)
            Palette.bg.opacity(scheme == .dark ? 0.35 : 0.2).ignoresSafeArea().opacity(shown ? 1 : 0)
            RadialGradient(colors: [color.opacity(0.45), .clear], center: .center, startRadius: 10, endRadius: 320)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)
                .scaleEffect(burst ? 1.2 : 0.6)

            ZStack {
                // Волна.
                Circle().stroke(color.opacity(0.55), lineWidth: 3)
                    .frame(width: 120, height: 120)
                    .scaleEffect(burst ? 2.6 : 0.8)
                    .opacity(burst ? 0 : 0.9)
                // Искры.
                ForEach(0..<sparks, id: \.self) { i in
                    let a = Double(i) / Double(sparks) * 2 * .pi
                    let r: CGFloat = i.isMultiple(of: 2) ? 130 : 100
                    Capsule()
                        .fill(i.isMultiple(of: 3) ? Palette.ink : color)
                        .frame(width: i.isMultiple(of: 2) ? 5 : 4, height: i.isMultiple(of: 2) ? 14 : 9)
                        .rotationEffect(.radians(a + .pi / 2))
                        .offset(x: burst ? cos(a) * r : 0, y: burst ? sin(a) * r : 0)
                        .opacity(burst ? 0 : 1)
                        .scaleEffect(burst ? 0.4 : 1)
                }
                VStack(spacing: DS.s14) {
                    CategoryIcon(symbol: card?.symbol ?? "checkmark", color: color, size: 76)
                        .shadow(color: color.opacity(0.6), radius: 24)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(Palette.onInk, Palette.income)
                                .background(Circle().fill(Palette.onInk).padding(3))
                                .offset(x: 8, y: 8)
                                .scaleEffect(checked ? 1 : 0.01)
                                .symbolEffect(.bounce, value: checked)
                        }
                    if let card {
                        VStack(spacing: DS.s4) {
                            Text(card.amount)
                                .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                                .foregroundStyle(card.amountColor)
                                .lineLimit(1).minimumScaleFactor(0.5)
                            Text(card.title).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                    }
                }
                .padding(.horizontal, DS.s32).padding(.vertical, DS.s24)
                .frame(minWidth: 220)
                .background(
                    RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous)
                        .fill(.surface)
                        .overlay(RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous).fill(LinearGradient(colors: [color.opacity(0.22), .clear], startPoint: .top, endPoint: .bottom)))
                        .overlay(RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous).stroke(Palette.ink.opacity(0.08), lineWidth: 1))
                        .shadow(color: .black.opacity(0.3), radius: 30, y: 12)
                )
                .scaleEffect(shown ? (leaving ? 0.7 : 1) : 0.5)
                .offset(y: leaving ? -260 : 0)
                .opacity(leaving ? 0 : 1)
                .blur(radius: leaving ? 6 : 0)
            }
            .opacity(shown ? 1 : 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(card.map { "\($0.title), \($0.amount)" } ?? ""))
        .onAppear(perform: play)
    }

    private func play() {
        if reduceMotion { shown = true; checked = true; return }
        withAnimation(.spring(duration: 0.42, bounce: 0.45)) { shown = true }
        withAnimation(.easeOut(duration: 0.7).delay(0.08)) { burst = true }
        withAnimation(.spring(duration: 0.4, bounce: 0.6).delay(0.22)) { checked = true }
        withAnimation(.spring(duration: 0.38, bounce: 0).delay(0.72)) { leaving = true }
    }
}
