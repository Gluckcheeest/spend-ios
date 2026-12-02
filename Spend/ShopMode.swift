import SwiftUI
import VisionKit

/// Поход в магазин сохраняется: свернули экран — корзина, лимит и время начала на месте.
struct ShopSession: Codable {
    var items: [CartItem] = []
    /// Что ещё найти: из списка покупок и добавленное без цены.
    var toFind: [String] = []
    var limit: Double?
    var merchant = ""
    var started = Date()

    static let key = "shopSession"
    static func load() -> ShopSession? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(ShopSession.self, from: $0) }
    }
    func save() { UserDefaults.standard.set(try? JSONEncoder().encode(self), forKey: ShopSession.key) }
    static func clear() { UserDefaults.standard.removeObject(forKey: key) }
}

struct ShoppingView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var s = ShopSession()
    @State private var loaded = false
    @State private var past: [ShopTrip] = ShopTrip.all()
    @State private var text = ""
    @State private var price: Double?
    @State private var scanning = false
    @State private var budgetPad = false
    @State private var padValue: Double = 0
    @State private var padCurrency = "EUR"
    @State private var pricing: String?
    @State private var pricingValue: Double?
    @State private var doubtful: CartItem?
    @State private var confirmFinish = false
    @FocusState private var focused: Bool

    private var total: Double { s.items.reduce(0) { $0 + $1.price * Double($1.qty) } }

    var body: some View {
        let d = store.data
        VStack(spacing: 0) {
            topBar(d)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s20) {
                    if !s.toFind.isEmpty { toFindSection(d) }
                    if !s.items.isEmpty { cartSection(d) }
                    if s.items.isEmpty && s.toFind.isEmpty { emptyState(d) }
                }
                .padding(.horizontal, DS.s20).padding(.top, DS.s12).padding(.bottom, DS.s24)
                .animation(.snappy, value: s.items)
                .animation(.snappy, value: s.toFind)
            }
            .scrollDismissesKeyboard(.interactively)
            suggestions(d)
            composer(d)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0B1620), Color.black], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: load)
        .onChange(of: s.items) { _, list in
            s.save()
            LiveShopping.update(total: total, count: list.reduce(0) { $0 + $1.qty }, limit: s.limit, merchant: s.merchant, currency: d.base)
        }
        .onChange(of: s.toFind) { _, _ in s.save() }
        .onChange(of: s.limit) { _, _ in s.save() }
        .sheet(isPresented: $budgetPad) {
            ShopBudgetSheet(value: $padValue, currency: d.base, typical: PriceBook.typical(past)) {
                s.limit = padValue > 0 ? padValue : nil
            }
            .presentationDetents([.large])
        }
        .alert(String(localized: "Цена за «\(pricing ?? "")»"), isPresented: Binding(get: { pricing != nil }, set: { if !$0 { pricing = nil } })) {
            TextField("0", value: $pricingValue, format: .number).keyboardType(.decimalPad)
            Button(String(localized: "В корзину")) {
                if let n = pricing { moveToCart(n, price: pricingValue ?? 0) }
                pricing = nil
            }
            Button(String(localized: "Отмена"), role: .cancel) { pricing = nil }
        }
        .alert(String(localized: "Цена намного выше прошлой"), isPresented: Binding(get: { doubtful != nil }, set: { if !$0 { doubtful = nil } })) {
            Button(String(localized: "Добавить как есть")) {
                if let it = doubtful { withAnimation(.snappy) { s.items.insert(it, at: 0) } }
                doubtful = nil
            }
            Button(String(localized: "Отмена"), role: .cancel) { doubtful = nil }
        } message: {
            if let it = doubtful, let last = PriceBook.last(it.name, in: past) {
                Text(String(localized: "«\(it.name)» в прошлый раз стоил \(Money.format(last, store.data.base)), сейчас \(Money.format(it.price, store.data.base)). Проверьте, нет ли опечатки."))
            }
        }
        .confirmationDialog(String(localized: "Записать покупку · \(Money.format(total, d.base))"), isPresented: $confirmFinish, titleVisibility: .visible) {
            Button(String(localized: "Записать")) { finish() }
            Button(String(localized: "Отменить поход"), role: .destructive) { cancelTrip() }
        } message: {
            if !s.toFind.isEmpty { Text(String(localized: "Не найдено: \(s.toFind.count) — останутся в списке покупок.")) }
        }
        .fullScreenCover(isPresented: $scanning) {
            PriceScanner { name, p in add(name: name, price: p) }
                .ignoresSafeArea()
                .overlay(alignment: .topTrailing) { GlassButton(symbol: "xmark", size: 48) { scanning = false }.padding(DS.s20) }
                .overlay(alignment: .topLeading) { TorchButton().padding(DS.s20) }
                .overlay(alignment: .bottom) {
                    Text(String(localized: "В корзине \(s.items.count) · \(Money.format(total, store.data.base))"))
                        .font(.headline).padding(.horizontal, DS.s20).padding(.vertical, DS.s12)
                        .background(Capsule().fill(.ultraThinMaterial)).padding(.bottom, DS.s40)
                }
        }
    }

    // MARK: Верх: свернуть · остаток · записать

    private func topBar(_ d: AppData) -> some View {
        let left = s.limit.map { $0 - total }
        return HStack(spacing: DS.s12) {
            GlassButton(symbol: "chevron.down", size: 52, label: String(localized: "Свернуть")) { dismiss() }
            Button { padValue = s.limit ?? 0; budgetPad = true } label: {
                HStack(spacing: DS.s10) {
                    ZStack {
                        Circle().fill(Palette.blue.opacity(0.22))
                        if let l = s.limit, l > 0 {
                            Circle().trim(from: 0, to: min(1, total / l))
                                .stroke((left ?? 0) < 0 ? Palette.coral : Palette.blue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                                .rotationEffect(.degrees(-90)).padding(2)
                        }
                        Image(systemName: "cart.fill").font(.subheadline).foregroundStyle(Palette.blue)
                    }
                    .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 4) {
                            Text(left.map { $0 >= 0 ? String(localized: "Осталось \(Money.format($0, d.base))") : String(localized: "Сверх на \(Money.format(-$0, d.base))") }
                                 ?? String(localized: "В корзине \(Money.format(total, d.base))"))
                                .font(.headline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                                .foregroundStyle((left ?? 0) < 0 ? Palette.coral : .white)
                                .contentTransition(.numericText())
                            Image(systemName: "chevron.down").font(.caption2.weight(.bold)).foregroundStyle(.white.opacity(0.5))
                        }
                        HStack(spacing: 4) {
                            Circle().fill(Palette.blue).frame(width: 7, height: 7)
                            Text(String(localized: "Идёт поход · с \(s.started.formatted(date: .omitted, time: .shortened))")).lineLimit(1).minimumScaleFactor(0.8)
                            if !s.merchant.isEmpty { Text("· \(s.merchant)").lineLimit(1) }
                        }
                        .font(.caption).foregroundStyle(.white.opacity(0.6))
                    }
                }
                .padding(.leading, 6).padding(.trailing, DS.s14).padding(.vertical, 6)
                .glass(Capsule())
            }
            .buttonStyle(PressStyle())
            .frame(maxWidth: .infinity)
            GlassButton(symbol: "checkmark", size: 52, tint: s.items.isEmpty ? .white.opacity(0.35) : Palette.income, label: String(localized: "Записать покупку")) {
                if !s.items.isEmpty { confirmFinish = true }
            }
        }
        .padding(.horizontal, DS.s16).padding(.top, DS.s8)
    }

    // MARK: Найти

    private func toFindSection(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(String(localized: "Найти · \(s.toFind.count)")).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
            ForEach(s.toFind, id: \.self) { n in
                HStack(spacing: DS.s14) {
                    Button {
                        // Нашли: цену берём прошлую, а если её нет — спросим.
                        if let last = PriceBook.last(n, in: past) { moveToCart(n, price: last) }
                        else { pricingValue = nil; pricing = n }
                    } label: {
                        Circle().strokeBorder(.white.opacity(0.35), lineWidth: 2).frame(width: 30, height: 30)
                    }
                    .accessibilityLabel(Text(String(localized: "Нашёл «\(n)»")))
                    Text(n).font(.title3).foregroundStyle(.white)
                    Spacer()
                    if let last = PriceBook.last(n, in: past) {
                        Text("≈ " + Money.format(last, d.base)).font(.subheadline).monospacedDigit().foregroundStyle(.white.opacity(0.45))
                    }
                }
                .padding(.vertical, DS.s8)
                .contentShape(Rectangle())
                .swipeToDelete { s.toFind.removeAll { $0 == n } }
            }
        }
    }

    // MARK: Корзина

    private func cartSection(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            HStack {
                Text(String(localized: "В корзине · \(s.items.reduce(0) { $0 + $1.qty })")).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.55))
                Spacer()
                Text(Money.format(total, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.white.opacity(0.8))
            }
            ForEach($s.items) { $it in
                HStack(spacing: DS.s14) {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 30)).foregroundStyle(Palette.income)
                        .onTapGesture { back(it) }
                        .accessibilityLabel(Text(String(localized: "Вернуть в «Найти»")))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(it.name).font(.title3).foregroundStyle(.white).lineLimit(1)
                        if let last = PriceBook.last(it.name, in: past), abs(it.price - last) >= 0.01, it.price > 0 {
                            Text((it.price > last ? "▲ " : "▼ ") + Money.format(abs(it.price - last), d.base))
                                .font(.caption).monospacedDigit().lineLimit(1)
                                .accessibilityLabel(Text((it.price > last ? "+" : "−") + Money.format(abs(it.price - last), d.base) + " " + String(localized: "с прошлого раза")))
                                .foregroundStyle(it.price > last ? Palette.coral : Palette.income)
                        }
                    }
                    Spacer()
                    // Количество — короткими кнопками, без степпера.
                    HStack(spacing: 0) {
                        qtyButton("minus") { if it.qty > 1 { it.qty -= 1 } else { remove(it) } }
                        Text("\(it.qty)").font(.subheadline.weight(.semibold)).monospacedDigit().frame(minWidth: 22)
                        qtyButton("plus") { it.qty += 1 }
                    }
                    .foregroundStyle(.white)
                    .background(Capsule().fill(.white.opacity(0.08)))
                    Text(it.price > 0 ? Money.format(it.price * Double(it.qty), d.base) : String(localized: "цена?"))
                        .font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(it.price > 0 ? .white : Palette.amber)
                        .frame(minWidth: 72, alignment: .trailing)
                        .onTapGesture { pricingValue = it.price > 0 ? it.price : nil; reprice(it) }
                }
                .padding(.vertical, DS.s8)
                .swipeToDelete { remove(it) }
            }
        }
    }

    private func qtyButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Image(systemName: symbol).font(.caption.weight(.bold)).frame(width: 30, height: 30)
        }
        .accessibilityLabel(Text(symbol == "plus" ? String(localized: "Больше") : String(localized: "Меньше")))
    }

    private func emptyState(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s14) {
            Text(String(localized: "Напишите, что купить, или наведите камеру на ценник. С ценой — сразу в корзину, без цены — в «Найти»."))
                .font(.subheadline).foregroundStyle(.white.opacity(0.6))
            if let typical = PriceBook.typical(past) {
                Label(String(localized: "Обычный поход — \(Money.format(typical, d.base))"), systemImage: "cart")
                    .font(.subheadline).foregroundStyle(.white.opacity(0.7))
            }
            if let infl = PriceBook.inflation(past) {
                Label(infl.pct >= 0 ? String(localized: "Ваша корзина подорожала на \((Double(infl.pct) / 100).formatted(.percent)) (товаров: \(infl.count))")
                      : String(localized: "Ваша корзина подешевела на \((Double(-infl.pct) / 100).formatted(.percent)) (товаров: \(infl.count))"), systemImage: "chart.line.uptrend.xyaxis")
                    .font(.subheadline).foregroundStyle(infl.pct > 0 ? Palette.coral : Palette.income)
            }
            if !past.isEmpty {
                Text(String(localized: "Прошлые походы")).font(.subheadline.weight(.semibold)).foregroundStyle(.white.opacity(0.55)).padding(.top, DS.s8)
                ForEach(past.prefix(4)) { p in
                    Button {
                        withAnimation(.snappy) { s.toFind = p.items.map(\.name); s.merchant = p.merchant }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(p.merchant.isEmpty ? DayFormat.chip(p.date) : "\(p.merchant) · \(DayFormat.chip(p.date))").foregroundStyle(.white)
                                Text(p.items.map(\.name).joined(separator: ", ")).font(.caption).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                            }
                            Spacer()
                            Label(String(localized: "Повторить"), systemImage: "arrow.counterclockwise").font(.caption.weight(.semibold)).foregroundStyle(Palette.blue)
                        }
                        .padding(DS.s12)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(.white.opacity(0.06)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Низ: частые товары и строка ввода

    @ViewBuilder private func suggestions(_ d: AppData) -> some View {
        let have = Set(s.items.map(\.name) + s.toFind)
        let counts = Dictionary(grouping: past.flatMap(\.items), by: \.name).mapValues(\.count)
        let frequent = counts.filter { $0.value >= 2 && !have.contains($0.key) }.sorted { $0.value > $1.value }.prefix(8).map(\.key)
        let typed = text.trimmingCharacters(in: .whitespaces)
        let matches = typed.count >= 2 ? Array(Set(past.flatMap(\.items).map(\.name)).filter { $0.localizedCaseInsensitiveContains(typed) && !have.contains($0) }.prefix(6)) : []
        let chips = typed.isEmpty ? Array(frequent) : matches
        if !chips.isEmpty {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.s8) {
                    ForEach(chips, id: \.self) { n in
                        Button {
                            text = ""
                            withAnimation(.snappy) { s.toFind.append(n) }
                        } label: {
                            Label(n, systemImage: "plus").font(.subheadline.weight(.semibold))
                                .padding(.horizontal, DS.s12).frame(minHeight: 34)
                                .background(Capsule().fill(.white.opacity(0.1))).foregroundStyle(.white)
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .padding(.horizontal, DS.s16)
            }
            .padding(.bottom, DS.s8)
        }
    }

    private func composer(_ d: AppData) -> some View {
        HStack(spacing: DS.s10) {
            if DataScannerViewController.isSupported {
                Button { scanning = true } label: {
                    Image(systemName: "text.viewfinder").font(.title3).foregroundStyle(Palette.blue).frame(width: 40, height: 40)
                }
                .accessibilityLabel(Text(String(localized: "Сканировать ценник")))
            }
            TextField(String(localized: "Добавить товар"), text: $text)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit(submit)
                .foregroundStyle(.white)
            Divider().frame(height: 28).overlay(.white.opacity(0.15))
            TextField(Money.symbol(d.base), value: $price, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
                .monospacedDigit()
                .foregroundStyle(.white)
            Button(action: submit) {
                Image(systemName: "arrow.up").font(.headline.weight(.bold))
                    .foregroundStyle(canSubmit ? Palette.onControl : .white.opacity(0.4))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(canSubmit ? Palette.control : .white.opacity(0.1)))
            }
            .disabled(!canSubmit)
            .accessibilityLabel(Text(String(localized: "Добавить")))
        }
        .padding(.leading, DS.s12).padding(.trailing, 6).padding(.vertical, 6)
        .background(Capsule().fill(Color(hex: 0x1C232B)))
        .padding(.horizontal, DS.s16).padding(.bottom, DS.s8)
    }

    private var canSubmit: Bool { !text.trimmingCharacters(in: .whitespaces).isEmpty || (price ?? 0) > 0 }

    /// «молоко 6,49» тоже понимаем: цена в конце строки отделяется сама.
    private func submit() {
        var name = text.trimmingCharacters(in: .whitespaces)
        var p = price ?? 0
        if p == 0, let r = name.range(of: #"\s(\d+(?:[.,]\d{1,2})?)$"#, options: .regularExpression) {
            p = Double(name[r].trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? 0
            name = String(name[..<r.lowerBound])
        }
        guard !name.isEmpty || p > 0 else { return }
        text = ""; price = nil
        if p > 0 { add(name: name.isEmpty ? String(localized: "Товар") : name, price: p) }
        else if !s.toFind.contains(name) { withAnimation(.snappy) { s.toFind.append(name) } }
        Haptic.success()
    }

    // MARK: Действия

    private func add(name: String, price p: Double) {
        let item = CartItem(name: name, price: p)
        if let last = PriceBook.last(name, in: past), p > last * 5 { doubtful = item; return }
        withAnimation(.snappy) {
            s.toFind.removeAll { PriceBook.norm($0) == PriceBook.norm(name) }
            if let i = s.items.firstIndex(where: { PriceBook.norm($0.name) == PriceBook.norm(name) && abs($0.price - p) < 0.01 }) { s.items[i].qty += 1 }
            else { s.items.insert(item, at: 0) }
        }
    }

    private func moveToCart(_ n: String, price p: Double) {
        withAnimation(.snappy) {
            s.toFind.removeAll { $0 == n }
            s.items.insert(CartItem(name: n, price: p), at: 0)
        }
        Haptic.success()
    }

    private func reprice(_ it: CartItem) {
        // Переиспользуем окно цены: сохраним как «найти», потом обратно в корзину с новой ценой.
        remove(it)
        pricing = it.name
    }

    private func back(_ it: CartItem) {
        withAnimation(.snappy) {
            s.items.removeAll { $0.id == it.id }
            if !s.toFind.contains(it.name) { s.toFind.insert(it.name, at: 0) }
        }
    }

    private func remove(_ it: CartItem) { withAnimation(.snappy) { s.items.removeAll { $0.id == it.id } } }

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let saved = ShopSession.load() { s = saved }
        else {
            s.limit = store.data.settings.shoppingBudget
            s.toFind = store.data.settings.shoppingList
        }
        #if DEBUG
        if DebugFlags.args.contains("-shop-sample") {
            s = ShopSession(items: [CartItem(name: "Lapte 1,5%", price: 6.49, qty: 2), CartItem(name: "Paine", price: 3.20), CartItem(name: "Brânză", price: 18.90)],
                            toFind: ["Mere", "Cafea", "Ulei"], limit: 100, merchant: "Lidl", started: Date().addingTimeInterval(-18 * 60))
            let day = 86_400.0
            past = [ShopTrip(date: Date().addingTimeInterval(-7 * day), merchant: "Lidl", items: [CartItem(name: "Lapte 1,5%", price: 6.19), CartItem(name: "Paine", price: 3.20), CartItem(name: "Mere", price: 9.40), CartItem(name: "Cafea", price: 21.50)]),
                    ShopTrip(date: Date().addingTimeInterval(-14 * day), merchant: "Lidl", items: [CartItem(name: "Brânză", price: 17.90), CartItem(name: "Paine", price: 3.10), CartItem(name: "Oua", price: 12.80)]),
                    ShopTrip(date: Date().addingTimeInterval(-21 * day), merchant: "Lidl", items: [CartItem(name: "Lapte 1,5%", price: 5.99), CartItem(name: "Mere", price: 8.50), CartItem(name: "Oua", price: 12.40)])]
        }
        if DebugFlags.args.contains("-shop-budget") { padValue = s.limit ?? 0; budgetPad = true }
        #endif
    }

    private func finish() {
        let d = store.data
        var t = Txn(kind: .expense, amount: (total * 100).rounded() / 100, currency: d.base, accountID: d.defaultAccount?.id, merchant: s.merchant, source: .shopping)
        t.note = s.items.map { $0.qty > 1 ? "\($0.name) ×\($0.qty)" : $0.name }.joined(separator: ", ")
        t.categoryID = (s.merchant.isEmpty ? nil : d.rule(for: s.merchant)?.categoryID ?? d.matchCategory(s.merchant)?.id) ?? "food"
        store.save(t, isNew: true)
        ShopTrip.add(ShopTrip(date: Date(), merchant: s.merchant, items: s.items))
        // Цены попадают и в «Цены товаров».
        let items = s.items, shop = s.merchant
        store.change { $0.logPrices(items.map { ($0.name, $0.price) }, merchant: shop, currency: d.base, date: Date()) }
        let bought = Set(s.items.map { PriceBook.norm($0.name) })
        let left = s.toFind
        store.updateSettings { st in
            st.shoppingBudget = s.limit
            st.shoppingList = st.shoppingList.filter { !bought.contains(PriceBook.norm($0)) } + left.filter { !st.shoppingList.contains($0) }
        }
        LiveShopping.end()
        ShopSession.clear()
        store.show(String(localized: "Покупка записана"))
        dismiss()
    }

    private func cancelTrip() {
        LiveShopping.end()
        ShopSession.clear()
        dismiss()
    }
}

// MARK: - Бюджет на поход: своя клавиатура

private struct ShopBudgetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var value: Double
    var currency: String
    var typical: Double?
    var onDone: () -> Void
    @State private var text = ""

    private static let sep = Locale.current.decimalSeparator ?? ","
    private var parsed: Double { Double(text.replacingOccurrences(of: Self.sep, with: ".")) ?? 0 }

    var body: some View {
        VStack(spacing: DS.s16) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(String(localized: "Бюджет на этот поход")).font(.headline)
                Spacer()
                GlassButton(symbol: "checkmark", tint: Palette.blue, label: String(localized: "Готово")) { value = parsed; onDone(); dismiss() }
            }
            Spacer(minLength: 0)
            Image(systemName: "basket.fill").font(.system(size: 34)).foregroundStyle(Palette.amber)
                .frame(width: 80, height: 80).background(Circle().fill(Palette.amber.opacity(0.15)))
            Text(parsed > 0 ? Money.format(parsed, currency) : String(localized: "Без лимита"))
                .font(.system(size: 64, weight: .bold, design: .rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.4)
                .contentTransition(.numericText()).animation(.snappy(duration: 0.2), value: text)
                .foregroundStyle(parsed > 0 ? Palette.ink : Palette.muted)
            Text(String(localized: "Только для этого похода. Пусто — без лимита."))
                .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
            // Быстрые суммы: обычный поход и круглые числа.
            HStack(spacing: DS.s8) {
                ForEach(quick, id: \.self) { v in
                    Button { text = plain(v) } label: {
                        Text(Money.short(v, currency)).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, DS.s12).frame(minHeight: 36)
                            .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            Spacer(minLength: 0)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", Self.sep, "0", "⌫"], id: \.self) { k in
                    Button { tap(k) } label: {
                        Group { if k == "⌫" { Image(systemName: "delete.left") } else { Text(k) } }
                            .font(.system(.title, design: .rounded).weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 58)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.08)))
                            .foregroundStyle(Palette.ink)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(Text(k == "⌫" ? String(localized: "Стереть") : k))
                }
            }
            .sensoryFeedback(.selection, trigger: text)
        }
        .padding(DS.s16)
        .background(Palette.bg.ignoresSafeArea())
        .onAppear { text = value > 0 ? plain(value) : "" }
    }

    private var quick: [Double] {
        var out: [Double] = []
        if let t = typical, t > 0 { out.append((t / 5).rounded(.up) * 5) }
        for v in [50.0, 100, 200] where !out.contains(v) { out.append(v) }
        return Array(out.prefix(4))
    }

    private func plain(_ v: Double) -> String {
        (v.rounded() == v ? String(Int(v)) : String(format: "%.2f", v)).replacingOccurrences(of: ".", with: Self.sep)
    }

    private func tap(_ k: String) {
        switch k {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case Self.sep: if !text.contains(Self.sep) { text = (text.isEmpty ? "0" : text) + Self.sep }
        default:
            if let r = text.range(of: Self.sep), text[r.upperBound...].count >= 2 { return }
            if text.count >= 8 { return }
            text = text == "0" ? k : text + k
        }
    }
}

// MARK: - Свайп влево — удалить (вне List)

private struct SwipeToDelete: ViewModifier {
    var onDelete: () -> Void
    @State private var dx: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .offset(x: dx)
            .background(alignment: .trailing) {
                Image(systemName: "trash.fill").foregroundStyle(Palette.coral).padding(.trailing, DS.s8)
                    .opacity(dx < -30 ? 1 : 0)
            }
            .gesture(DragGesture(minimumDistance: 20)
                .onChanged { v in if v.translation.width < 0 { dx = v.translation.width } }
                .onEnded { v in
                    if v.translation.width < -100 { Haptic.warning(); onDelete() }
                    withAnimation(.snappy) { dx = 0 }
                })
            .accessibilityAction(named: Text(String(localized: "Удалить")), onDelete)
    }
}

private extension View {
    func swipeToDelete(_ action: @escaping () -> Void) -> some View { modifier(SwipeToDelete(onDelete: action)) }
}
