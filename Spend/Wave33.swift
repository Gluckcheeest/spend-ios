import SwiftUI
import MapKit

// MARK: - Карта года путешествий: места поездок и точки трат

/// Где были: город поездки ищется по названию (и стране), к нему добавляются траты с координатами.
struct TripsMap: View {
    @Environment(SpendStore.self) private var store
    var trips: [Trip]
    var pins: [Txn]
    @State private var places: [UUID: CLLocationCoordinate2D] = [:]
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        let d = store.data
        Map(position: $camera) {
            ForEach(trips) { t in
                if let c = places[t.id] {
                    Annotation(t.name, coordinate: c) {
                        Text(t.country.map(Countries.flag) ?? t.emoji)
                            .font(.title2)
                            .padding(6)
                            .background(Circle().fill(.ultraThinMaterial))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                    }
                }
            }
            ForEach(pins) { t in
                Marker(d.title(of: t), systemImage: d.category(t.categoryID)?.symbol ?? "bag.fill",
                       coordinate: CLLocationCoordinate2D(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0))
                    .tint(Color(hex: d.category(t.categoryID)?.colorHex ?? 0xFF6B5E))
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .overlay {
            if places.isEmpty && pins.isEmpty {
                Label(String(localized: "Ищем места поездок на карте…"), systemImage: "map")
                    .font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                    .background(Capsule().fill(.ultraThinMaterial))
            }
        }
        .task(id: trips.map(\.id)) { await locate() }
    }

    private func locate() async {
        for t in trips where places[t.id] == nil {
            if let c = t.coordinate { places[t.id] = c; continue }
            if let c = TripsMap.cache[key(t)] { places[t.id] = c; continue }
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = [t.name, t.country.map { Locale.current.localizedString(forRegionCode: $0) ?? $0 }].compactMap { $0 }.joined(separator: ", ")
            req.resultTypes = [.address, .pointOfInterest]
            if let item = try? await MKLocalSearch(request: req).start().mapItems.first {
                let c = item.placemark.coordinate
                TripsMap.cache[key(t)] = c
                places[t.id] = c
            }
        }
    }

    private func key(_ t: Trip) -> String { t.name.lowercased() + "|" + (t.country ?? "") }
    @MainActor static var cache: [String: CLLocationCoordinate2D] = [:]
}

// MARK: - Долги: шапка «два кольца»

/// Внешнее кольцо — деньги, которые вернутся ко мне, внутреннее — мои долги.
/// Заливка кольца — какая доля уже возвращена. В центре — чистый баланс.
struct DebtHero: View {
    @Environment(SpendStore.self) private var store
    let debts: [Debt]
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Side { var left = 0.0, total = 0.0, open = 0, late = 0 }

    var body: some View {
        let d = store.data
        let open = debts.filter { !$0.closed }
        func side(_ iOwe: Bool) -> Side {
            open.filter { $0.iOwe == iOwe }.reduce(into: Side()) { s, x in
                s.left += d.convert(x.left, from: x.currency, to: d.base)
                s.total += d.convert(x.amount, from: x.currency, to: d.base)
                s.open += 1
                if let due = x.due, due < Cal.current.startOfDay(for: Date()) { s.late += 1 }
            }
        }
        let mine = side(false), owe = side(true)
        let net = mine.left - owe.left
        let next = open.filter { $0.due != nil }.min { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let late = mine.late + owe.late
        return VStack(alignment: .leading, spacing: DS.s16) {
            HStack(spacing: DS.s8) {
                StatusPill(text: String(localized: "Открыто: \(open.count)"), tint: Palette.muted)
                if late > 0 { StatusPill(text: String(localized: "Просрочено: \(late)"), tint: Palette.coral, live: true) }
                Spacer()
            }
            HStack(spacing: DS.s20) {
                ZStack {
                    ring(mine, Palette.income, width: 14).frame(width: 150, height: 150)
                    ring(owe, Palette.coral, width: 14).frame(width: 112, height: 112)
                    VStack(spacing: 2) {
                        Text(String(localized: "Баланс")).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted)
                        Text((net > 0 ? "+" : net < 0 ? "−" : "") + Money.short(abs(net), d.base))
                            .font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            .foregroundStyle(net > 0 ? Palette.income : net < 0 ? Palette.coral : Palette.ink)
                            .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: 80)
                            .moneyPrivacy(store.hide)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Баланс"))
                .accessibilityValue(Money.format(net, d.base))
                VStack(alignment: .leading, spacing: DS.s14) {
                    sideText(String(localized: "Вернут мне"), mine, Palette.income, "arrow.down.left")
                    sideText(String(localized: "Верну я"), owe, Palette.coral, "arrow.up.right")
                }
                Spacer(minLength: 0)
            }
            if let next, let due = next.due {
                let days = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: due)).day ?? 0
                HStack(spacing: DS.s10) {
                    Image(systemName: days < 0 ? "exclamationmark.circle.fill" : "calendar.badge.clock")
                        .foregroundStyle(days < 0 ? Palette.coral : Palette.amber)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(days < 0 ? String(localized: "Срок прошёл \(-days) дн. назад") : days == 0 ? String(localized: "Срок сегодня") : String(localized: "Ближайший срок через \(days) дн."))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Text("\(next.person) · \(Money.format(next.left, next.currency))").font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    Spacer()
                }
                .padding(DS.s12)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
            }
        }
        .card(tint: net < 0 ? Palette.coral : Palette.income)
        .onAppear { shown = true }
    }

    private func ring(_ s: Side, _ c: Color, width: CGFloat) -> some View {
        let p = s.total > 0 ? (s.total - s.left) / s.total : 0
        return ZStack {
            Circle().stroke(c.opacity(s.open == 0 ? 0.08 : 0.22), style: StrokeStyle(lineWidth: width))
            if s.open > 0 {
                Circle().trim(from: 0, to: shown || reduceMotion ? max(0.004, p) : 0)
                    .stroke(c, style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.2), value: shown)
            }
        }
    }

    static func pct(_ p: Double) -> String { (p).formatted(.percent.precision(.fractionLength(0))) }

    private func sideText(_ title: String, _ s: Side, _ c: Color, _ symbol: String) -> some View {
        let p = s.total > 0 ? (s.total - s.left) / s.total : 0
        return VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(c)
            Text(Money.format(s.left, store.data.base)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                .foregroundStyle(s.open == 0 ? Palette.faint : Palette.ink).lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
            Text(s.open == 0 ? String(localized: "никого") : String(localized: "вернули \(Self.pct(p))"))
                .font(.caption2).foregroundStyle(Palette.muted)
        }
    }
}

// MARK: - Долг: карточка-инфо (редактирование — отдельной кнопкой)

struct DebtDetail: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var editing = false
    @State private var pad = false
    @State private var confirmClose = false

    var body: some View {
        NavigationStack {
            if let debt = store.data.debts.first(where: { $0.id == id }) {
                content(debt)
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        .presentationDetents([.large])
    }

    private func content(_ debt: Debt) -> some View {
        let tint = debt.iOwe ? Palette.coral : Palette.income
        let p = debt.amount > 0 ? debt.repaid / debt.amount : 0
        let cal = Cal.current
        let dueDays = debt.due.map { cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: $0)).day ?? 0 }
        return ScrollView {
            VStack(spacing: DS.s16) {
                // Шапка: кольцо возврата вокруг буквы, кто и сколько осталось.
                VStack(spacing: DS.s10) {
                    ZStack {
                        Circle().stroke(tint.opacity(0.18), lineWidth: 10)
                        Circle().trim(from: 0, to: max(0.004, p)).stroke(tint, style: StrokeStyle(lineWidth: 10, lineCap: .round)).rotationEffect(.degrees(-90))
                        Text(String(debt.person.prefix(1)).uppercased()).font(.system(size: 40, weight: .bold, design: .rounded)).foregroundStyle(tint)
                    }
                    .frame(width: 112, height: 112)
                    Text(debt.person).font(.title2.weight(.bold)).foregroundStyle(Palette.ink)
                    StatusPill(text: debt.closed ? String(localized: "Закрыт") : debt.iOwe ? String(localized: "Я должен") : String(localized: "Мне должны"), tint: debt.closed ? Palette.muted : tint)
                    VStack(spacing: 2) {
                        Text(String(localized: "Осталось")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                        BigAmount(value: debt.left, currency: debt.currency, size: 44, color: Palette.ink).moneyPrivacy(store.hide)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, DS.s4)
                VStack(alignment: .leading, spacing: DS.s10) {
                    HStack {
                        Text(String(localized: "Вернули \(DebtHero.pct(p))")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Spacer()
                        Text("\(Money.format(debt.repaid, debt.currency)) / \(Money.format(debt.amount, debt.currency))")
                            .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    RulerBar(fraction: p).tint(tint)
                }
                .card()
                VStack(spacing: 0) {
                    info("calendar", String(localized: "Дата"), DayFormat.dayMonth(debt.date))
                    if let due = debt.due, let dd = dueDays {
                        Divider().opacity(0.4)
                        info("flag.fill", String(localized: "Срок"), DayFormat.dayMonth(due) + " · " + (debt.closed ? "" : dd < 0 ? String(localized: "просрочено: \(-dd) дн.") : dd == 0 ? String(localized: "сегодня") : String(localized: "через \(dd) дн.")),
                             color: !debt.closed && dd < 0 ? Palette.coral : nil)
                    }
                    if let a = debt.accountID.flatMap({ store.data.account($0) }) {
                        Divider().opacity(0.4)
                        info(a.kind.symbol, String(localized: "Счёт"), a.name)
                    }
                    if !debt.note.isEmpty {
                        Divider().opacity(0.4)
                        info("text.alignleft", String(localized: "За что"), debt.note)
                    }
                }
                .card(padding: DS.s14)
                if !debt.closed {
                    HStack(spacing: DS.s10) {
                        action("plusminus", String(localized: "Вернули часть")) { pad = true }
                        action("checkmark", String(localized: "Закрыть")) { confirmClose = true }
                        if !debt.iOwe {
                            ShareLink(item: String(localized: "Привет! Напоминаю про долг — \(Money.format(debt.left, debt.currency)). Спасибо!")) {
                                actionLabel("paperplane", String(localized: "Напомнить"))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(tint)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } }
            ToolbarItem(placement: .primaryAction) { Button(String(localized: "Изменить")) { editing = true } }
        }
        .sheet(isPresented: $editing) { DebtEditor(debt: debt).environment(store) }
        .sheet(isPresented: $pad) { DebtPad(debt: debt).environment(store) }
        .confirmationDialog(String(localized: "Закрыть долг — вернули всё"), isPresented: $confirmClose, titleVisibility: .visible) {
            Button(String(localized: "Закрыть")) {
                store.change { dd in
                    if let i = dd.debts.firstIndex(where: { $0.id == debt.id }) {
                        DebtEditor.moveMoney(&dd, debt: debt, amount: dd.debts[i].left, giving: debt.iOwe)
                        dd.debts[i].repaid = dd.debts[i].amount; dd.debts[i].closed = true
                    }
                }
                Haptic.success()
            }
        }
    }

    private func info(_ symbol: String, _ title: String, _ value: String, color: Color? = nil) -> some View {
        HStack(spacing: DS.s12) {
            Image(systemName: symbol).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).frame(width: 22)
            Text(title).foregroundStyle(Palette.muted)
            Spacer()
            Text(value).foregroundStyle(color ?? Palette.ink).multilineTextAlignment(.trailing).lineLimit(3)
        }
        .font(.subheadline)
        .padding(.vertical, DS.s10)
    }

    private func action(_ symbol: String, _ title: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) { actionLabel(symbol, title) }.buttonStyle(PressStyle())
    }

    private func actionLabel(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: DS.s6) {
            Image(systemName: symbol).font(.headline).foregroundStyle(Palette.ink)
                .frame(width: 48, height: 48).glass(Circle())
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Мини-карта кредитки: цвет счёта, чип, логотип платёжной системы и последние цифры

struct CreditMiniCard: View {
    let account: Account
    var width: CGFloat = 64

    var body: some View {
        let c = Color(hex: account.colorHex)
        let h = width * 0.64
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.14, style: .continuous)
                .fill(LinearGradient(colors: [c.mix(with: .white, by: 0.18), c.mix(with: .black, by: 0.3)], startPoint: .topLeading, endPoint: .bottomTrailing))
            Circle().fill(.white.opacity(0.12)).frame(width: width * 0.9).offset(x: width * 0.42, y: -h * 0.35)
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    RoundedRectangle(cornerRadius: 2, style: .continuous).fill(Color(hex: 0xF5D47A).opacity(0.95))
                        .frame(width: width * 0.17, height: width * 0.13)
                    Spacer()
                    if let sys = account.cardSystem, UIImage(named: "card-" + sys) != nil {
                        Image("card-" + sys).resizable().renderingMode(.template).scaledToFit()
                            .frame(height: width * 0.12).foregroundStyle(.white.opacity(0.95))
                    }
                }
                Spacer(minLength: 0)
                Text(verbatim: account.last4.map { "•• \($0)" } ?? "••••").font(.system(size: width * 0.13, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.9))
            }
            .padding(width * 0.09)
        }
        .frame(width: width, height: h)
        .clipShape(RoundedRectangle(cornerRadius: width * 0.14, style: .continuous))
        .shadow(color: c.opacity(0.35), radius: 6, y: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - Выбор месяца: год стрелками, месяцы сеткой 4×3

struct MonthPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    var selected: Date
    var maxDate: Date = Date()
    var onPick: (Date) -> Void
    @State private var year: Int

    init(selected: Date, maxDate: Date = Date(), onPick: @escaping (Date) -> Void) {
        self.selected = selected; self.maxDate = maxDate; self.onPick = onPick
        _year = State(initialValue: Cal.current.component(.year, from: selected))
    }

    var body: some View {
        let cal = Cal.current
        let maxY = cal.component(.year, from: maxDate), maxM = cal.component(.month, from: maxDate)
        let selY = cal.component(.year, from: selected), selM = cal.component(.month, from: selected)
        let nowY = cal.component(.year, from: Date()), nowM = cal.component(.month, from: Date())
        VStack(spacing: DS.s16) {
            HStack {
                GlassButton(symbol: "chevron.left", size: 40, label: String(localized: "Назад")) { withAnimation(.snappy) { year -= 1 } }
                Spacer()
                Text(verbatim: String(year)).font(.system(.title2, design: .rounded, weight: .bold)).contentTransition(.numericText(value: Double(year)))
                Spacer()
                GlassButton(symbol: "chevron.right", size: 40, label: String(localized: "Вперёд")) { withAnimation(.snappy) { year += 1 } }
                    .disabled(year >= maxY).opacity(year >= maxY ? 0.35 : 1)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 4), spacing: DS.s8) {
                ForEach(1...12, id: \.self) { m in
                    let date = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
                    let future = year > maxY || (year == maxY && m > maxM)
                    let on = year == selY && m == selM
                    let now = year == nowY && m == nowM
                    Button { onPick(date); dismiss() } label: {
                        Text(date.formatted(.dateTime.month(.abbreviated)).capitalizedFirst)
                            .font(.subheadline.weight(on ? .bold : .semibold))
                            .foregroundStyle(on ? Palette.onControl : future ? Palette.faint : Palette.ink)
                            .frame(maxWidth: .infinity).frame(height: 48)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(on ? Palette.control : Palette.ink.opacity(0.06)))
                            .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(now && !on ? Palette.ink.opacity(0.35) : .clear, lineWidth: 1.5))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(future)
                }
            }
            Button(String(localized: "Текущий месяц")) { onPick(Date()); dismiss() }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                .padding(.horizontal, DS.s16).frame(height: 38).glass(Capsule())
        }
        .padding(DS.s20)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.selection, trigger: year)
    }
}

// MARK: - Шаблоны в окне ввода: список, сверху — «Новый шаблон»

struct TemplatePickerSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var canSaveCurrent: Bool
    var currentTitle: String?
    var onPick: (TxnTemplate) -> Void
    var onSaveCurrent: () -> Void

    var body: some View {
        let d = store.data
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s10) {
                    // Новый шаблон: из того, что уже набрано, — или подсказка, как его получить.
                    Button {
                        if canSaveCurrent { onSaveCurrent(); dismiss() }
                    } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "plus").font(.body).foregroundStyle(canSaveCurrent ? Palette.onInk : Palette.muted)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(canSaveCurrent ? Palette.ink : Palette.ink.opacity(0.08)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "Новый шаблон")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                Text(canSaveCurrent ? String(localized: "Сохранить текущую запись · \(currentTitle ?? "")") : String(localized: "Наберите сумму и категорию — и сохраните их сюда"))
                                    .font(.caption).foregroundStyle(Palette.muted).lineLimit(2)
                            }
                            Spacer()
                        }
                        .padding(DS.s12)
                        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.ink.opacity(0.15), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4])))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(!canSaveCurrent)
                    ForEach(d.templates) { t in
                        let c = d.category(t.categoryID)
                        Button { onPick(t); dismiss() } label: {
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: c?.symbol ?? t.kind.symbol, color: Color(hex: c?.colorHex ?? 0x8B5CF6), size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(t.name).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                                    Text(c?.name ?? t.kind.title).font(.caption).foregroundStyle(c.map { Color(hex: $0.colorHex) } ?? Palette.muted).lineLimit(1)
                                }
                                Spacer()
                                Text(Money.signed(t.amount, t.currency, kind: t.kind)).font(.system(.subheadline, design: .rounded).weight(.bold))
                                    .monospacedDigit().foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                            }
                            .padding(DS.s12)
                            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
                        }
                        .buttonStyle(PressStyle())
                        .contextMenu {
                            Button(role: .destructive) { store.change { $0.templates.removeAll { $0.id == t.id } } } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                        }
                    }
                    if d.templates.isEmpty {
                        Text(String(localized: "Шаблонов пока нет")).font(.subheadline).foregroundStyle(Palette.muted).padding(.top, DS.s12)
                    }
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s24)
            }
            .backdrop(Palette.violet)
            .navigationTitle(String(localized: "Шаблоны"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } } }
        }
    }
}

// MARK: - Билет поездки: шапка в виде посадочного талона с корешком

struct TripTicket: View {
    var name: String
    var emoji: String
    var country: String?
    var start: Date
    var end: Date
    var currency: String
    var budget: Double?
    var spent: Double? = nil
    var tint: Color = Palette.cyan
    /// Тень под билетом. В строке формы её нет: список обрезает тень по краю строки — выходила грязная полоса.
    var shadow = true
    @Environment(SpendStore.self) private var store

    private var days: Int {
        max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: start), to: Cal.current.startOfDay(for: end)).day ?? 0) + 1)
    }

    var body: some View {
        let flag = country.map(Countries.flag) ?? emoji
        VStack(spacing: 0) {
            // Верх: маршрут «дом → город» с самолётиком на пунктирной дуге.
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Откуда")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted).textCase(.uppercase)
                        Image(systemName: "house.fill").font(.title3).foregroundStyle(Palette.ink)
                    }
                    ZStack {
                        RouteArc().stroke(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                            .frame(height: 28)
                        Image(systemName: "airplane").font(.subheadline.weight(.bold)).foregroundStyle(tint)
                            .rotationEffect(.degrees(-8)).offset(y: -12)
                    }
                    .padding(.horizontal, DS.s8)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(String(localized: "Куда")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted).textCase(.uppercase)
                        Text(flag).font(.title2)
                    }
                }
                Text(name.isEmpty ? String(localized: "Новая поездка") : name)
                    .font(.system(.title, design: .rounded, weight: .semibold)).foregroundStyle(name.isEmpty ? Palette.faint : Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.6)
                if let spent {
                    HStack(alignment: .firstTextBaseline) {
                        BigAmount(value: spent, currency: currency, size: 32).moneyPrivacy(store.hide)
                        Spacer()
                        if let b = budget, b > 0 {
                            Text(String(localized: "из \(Money.short(b, currency))")).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        }
                    }
                    if let b = budget, b > 0 {
                        RulerBar(fraction: min(spent, b) / max(b, 0.0001)).tint(spent > b ? Palette.coral : tint)
                    }
                }
            }
            .padding(DS.s16)
            // Перфорация с вырезами по краям.
            ZStack {
                Line().stroke(Palette.ink.opacity(0.18), style: StrokeStyle(lineWidth: 1.2, dash: [6, 5])).frame(height: 1).padding(.horizontal, DS.s16)
            }
            .frame(height: 14)
            // Корешок: даты, дни, бюджет и «штрихкод».
            HStack(alignment: .bottom, spacing: DS.s14) {
                field(String(localized: "Вылет"), DayFormat.dayMonth(start))
                field(String(localized: "Обратно"), DayFormat.dayMonth(end))
                field(String(localized: "Дней"), "\(days)")
                Spacer(minLength: 0)
                Barcode(seed: name.hashValue).frame(width: 52, height: 30).foregroundStyle(Palette.ink.opacity(0.75))
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s16).padding(.top, DS.s6)
        }
        .background(
            TicketShape(notchY: nil)
                .fill(.surface)
                .overlay(TicketShape(notchY: nil).fill(LinearGradient(colors: [tint.opacity(0.18), .clear], startPoint: .topLeading, endPoint: .center)))
        )
        .clipShape(TicketShape(notchY: nil))
        .overlay(TicketShape(notchY: nil).stroke(tint.opacity(0.25), lineWidth: 1))
        .shadow(color: tint.opacity(shadow ? 0.18 : 0), radius: 16, y: 8)
    }

    private func field(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted).textCase(.uppercase).lineLimit(1)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.8)
        }
    }

    private struct Line: Shape {
        func path(in r: CGRect) -> Path { var p = Path(); p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)); return p }
    }

    private struct RouteArc: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: r.minX, y: r.maxY))
            p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.6))
            return p
        }
    }

    /// Псевдо-штрихкод: полоски разной толщины от названия поездки.
    private struct Barcode: View {
        var seed: Int
        var body: some View {
            HStack(spacing: 1.5) {
                ForEach(0..<16, id: \.self) { i in
                    Rectangle().frame(width: [1, 2, 1, 3, 1, 2][abs(seed &+ i * 7) % 6])
                }
            }
        }
    }
}

/// Форма билета: скруглённый прямоугольник с полукруглыми вырезами по бокам у линии отрыва.
struct TicketShape: Shape {
    var notchY: CGFloat?
    func path(in r: CGRect) -> Path {
        let radius: CGFloat = 24, notch: CGFloat = 10
        let y = notchY ?? (r.maxY - 67)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + radius, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - radius, y: r.minY))
        p.addArc(center: CGPoint(x: r.maxX - radius, y: r.minY + radius), radius: radius, startAngle: .degrees(-90), endAngle: .degrees(0), clockwise: false)
        p.addLine(to: CGPoint(x: r.maxX, y: y - notch))
        p.addArc(center: CGPoint(x: r.maxX, y: y), radius: notch, startAngle: .degrees(-90), endAngle: .degrees(90), clockwise: true)
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - radius))
        p.addArc(center: CGPoint(x: r.maxX - radius, y: r.maxY - radius), radius: radius, startAngle: .degrees(0), endAngle: .degrees(90), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX + radius, y: r.maxY))
        p.addArc(center: CGPoint(x: r.minX + radius, y: r.maxY - radius), radius: radius, startAngle: .degrees(90), endAngle: .degrees(180), clockwise: false)
        p.addLine(to: CGPoint(x: r.minX, y: y + notch))
        p.addArc(center: CGPoint(x: r.minX, y: y), radius: notch, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + radius))
        p.addArc(center: CGPoint(x: r.minX + radius, y: r.minY + radius), radius: radius, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
        p.closeSubpath()
        return p
    }
}
