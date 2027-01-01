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
    @State private var receipt: ShopTrip?
    @FocusState private var focused: Bool

    private var total: Double { s.items.reduce(0) { $0 + $1.price * Double($1.qty) } }

    var body: some View {
        let d = store.data
        VStack(spacing: 0) {
            topBar(d)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    hero(d)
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
        // Как у остальных разделов: холодный свет магазина в шапке.
        .backdrop(Palette.blue)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: load)
        .onChange(of: s.items) { _, list in
            s.save()
            LiveShopping.update(total: total, count: list.reduce(0) { $0 + $1.qty }, limit: s.limit, merchant: s.merchant, currency: d.base)
        }
        .onChange(of: s.toFind) { _, _ in s.save() }
        .onChange(of: s.limit) { _, _ in s.save() }
        .sheet(isPresented: $budgetPad) {
            ShopBudgetSheet(value: $padValue, currency: d.base, typical: PriceBook.typical(past), cart: total) {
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
        // Сканер ценников — лист на пол-экрана: корзина остаётся видна под ним.
        .sheet(isPresented: $scanning) {
            VStack(spacing: DS.s12) {
                HStack {
                    TorchButton()
                    Spacer()
                    Text(String(localized: "Наведите на ценник")).font(.headline)
                    Spacer()
                    GlassButton(symbol: "xmark") { scanning = false }
                }
                PriceScanner { name, p in add(name: name, price: p) }
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(.white.opacity(0.25)))
                Text(String(localized: "В корзине \(s.items.count) · \(Money.format(total, store.data.base))"))
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .padding(.horizontal, DS.s16).frame(height: 36).glass(Capsule())
                    .contentTransition(.numericText())
            }
            .padding(DS.s16)
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
        }
    }

    // MARK: Верх: свернуть · где и сколько идём · меню

    private func topBar(_ d: AppData) -> some View {
        HStack(spacing: DS.s12) {
            GlassButton(symbol: "chevron.down", label: String(localized: "Свернуть")) { dismiss() }
            Spacer(minLength: 0)
            VStack(spacing: DS.s4) {
                Text(s.merchant.isEmpty ? String(localized: "Поход в магазин") : s.merchant)
                    .font(.headline).foregroundStyle(Palette.ink).lineLimit(1)
                TimelineView(.periodic(from: .now, by: 60)) { ctx in
                    let mins = max(1, Int(ctx.date.timeIntervalSince(s.started) / 60))
                    // Долгий поход — в часах или днях, а не «8 294 мин».
                    StatusPill(text: mins < 60 ? String(localized: "Идёт · \(mins) мин")
                               : mins < 1440 ? String(localized: "Идёт · \(mins / 60) ч")
                               : String(localized: "Идёт · \(mins / 1440) дн."), tint: Palette.blue, live: true)
                }
            }
            Spacer(minLength: 0)
            Menu {
                Button { if !s.items.isEmpty { confirmFinish = true } } label: { Label(String(localized: "Записать покупку"), systemImage: "checkmark") }
                    .disabled(s.items.isEmpty)
                Button { padValue = s.limit ?? 0; budgetPad = true } label: { Label(String(localized: "Лимит на поход"), systemImage: "gauge.with.needle") }
                Button(role: .destructive) { cancelTrip() } label: { Label(String(localized: "Отменить поход"), systemImage: "xmark") }
            } label: {
                Image(systemName: "ellipsis").font(.headline).foregroundStyle(Palette.ink)
                    .frame(width: 44, height: 44).glass(Circle())
            }
            .accessibilityLabel(Text(String(localized: "Ещё")))
        }
        .padding(.horizontal, DS.s16).padding(.top, DS.s8)
    }

    // MARK: Корзина-герой: шкала лимита и сумма

    private func hero(_ d: AppData) -> some View {
        let count = s.items.reduce(0) { $0 + $1.qty }
        let left = s.limit.map { $0 - total }
        let over = (left ?? 0) < 0
        let tint = over ? Palette.coral : Palette.blue
        return VStack(alignment: .leading, spacing: DS.s16) {
            HStack(spacing: DS.s16) {
                ZStack {
                    TickRing(progress: s.limit.map { $0 > 0 ? total / $0 : 0 } ?? 0, ticks: 44, tint: tint, length: 9)
                    if let l = s.limit, l > 0 {
                        VStack(spacing: 0) {
                            Text((total / l).formatted(.percent.precision(.fractionLength(0))))
                                .font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(over ? Palette.coral : Palette.ink)
                                .contentTransition(.numericText())
                            Text(String(localized: "лимита")).font(.caption2).foregroundStyle(Palette.muted)
                        }
                    } else {
                        Image(systemName: "cart").font(.title2).foregroundStyle(Palette.muted)
                    }
                }
                .frame(width: 92, height: 92)
                VStack(alignment: .leading, spacing: DS.s6) {
                    Eyebrow(count > 0 ? String(localized: "В корзине · \(count) шт.") : String(localized: "Корзина пуста"))
                    BigAmount(value: total, currency: d.base, size: 38).moneyPrivacy(store.hide)
                    Button { padValue = s.limit ?? 0; budgetPad = true } label: {
                        HStack(spacing: 4) {
                            if let l = s.limit, let left {
                                Text(over ? String(localized: "Сверх лимита на \(Money.format(-left, d.base))")
                                          : String(localized: "Осталось \(Money.format(left, d.base)) из \(Money.format(l, d.base))"))
                                    .foregroundStyle(over ? Palette.coral : Palette.muted)
                            } else {
                                Text(String(localized: "Задать лимит")).foregroundStyle(Palette.ink)
                            }
                            Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Palette.muted)
                        }
                        .font(.subheadline).monospacedDigit().lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
            }
            if !s.items.isEmpty {
                PrimaryButton(title: String(localized: "Записать · \(Money.format(total, d.base))")) { confirmFinish = true }
                    // Диалог у самой кнопки — всплывает под ней, а не внизу экрана.
                    .confirmationDialog(String(localized: "Записать покупку · \(Money.format(total, d.base))"), isPresented: $confirmFinish, titleVisibility: .visible) {
            Button(String(localized: "Записать")) { finish() }
            Button(String(localized: "Отменить поход"), role: .destructive) { cancelTrip() }
        } message: {
            if !s.toFind.isEmpty { Text(String(localized: "Не найдено: \(s.toFind.count) — останутся в списке покупок.")) }
        }
            }
        }
        .card(tint: tint)
        .sensoryFeedback(.warning, trigger: over) { !$0 && $1 }
    }

    // MARK: Найти

    private func toFindSection(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeader(symbol: "magnifyingglass", title: String(localized: "Найти"), tint: Palette.amber) {
                Text("\(s.toFind.count)").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
            }
            .padding(.bottom, DS.s6)
            ForEach(Array(s.toFind.enumerated()), id: \.element) { i, n in
                if i > 0 { Divider().opacity(0.3).padding(.leading, 46) }
                HStack(spacing: DS.s14) {
                    Button {
                        // Нашли: цену берём прошлую, а если её нет — спросим.
                        if let last = PriceBook.last(n, in: past) { moveToCart(n, price: last) }
                        else { pricingValue = nil; pricing = n }
                    } label: {
                        Circle().strokeBorder(Palette.ink.opacity(0.3), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                            .frame(width: 30, height: 30)
                            .overlay(Image(systemName: "plus").font(.caption2.weight(.bold)).foregroundStyle(Palette.muted))
                    }
                    .accessibilityLabel(Text(String(localized: "Нашёл «\(n)»")))
                    Text(n).font(.body).foregroundStyle(Palette.ink).lineLimit(1)
                    Spacer()
                    if let last = PriceBook.last(n, in: past) {
                        Text("≈ " + Money.format(last, d.base)).font(.subheadline).monospacedDigit().foregroundStyle(Palette.muted)
                    }
                }
                .padding(.vertical, DS.s10)
                .contentShape(Rectangle())
                .swipeToDelete { s.toFind.removeAll { $0 == n } }
            }
        }
        .card()
    }

    // MARK: Корзина

    private func cartSection(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            CardHeader(symbol: "basket.fill", title: String(localized: "В корзине"), tint: Palette.income) {
                Text("\(s.items.reduce(0) { $0 + $1.qty })").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted)
            }
            .padding(.bottom, DS.s6)
            ForEach(Array($s.items.enumerated()), id: \.element.id) { i, $it in
                if i > 0 { Divider().opacity(0.3).padding(.leading, 46) }
                HStack(spacing: DS.s12) {
                    Button { back(it) } label: {
                        ZStack {
                            IconPlate(tint: Palette.income)
                            Text(String(it.name.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(Palette.ink)
                        }
                        .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(String(localized: "Вернуть в «Найти»")))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(it.name).font(.body).foregroundStyle(Palette.ink).lineLimit(1)
                        if let last = PriceBook.last(it.name, in: past), abs(it.price - last) >= 0.01, it.price > 0 {
                            Text((it.price > last ? "▲ " : "▼ ") + Money.format(abs(it.price - last), d.base))
                                .font(.caption).monospacedDigit().lineLimit(1)
                                .accessibilityLabel(Text((it.price > last ? "+" : "−") + Money.format(abs(it.price - last), d.base) + " " + String(localized: "с прошлого раза")))
                                .foregroundStyle(it.price > last ? Palette.coral : Palette.income)
                        }
                    }
                    Spacer(minLength: DS.s4)
                    // Количество — короткими кнопками, без степпера.
                    HStack(spacing: 0) {
                        qtyButton("minus") { if it.qty > 1 { it.qty -= 1 } else { remove(it) } }
                        Text("\(it.qty)").font(.subheadline.weight(.semibold)).monospacedDigit().frame(minWidth: 20)
                        qtyButton("plus") { it.qty += 1 }
                    }
                    .foregroundStyle(Palette.ink)
                    .background(Capsule().fill(Palette.ink.opacity(0.07)))
                    Text(it.price > 0 ? Money.format(it.price * Double(it.qty), d.base) : String(localized: "цена?"))
                        .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(it.price > 0 ? Palette.ink : Palette.amber)
                        .frame(minWidth: 64, alignment: .trailing)
                        .onTapGesture { pricingValue = it.price > 0 ? it.price : nil; reprice(it) }
                }
                .padding(.vertical, DS.s8)
                .swipeToDelete { remove(it) }
            }
        }
        .card()
    }

    private func qtyButton(_ symbol: String, _ action: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { action() } } label: {
            Image(systemName: symbol).font(.caption.weight(.bold)).frame(width: 30, height: 30)
        }
        .accessibilityLabel(Text(symbol == "plus" ? String(localized: "Больше") : String(localized: "Меньше")))
    }

    private func emptyState(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s16) {
            if let last = past.first { lastTripCard(last, d) } else { blankPlan }
            if !past.isEmpty { tripsTimeline(d) }
            VStack(alignment: .leading, spacing: DS.s10) {
                Label(String(localized: "Напишите, что купить, или наведите камеру на ценник. С ценой — сразу в корзину, без цены — в «Найти»."), systemImage: "lightbulb")
                    .font(.subheadline).foregroundStyle(Palette.muted)
                if let infl = PriceBook.inflation(past) {
                    Label(infl.pct >= 0 ? String(localized: "Ваша корзина подорожала на \((Double(infl.pct) / 100).formatted(.percent)) (товаров: \(infl.count))")
                          : String(localized: "Ваша корзина подешевела на \((Double(-infl.pct) / 100).formatted(.percent)) (товаров: \(infl.count))"), systemImage: "chart.line.uptrend.xyaxis")
                        .font(.subheadline).foregroundStyle(infl.pct > 0 ? Palette.coral : Palette.income)
                }
            }
            .padding(.horizontal, DS.s4)
        }
        .sheet(item: $receipt) { t in TripReceipt(trip: t, currency: d.base).presentationDetents([.medium, .large]) }
    }

    /// Пустой план без истории: пунктирная корзина и примеры, которые можно подставить одним касанием.
    private var blankPlan: some View {
        VStack(spacing: DS.s14) {
            ZStack {
                Circle().strokeBorder(Palette.ink.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                    .frame(width: 104, height: 104)
                Image(systemName: "basket").font(.system(size: 40, weight: .light)).foregroundStyle(Palette.muted)
                Image(systemName: "sparkle").font(.title3).foregroundStyle(Palette.amber).offset(x: 38, y: -36)
            }
            .padding(.top, DS.s8)
            VStack(spacing: DS.s6) {
                Text(String(localized: "Список пока чистый")).font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
                Text(String(localized: "Пишите как удобно — количество и цену разберу сам.")).font(.subheadline).foregroundStyle(Palette.muted)
                    .multilineTextAlignment(.center)
            }
            ViewThatFits {
                HStack(spacing: DS.s8) { examples }
                VStack(spacing: DS.s8) { examples }
            }
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    @ViewBuilder private var examples: some View {
        ForEach([String(localized: "2× яйца"), String(localized: "хлеб 1,20"), String(localized: "молоко 2 шт")], id: \.self) { ex in
            Button { text = ex } label: {
                Text(ex).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                    .padding(.horizontal, DS.s12).frame(height: 34).glass(Capsule())
            }
            .buttonStyle(PressStyle())
        }
    }

    /// Последний поход: сумма, сравнение с обычным, повторить или посмотреть чек.
    private func lastTripCard(_ t: ShopTrip, _ d: AppData) -> some View {
        let typical = PriceBook.typical(past)
        let diff = typical.map { t.total - $0 }
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Eyebrow(String(localized: "Прошлый поход"))
                Spacer()
                Text((t.merchant.isEmpty ? "" : t.merchant + " · ") + DayFormat.chip(t.date)).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
            }
            HStack(alignment: .firstTextBaseline) {
                BigAmount(value: t.total, currency: d.base, size: 40).moneyPrivacy(store.hide)
                Spacer()
                Text(String(localized: "\(t.items.reduce(0) { $0 + $1.qty }) шт.")).font(.subheadline).foregroundStyle(Palette.muted)
            }
            if let diff, abs(diff) >= 0.01, past.count > 1 {
                StatusPill(text: diff > 0 ? String(localized: "Дороже обычного на \(Money.format(diff, d.base))")
                                          : String(localized: "Дешевле обычного на \(Money.format(-diff, d.base))"),
                           tint: diff > 0 ? Palette.coral : Palette.income)
            }
            HStack(spacing: DS.s10) {
                Button {
                    withAnimation(.snappy) { s.toFind = t.items.map(\.name); s.merchant = t.merchant }
                } label: { pill(String(localized: "Повторить список"), "arrow.counterclockwise", filled: true) }
                Button { receipt = t } label: { pill(String(localized: "Чек"), "list.bullet.rectangle", filled: false) }
            }
            .buttonStyle(PressStyle())
        }
        .card(tint: Palette.blue)
    }

    private func pill(_ title: String, _ symbol: String, filled: Bool) -> some View {
        Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
            .padding(.horizontal, DS.s14).frame(minHeight: 40)
            .frame(maxWidth: filled ? .infinity : nil)
            .foregroundStyle(filled ? Palette.onControl : Palette.ink)
            .background(Capsule().fill(filled ? Palette.control : Palette.ink.opacity(0.07)))
    }

    /// Походы по месяцам: каждый — столбик-«чек», высота относительно обычного похода; дороже обычного — коралл.
    private func tripsTimeline(_ d: AppData) -> some View {
        let cal = Cal.current
        let typical = PriceBook.typical(past) ?? past.map(\.total).max() ?? 1
        let groups = Dictionary(grouping: past) { cal.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
        let months = groups.keys.sorted(by: >)
        let top = max(typical * 1.6, past.map(\.total).max() ?? typical)
        return VStack(alignment: .leading, spacing: DS.s14) {
            CardHeader(symbol: "chart.bar.xaxis", title: String(localized: "Походы"), tint: Palette.blue) {
                Text(String(localized: "обычно \(Money.short(typical, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            }
            ForEach(months, id: \.self) { m in
                let trips = (groups[m] ?? []).sorted { $0.date < $1.date }
                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text(m.formatted(.dateTime.month(.wide))).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Spacer()
                        Text(Money.format(trips.reduce(0) { $0 + $1.total }, d.base)).font(.subheadline).monospacedDigit().foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .bottom, spacing: DS.s10) {
                            ForEach(trips) { t in
                                Button { receipt = t } label: { tripBar(t, scale: top, typical: typical, d) }.buttonStyle(PressStyle())
                            }
                            if m == months.first {
                                Button { focused = true } label: {
                                    VStack(spacing: DS.s6) {
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .strokeBorder(Palette.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                                            .frame(width: 44, height: 90)
                                            .overlay(Image(systemName: "plus").font(.headline).foregroundStyle(Palette.muted))
                                        Text(String(localized: "Новый")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                                        Text(" ").font(.caption2)
                                    }
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                }
            }
            Text(String(localized: "Пунктир — обычный поход. Нажмите на столбик, чтобы открыть чек."))
                .font(.caption).foregroundStyle(Palette.muted)
        }
        .card()
    }

    private func tripBar(_ t: ShopTrip, scale: Double, typical: Double, _ d: AppData) -> some View {
        let h: CGFloat = 120
        let over = t.total > typical * 1.05
        return VStack(spacing: DS.s6) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.ink.opacity(0.06)).frame(width: 44, height: h)
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: [(over ? Palette.coral : Palette.blue).opacity(0.55), over ? Palette.coral : Palette.blue], startPoint: .top, endPoint: .bottom))
                    .frame(width: 44, height: max(10, h * CGFloat(min(1, t.total / max(scale, 1)))))
                // Отметка обычного похода.
                Rectangle().fill(Palette.ink.opacity(0.45)).frame(width: 52, height: 1)
                    .offset(y: -h * CGFloat(min(1, typical / max(scale, 1))))
                    .mask(HStack(spacing: 3) { ForEach(0..<9, id: \.self) { _ in Rectangle().frame(width: 3) } })
            }
            .frame(height: h)
            Text(Money.short(t.total, d.base)).font(.caption2.weight(.semibold)).monospacedDigit()
                .foregroundStyle(over ? Palette.coral : Palette.ink).moneyPrivacy(store.hide)
            Text(t.date.formatted(.dateTime.day().month(.abbreviated))).font(.caption2).foregroundStyle(Palette.muted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(DayFormat.chip(t.date)), \(Money.format(t.total, d.base))"))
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
                                .background(Capsule().fill(Palette.ink.opacity(0.1))).foregroundStyle(Palette.ink)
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
                .foregroundStyle(Palette.ink)
            Divider().frame(height: 28).overlay(Palette.ink.opacity(0.15))
            TextField(Money.symbol(d.base), value: $price, format: .number)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(width: 70)
                .monospacedDigit()
                .foregroundStyle(Palette.ink)
            Button(action: submit) {
                Image(systemName: "arrow.up").font(.headline.weight(.bold))
                    .foregroundStyle(canSubmit ? Palette.onControl : Palette.ink.opacity(0.4))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(canSubmit ? Palette.control : Palette.ink.opacity(0.1)))
            }
            .disabled(!canSubmit)
            .accessibilityLabel(Text(String(localized: "Добавить")))
        }
        .padding(.leading, DS.s12).padding(.trailing, 6).padding(.vertical, 6)
        .background(Capsule().fill(.surface).shadow(color: .black.opacity(0.12), radius: 12, y: 4))
        .overlay(Capsule().strokeBorder(Palette.ink.opacity(0.08), lineWidth: 1))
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
        let (q, clean) = ShopQty.split(name)
        if p > 0 { add(name: clean.isEmpty ? String(localized: "Товар") : clean, price: p, qty: q) }
        else {
            let label = q > 1 ? "\(q)× \(clean)" : clean
            if !s.toFind.contains(label) { withAnimation(.snappy) { s.toFind.append(label) } }
        }
        Haptic.success()
    }

    // MARK: Действия

    private func add(name: String, price p: Double, qty: Int = 1) {
        let item = CartItem(name: name, price: p, qty: qty)
        if let last = PriceBook.last(name, in: past), p > last * 5 { doubtful = item; return }
        withAnimation(.snappy) {
            s.toFind.removeAll { PriceBook.norm($0) == PriceBook.norm(name) }
            if let i = s.items.firstIndex(where: { PriceBook.norm($0.name) == PriceBook.norm(name) && abs($0.price - p) < 0.01 }) { s.items[i].qty += qty }
            else { s.items.insert(item, at: 0) }
        }
    }

    private func moveToCart(_ n: String, price p: Double) {
        withAnimation(.snappy) {
            s.toFind.removeAll { $0 == n }
            let (q, clean) = ShopQty.split(n)
            s.items.insert(CartItem(name: clean, price: p, qty: q), at: 0)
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

// MARK: - Лимит на поход: общая клавиатура приложения

private struct ShopBudgetSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var value: Double
    var currency: String
    var typical: Double?
    var cart: Double
    var onDone: () -> Void
    @State private var text = ""

    private var parsed: Double { NumberPad.value(text) }

    var body: some View {
        VStack(spacing: DS.s14) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(String(localized: "Лимит на поход")).font(.headline)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            Spacer(minLength: 0)
            Eyebrow(String(localized: "Готов потратить"))
            Group {
                if parsed > 0 { BigAmount(value: parsed, currency: currency, size: 60, roll: false) }
                else { Text(String(localized: "Без лимита")).font(.system(size: 44, weight: .bold, design: .rounded)).foregroundStyle(Palette.muted) }
            }
            .frame(height: 76)
            // Что станет: корзина на шкале лимита, а без корзины — сравнение с обычным походом.
            VStack(spacing: DS.s8) {
                if parsed > 0, cart > 0 {
                    RulerBar(fraction: cart / parsed).frame(height: 6)
                    Text(cart <= parsed ? String(localized: "Станет: останется \(Money.format(parsed - cart, currency))")
                                        : String(localized: "Станет: сверх на \(Money.format(cart - parsed, currency))"))
                        .foregroundStyle(cart <= parsed ? Palette.muted : Palette.coral)
                } else if let t = typical, t > 0 {
                    Text(parsed > 0 ? (parsed >= t ? String(localized: "Обычный поход — \(Money.format(t, currency)), запас есть")
                                                   : String(localized: "Обычный поход — \(Money.format(t, currency)), будет впритык"))
                                    : String(localized: "Обычный поход — \(Money.format(t, currency))"))
                        .foregroundStyle(Palette.muted)
                } else {
                    Text(String(localized: "Только на этот поход. Общий бюджет не меняется.")).foregroundStyle(Palette.muted)
                }
            }
            .font(.subheadline).monospacedDigit().multilineTextAlignment(.center)
            .padding(.horizontal, DS.s24)
            HStack(spacing: DS.s8) {
                ForEach(quick, id: \.self) { v in
                    chip(Money.short(v, currency), on: abs(parsed - v) < 0.01) { text = NumberPad.plain(v) }
                }
                chip(String(localized: "Без лимита"), on: parsed == 0) { text = "" }
            }
            Spacer(minLength: 0)
            NumberPad(text: $text, keyHeight: 54)
            PrimaryButton(title: String(localized: "Сохранить")) { value = parsed; onDone(); dismiss() }
        }
        .padding(DS.s16)
        .backdrop(Palette.blue)
        .onAppear { text = value > 0 ? NumberPad.plain(value) : "" }
    }

    private func chip(_ title: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(.semibold)).lineLimit(1)
                .padding(.horizontal, DS.s12).frame(minHeight: 34)
                .foregroundStyle(on ? Palette.onInk : Palette.ink)
                .background(Capsule().fill(on ? Palette.ink : Palette.ink.opacity(0.07)))
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: on)
    }

    private var quick: [Double] {
        var out: [Double] = []
        if let t = typical, t > 0 { out.append((t / 5).rounded(.up) * 5) }
        for v in [50.0, 100, 200] where !out.contains(v) { out.append(v) }
        return Array(out.prefix(3))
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

// MARK: - Чек прошлого похода

private struct TripReceipt: View {
    @Environment(\.dismiss) private var dismiss
    var trip: ShopTrip
    var currency: String

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(trip.items) { it in
                        HStack {
                            Text(it.name)
                            if it.qty > 1 { Text("×\(it.qty)").foregroundStyle(Palette.muted) }
                            Spacer()
                            Text(Money.format(it.price * Double(it.qty), currency)).monospacedDigit()
                        }
                    }
                } footer: {
                    HStack {
                        Text(String(localized: "Итого")).font(.headline)
                        Spacer()
                        Text(Money.format(trip.total, currency)).font(.headline).monospacedDigit()
                    }
                    .foregroundStyle(Palette.ink).padding(.top, DS.s8)
                }
            }
            .navigationTitle((trip.merchant.isEmpty ? "" : trip.merchant + " · ") + DayFormat.chip(trip.date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { GlassButton(symbol: "checkmark") { dismiss() } } }
        }
    }
}


/// «2x яйца», «2× яйца», «яйца 2 шт», «3 шт хлеб» → количество и название.
enum ShopQty {
    static func split(_ raw: String) -> (Int, String) {
        let t = raw.trimmingCharacters(in: .whitespaces)
        let patterns = [#"^(\d{1,3})\s*[xXхХ×*]\s*(.+)$"#, #"^(\d{1,3})\s*шт\.?\s+(.+)$"#]
        for p in patterns {
            if let re = try? NSRegularExpression(pattern: p), let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
               let r1 = Range(m.range(at: 1), in: t), let r2 = Range(m.range(at: 2), in: t), let q = Int(t[r1]), q > 0 {
                return (q, String(t[r2]).trimmingCharacters(in: .whitespaces))
            }
        }
        if let re = try? NSRegularExpression(pattern: #"^(.+?)\s+(\d{1,3})\s*(?:шт\.?|[xXхХ×])$"#), let m = re.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)),
           let r1 = Range(m.range(at: 1), in: t), let r2 = Range(m.range(at: 2), in: t), let q = Int(t[r2]), q > 0 {
            return (q, String(t[r1]))
        }
        return (1, t)
    }
}
