import SwiftUI

// MARK: - Общие элементы форм

extension Binding where Value == Double {
    /// Для AmountField, который работает с Double?.
    var optional: Binding<Double?> {
        Binding<Double?>(get: { wrappedValue == 0 ? nil : wrappedValue }, set: { wrappedValue = $0 ?? 0 })
    }
}

/// Тёмная форма в стиле приложения.
struct SpendForm<Content: View>: View {
    /// Цвет света раздела в шапке формы.
    var tint: Color = Palette.indigo
    @ViewBuilder var content: Content
    var body: some View {
        GlassForm {
            content
                .listRowBackground(Rectangle().fill(.surface))
                // Поля одной секции — одна карточка с тонкими разделителями: ровно и собранно,
                // а не стопка отдельных «таблеток».
                .listRowSeparatorTint(Palette.ink.opacity(0.08))
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
        }
        .scrollContentBackground(.hidden)
        // Шапка формы сразу под навигацией: без пустой полосы сверху.
        .contentMargins(.top, DS.s4, for: .scrollContent)
        .defaultScrollAnchor(DebugFlags.anchor)
        .listSectionSpacing(DS.s20)
        // Строки выше: форма читается как экран приложения. Шрифт не задаём всей форме —
        // иначе подсказки под секциями становятся размером с поля.
        .environment(\.defaultMinListRowHeight, 52)
        .tint(Palette.control)
        .backdrop(tint)
    }
}

/// Поле формы со значком слева: сразу видно, что это за строка, даже когда она заполнена.
struct IconField<Content: View>: View {
    var symbol: String
    var tint: Color = Palette.faint
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: DS.s12) {
            // Значок строки — тихий, чтобы не спорить с текстом.
            Image(systemName: symbol)
                .font(.system(.subheadline, weight: .regular))
                .foregroundStyle(tint)
                .frame(width: 22)
                .accessibilityHidden(true)
            content
        }
    }
}

/// Строка формы «подпись слева — значение справа»: ровная колонка подписей, значения у правого края.
struct LabeledField<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: DS.s12) {
            Text(title).foregroundStyle(Palette.ink).fixedSize()
            content.foregroundStyle(Palette.muted)
        }
    }
}

/// Сетка иконок SF Symbols.
struct SymbolGrid: View {
    @Binding var symbol: String
    var color: Color
    /// Разрешить свой эмодзи вместо значка (для категорий).
    var allowEmoji = false
    /// Цвет объекта: «без цвета» держит сетку монохромной.
    var hex: UInt32? = nil
    @State private var emoji = ""

    static let symbols = [
        "cart.fill", "basket.fill", "cup.and.saucer.fill", "fork.knife", "wineglass.fill", "birthday.cake.fill",
        "car.fill", "bus.fill", "tram.fill", "airplane", "fuelpump.fill", "bicycle",
        "house.fill", "bolt.fill", "drop.fill", "flame.fill", "wifi", "phone.fill",
        "tshirt.fill", "bag.fill", "gift.fill", "sparkles", "scissors", "eyeglasses",
        "heart.fill", "cross.case.fill", "pills.fill", "figure.run", "dumbbell.fill", "leaf.fill",
        "gamecontroller.fill", "film.fill", "music.note", "book.fill", "graduationcap.fill", "paintpalette.fill",
        "pawprint.fill", "teddybear.fill", "stroller.fill", "laptopcomputer", "iphone", "headphones",
        "briefcase.fill", "banknote.fill", "creditcard.fill", "building.columns.fill", "chart.line.uptrend.xyaxis", "percent",
        "globe.europe.africa.fill", "suitcase.fill", "beach.umbrella.fill", "tent.fill", "camera.fill", "ticket.fill",
        "wrench.and.screwdriver.fill", "hammer.fill", "paintbrush.fill", "sofa.fill", "lightbulb.fill", "trash.fill",
        "smoke.fill", "mug.fill", "takeoutbag.and.cup.and.straw.fill", "carrot.fill", "fish.fill", "star.fill",
        "target", "lock.fill", "shield.fill", "hands.sparkles.fill", "person.2.fill", "questionmark.circle.fill",
    ]

    static let quickEmoji = ["🍕", "☕", "🛒", "🍺", "🚕", "⛽", "✈️", "🏠", "💡", "📱", "💊", "🐶", "👕", "🎁", "🎮", "📚", "💇", "🏋️"]

    /// Значки по страницам: строки по 6, по три строки на страницу.
    static var pages: [(String, [String])] {
        let titles = [String(localized: "Каждый день"), String(localized: "Покупки и досуг"),
                      String(localized: "Работа и деньги"), String(localized: "Другое")]
        return titles.enumerated().map { i, t in (t, Array(symbols[(i * 18)..<min(symbols.count, i * 18 + 18)])) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            if allowEmoji {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s6) {
                        HStack(spacing: DS.s6) {
                            Text(symbol.isEmojiIcon ? symbol : "🙂").font(.body)
                            TextField(String(localized: "Свой"), text: $emoji)
                                .font(.subheadline).frame(width: 52)
                                .onChange(of: emoji) { _, v in
                                    // Берём последний введённый эмодзи; буквы и цифры игнорируем.
                                    if let last = v.last, String(last).isEmojiIcon { symbol = String(last) }
                                    if !emoji.isEmpty { emoji = "" }
                                }
                        }
                        .padding(.horizontal, DS.s10).frame(height: 40)
                        .background(Capsule().fill(Palette.ink.opacity(0.06)))
                        ForEach(Self.quickEmoji, id: \.self) { e in
                            Button { withAnimation(DS.Motion.snappy) { symbol = e } } label: {
                                Text(e).font(.title3)
                                    .frame(width: 40, height: 40)
                                    .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(symbol == e ? color.opacity(0.28) : Color.clear))
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Palette.ink, lineWidth: symbol == e ? 1.5 : 0))
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel(e)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .sensoryFeedback(.selection, trigger: symbol)
            }
            pagesView
        }
    }

    /// Страницы значков листаются вбок; следующая выглядывает справа, чтобы было понятно, что есть ещё.
    private var pagesView: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: DS.s16) {
                ForEach(Self.pages, id: \.0) { page in
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(page.0).font(.footnote.weight(.medium)).foregroundStyle(Palette.muted)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s4), count: 6), spacing: DS.s4) {
                            ForEach(page.1, id: \.self) { s in cell(s) }
                        }
                    }
                    .containerRelativeFrame(.horizontal) { w, _ in w * 0.9 }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .padding(.vertical, DS.s4)
        .haptic(.selection, trigger: symbol)
    }

    private func cell(_ s: String) -> some View {
        let on = symbol == s
        // Невыбранные значки — контурные и тихие, выбранный — залитый на плашке.
        let outline = s.replacingOccurrences(of: ".fill", with: "")
        let name = on || UIImage(systemName: outline) == nil ? s : outline
        return Button { withAnimation(DS.Motion.snappy) { symbol = s } } label: {
            Image(systemName: name)
                .font(.system(.title3, weight: on ? .semibold : .regular))
                .foregroundStyle(on ? (monochrome ? Palette.bg : Color.white) : (monochrome ? Palette.ink : color))
                .frame(maxWidth: .infinity).frame(height: 44)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(on ? (monochrome ? Palette.ink : color) : Color.clear))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(s)
    }

    private var monochrome: Bool { hex == Palette.neutralSwatch }
}

/// Цвета одной лентой квадратов. Первый — «без цвета»: значок остаётся монохромным.
struct SwatchRow: View {
    @Binding var hex: UInt32
    private var order: [UInt32] { [Palette.neutralSwatch] + Palette.swatches.filter { $0 != Palette.neutralSwatch } }
    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s6) {
                ForEach(order, id: \.self) { c in
                    let on = hex == c
                    Button { withAnimation(DS.Motion.snappy) { hex = c } } label: {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(c == Palette.neutralSwatch ? AnyShapeStyle(Palette.ink.opacity(0.08)) : AnyShapeStyle(Color(hex: c)))
                            .frame(width: 40, height: 40)
                            .overlay {
                                if c == Palette.neutralSwatch {
                                    Image(systemName: on ? "checkmark" : "circle.slash").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink.opacity(0.7))
                                } else if on {
                                    Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(.white)
                                }
                            }
                            .padding(3)
                            .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Palette.ink, lineWidth: on ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(c == Palette.neutralSwatch ? String(localized: "Без цвета") : String(localized: "Цвет"))
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.vertical, DS.s2)
        }
        .scrollIndicators(.hidden)
        .haptic(.selection, trigger: hex)
    }
}

/// Шапка формы с большой иконкой.
/// «Герой» формы: живое превью того, что создаётся. Значок, цвет, название и сумма меняются на глазах,
/// а свет за плиткой берёт цвет объекта.
struct EditorHeader: View {
    var symbol: String
    var color: Color
    var title: String
    var amount: Double? = nil
    var currency: String = ""
    /// Счёт показывается картой, остальное — плиткой.
    var card = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Group {
            if card {
                ZStack {
                    if !reduceTransparency {
                        // Свет за картой гаснет до нуля внутри своей рамки — без blur, который на стекле листа
                        // рисовал тёмный прямоугольник вокруг карты.
                        Rectangle()
                            .fill(EllipticalGradient(colors: [color.opacity(0.34), color.opacity(0.1), .clear], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                            .frame(width: 340, height: 180)
                            .allowsHitTesting(false)
                    }
                    cardPreview
                }
                .frame(height: 148)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } else {
                // Витрина по центру, как в редакторах подписки и долга: знак со светом, название, сумма.
                VStack(spacing: DS.s10) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(colors: [color.mix(with: .white, by: 0.22), color.mix(with: .black, by: 0.1)], startPoint: .top, endPoint: .bottom))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 1))
                        SymbolView(symbol)
                            .font(.system(size: DS.fixed(34), weight: .semibold))
                            .foregroundStyle(.white)
                            .contentTransition(.symbolEffect(.replace))
                            .symbolEffect(.bounce, value: symbol)
                    }
                    .frame(width: 88, height: 88)
                    .background { if !reduceTransparency { Circle().fill(color.opacity(0.4)).blur(radius: 22).scaleEffect(1.2) } }
                    .padding(.top, DS.s20)
                    Text(title.isEmpty ? String(localized: "Без названия") : title)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(title.isEmpty ? Palette.faint : Palette.ink)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.horizontal, DS.s16)
                    if let amount, amount > 0 {
                        Text(Money.format(amount, currency))
                            .font(.system(size: DS.fixed(30), weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(color.mix(with: .white, by: 0.25))
                            .contentTransition(.numericText(value: amount))
                            .animation(DS.Motion.snappy, value: amount)
                            .lineLimit(1).minimumScaleFactor(0.5)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, DS.s8)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
        }
        .animation(DS.Motion.move, value: color)
        .accessibilityElement(children: .combine)
    }

    private func amountText(_ amount: Double) -> some View {
        Text(Money.format(amount, currency))
            .font(.system(.headline, design: .rounded)).monospacedDigit()
            .contentTransition(.numericText(value: amount))
            .animation(DS.Motion.snappy, value: amount)
    }

    private var plate: some View {
        ZStack {
            Squircle()
                .fill(LinearGradient(colors: [color.mix(with: .white, by: 0.2), color.mix(with: .black, by: 0.14)], startPoint: .top, endPoint: .bottom))
                .overlay(Squircle().stroke(Color.white.opacity(0.28), lineWidth: 1))
                .shadow(color: color.opacity(0.4), radius: DS.s8, y: DS.s4)
            SymbolView(symbol)
                .font(.system(size: DS.fixed(26), weight: .semibold))
                .foregroundStyle(.white)
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: symbol)
        }
        .frame(width: 58, height: 58)
    }

    private var cardPreview: some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            SymbolView(symbol).font(.title3.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
            Spacer(minLength: 0)
            Text(title.isEmpty ? String(localized: "Без названия") : title)
                .font(.subheadline.weight(.semibold)).opacity(0.85).lineLimit(1)
            amountText(amount ?? 0).font(.system(.title3, design: .rounded, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(DS.s16)
        .frame(width: 210, height: 120, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
            .fill(LinearGradient(colors: [color.mix(with: .white, by: 0.22), color.mix(with: .black, by: 0.2)], startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Color.white.opacity(0.25)))
            .shadow(color: color.opacity(0.5), radius: DS.s20, y: DS.s10))
        .rotation3DEffect(.degrees(6), axis: (x: 1, y: -0.4, z: 0))
    }
}

extension String {
    /// Примеры в каталоге строк начинаются с эмодзи; в интерфейсе вместо них значки.
    var noEmoji: String {
        String(String.UnicodeScalarView(unicodeScalars.filter { !($0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.value == 0x200D || (0x2600...0x27BF).contains($0.value)) }))
            .trimmingCharacters(in: .whitespaces)
    }
}

/// Меню выбора валюты.
struct CurrencyMenu: View {
    @Binding var code: String
    var body: some View {
        Picker(String(localized: "Валюта"), selection: $code) {
            ForEach(Currencies.all, id: \.self) { c in
                Text("\(Currencies.flag(c)) \(c) · \(Currencies.name(c))").tag(c)
            }
        }
    }
}

// MARK: - Редактор категории

struct CategoryEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var category: SpendCategory
    var isNew: Bool
    var onSave: (SpendCategory) -> Void = { _ in }
    @State private var confirmDelete = false

    init(category: SpendCategory, isNew: Bool, onSave: @escaping (SpendCategory) -> Void = { _ in }) {
        _category = State(initialValue: category)
        self.isNew = isNew
        self.onSave = onSave
    }

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: category.symbol, color: Color(hex: category.colorHex), title: category.name)
                Section {
                    IconField(symbol: "textformat") { TextField(String(localized: "Название"), text: $category.name) }
                    Picker(String(localized: "Тип"), selection: $category.kind) {
                        Text(String(localized: "Расход")).tag(TxKind.expense)
                        Text(String(localized: "Доход")).tag(TxKind.income)
                    }
                    .disabled(category.parentID != nil)
                    Picker(String(localized: "Входит в"), selection: $category.parentID) {
                        Text(String(localized: "Верхний уровень")).tag(String?.none)
                        ForEach(d.topCategories(category.kind).filter { $0.id != category.id }) { c in
                            SymbolLabel(c.name, c.symbol).tag(String?.some(c.id))
                        }
                    }
                    .pickerValueOnly()
                    .disabled(!d.children(of: category.id).isEmpty)
                }
                // Цвет и значок — в одной карточке: лента цветов сверху, страницы значков под ней.
                Section {
                    SwatchRow(hex: $category.colorHex)
                    SymbolGrid(symbol: $category.symbol, color: Color(hex: category.colorHex), allowEmoji: true, hex: category.colorHex)
                } header: { Text(String(localized: "Цвет и значок")) }
                DefaultTagsSection(tags: $category.defaultTags)
                if !isNew, category.id == "pets" || category.parentID == "pets" {
                    Section {
                        NavigationLink { PetsView() } label: {
                            HStack(spacing: DS.s12) {
                                if d.activePets.isEmpty {
                                    CategoryIcon(symbol: "pawprint.fill", color: PetStyle.tint, size: DS.iconM)
                                } else {
                                    PetFaces(pets: Array(d.activePets.prefix(3)), size: 28)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(String(localized: "Мои питомцы"))
                                    Text(d.activePets.isEmpty ? String(localized: "Добавьте, чтобы видеть расходы по каждому")
                                                              : d.activePets.map(\.name).joined(separator: ", "))
                                        .font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                                }
                            }
                        }
                        NavigationLink { PetsStatsView() } label: {
                            Label(String(localized: "Аналитика по питомцам"), systemImage: "chart.bar.fill")
                        }
                    } footer: {
                        Text(String(localized: "В трате на питомцев можно выбрать, для кого она: одного, нескольких или «Общее»."))
                    }
                }
                if !isNew {
                    Section {
                        Menu {
                            ForEach(d.categories.filter { $0.kind == category.kind && $0.id != category.id && $0.parentID != category.id }) { c in
                                Button {
                                    store.mergeCategory(category, into: c)
                                    store.show(String(localized: "Категории объединены"), symbol: "arrow.triangle.merge")
                                    dismiss()
                                } label: { SymbolLabel(c.name, c.symbol) }
                            }
                        } label: { Label(String(localized: "Объединить с другой…"), systemImage: "arrow.triangle.merge") }
                        Button(String(localized: "Удалить категорию"), role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text(String(localized: "Операции останутся — они перейдут в родительскую категорию или станут «без категории»."))
                    }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новая категория") : String(localized: "Категория"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        var c = category
                        c.name = c.name.trimmingCharacters(in: .whitespaces)
                        if c.symbol == "circle.dashed" { c.symbol = "square.grid.2x2.fill" }
                        if let p = c.parentID.flatMap({ d.category($0) }) { c.kind = p.kind }
                        store.saveCategory(c)
                        onSave(c)
                        dismiss()
                    }
                    .disabled(category.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(String(localized: "Удалить «\(category.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    store.deleteCategory(category)
                    dismiss()
                }
            }
        }
    }
}

// MARK: - Редактор счёта

struct AccountEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var account: Account
    var isNew: Bool
    @State private var confirmDelete = false
    @State private var balanceNow: Double?

    /// balance — текущий остаток счёта (для правки существующего).
    init(account: Account, isNew: Bool, balance: Double? = nil) {
        _account = State(initialValue: account)
        _balanceNow = State(initialValue: balance)
        self.isNew = isNew
    }

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: account.kind.symbol, color: Color(hex: account.colorHex), title: account.name, amount: isNew ? account.initialBalance : balanceNow ?? 0, currency: account.currency, card: true)
                Section {
                    IconField(symbol: "textformat") { TextField(String(localized: "Название"), text: $account.name) }
                    IconField(symbol: account.kind.symbol) {
                        Picker(String(localized: "Тип"), selection: $account.kind) {
                            ForEach(AccountKind.allCases) { k in Label(k.title, systemImage: k.symbol).tag(k) }
                        }
                        .pickerValueOnly()
                    }
                    IconField(symbol: "dollarsign.arrow.circlepath") { CurrencyMenu(code: $account.currency) }
                }
                Section {
                    if isNew {
                        IconField(symbol: "banknote.fill") { AmountField(placeholder: String(localized: "Начальный остаток"), value: $account.initialBalance.optional, currency: account.currency) }
                    } else {
                        IconField(symbol: "banknote.fill") { AmountField(placeholder: String(localized: "Текущий остаток"), value: $balanceNow, currency: account.currency) }
                    }
                } header: {
                    Text(isNew ? String(localized: "Сколько сейчас на счёте") : String(localized: "Остаток"))
                } footer: {
                    if !isNew { Text(String(localized: "Измените, если остаток разошёлся с банком, — разница учтётся в начальном балансе, история не изменится.")) }
                }
                if account.kind == .card || account.kind == .credit {
                    Section {
                        IconField(symbol: "creditcard.fill") {
                            Picker(String(localized: "Платёжная система"), selection: Binding(get: { account.cardSystem ?? "" }, set: { account.cardSystem = $0.isEmpty ? nil : $0 })) {
                                Label(String(localized: "Не указана"), systemImage: "creditcard").tag("")
                                ForEach(CardSystem.all, id: \.self) { c in
                                    if UIImage(named: "card-" + c) != nil {
                                        Label { Text(CardSystem.title(c)) } icon: { Image("card-" + c) }.tag(c)
                                    } else {
                                        Label(CardSystem.title(c), systemImage: "creditcard.fill").tag(c)
                                    }
                                }
                            }
                        }
                        IconField(symbol: "number") {
                            TextField(String(localized: "Последние 4 цифры"), text: Binding(get: { account.last4 ?? "" }, set: {
                                let digits = String($0.filter(\.isNumber).prefix(4)); account.last4 = digits.isEmpty ? nil : digits
                            }))
                            .keyboardType(.numberPad)
                        }
                        if account.kind == .credit {
                            IconField(symbol: "gauge.with.dots.needle.67percent") { AmountField(placeholder: String(localized: "Кредитный лимит"), value: $account.creditLimit, currency: account.currency) }
                        }
                    } header: { Text(String(localized: "Карта")) } footer: {
                        Text(String(localized: "Номер карты целиком не нужен и не хранится."))
                    }
                }
                Section {
                    IconField(symbol: "lock.fill") { AmountField(placeholder: String(localized: "Отложено"), value: $account.reserved, currency: account.currency) }
                    IconField(symbol: "folder.fill") { TextField(String(localized: "Группа, например Бизнес"), text: Binding(get: { account.group ?? "" }, set: { account.group = $0.isEmpty ? nil : $0 })) }
                    IconField(symbol: "text.alignleft") { TextField(String(localized: "Заметка к счёту"), text: Binding(get: { account.note ?? "" }, set: { account.note = $0.isEmpty ? nil : $0 }), axis: .vertical) }
                } footer: {
                    Text(String(localized: "Отложенные деньги остаются на счёте, но не считаются свободными. Группы объединяют счета в списке."))
                }
                Section {
                    IconField(symbol: "star.fill") { Toggle(String(localized: "Счёт по умолчанию"), isOn: $account.isDefault) }
                    IconField(symbol: "chart.pie.fill") { Toggle(String(localized: "Не учитывать в капитале"), isOn: $account.excludeFromNetWorth) }
                    IconField(symbol: "eye.slash.fill") { Toggle(String(localized: "Скрыть из списков"), isOn: $account.isHidden) }
                }
                Section {
                    IconField(symbol: "wallet.pass.fill") { TextField(String(localized: "Например, Revolut или Visa ••1234"), text: $account.walletCardName) }
                } header: {
                    Text(String(localized: "Карта в Apple Wallet"))
                } footer: {
                    Text(String(localized: "Покупки Apple Pay с этой карты будут попадать на этот счёт. Пишите так, как карта называется в Wallet."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $account.colorHex) }
                if !isNew {
                    Section {
                        Button(String(localized: "Удалить счёт"), role: .destructive) { confirmDelete = true }
                    } footer: {
                        Text(String(localized: "Операции счёта останутся в истории без привязки к счёту."))
                    }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новый счёт") : String(localized: "Счёт"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        var a = account
                        a.name = a.name.trimmingCharacters(in: .whitespaces)
                        var diff = 0.0
                        if !isNew, let original = d.account(a.id) {
                            let current = d.balance(of: original)
                            let now = balanceNow ?? 0
                            if abs(now - current) > 0.004 { diff = now - current }
                        }
                        store.saveAccount(a)
                        if diff != 0 {
                            // Видимая операция «Корректировка» вместо тихой правки остатка.
                            store.change { dd in
                                var t = Txn(kind: diff > 0 ? .income : .expense, amount: abs(diff), currency: a.currency, accountID: a.id,
                                            note: String(localized: "Корректировка"), source: .adjustment)
                                t.excluded = dd.settings.adjustmentAsFlow ? nil : true
                                dd.add(t)
                            }
                        }
                        dismiss()
                    }
                    .disabled(account.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(String(localized: "Удалить «\(account.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    store.deleteAccount(account)
                    dismiss()
                }
            }
        }
    }
}
