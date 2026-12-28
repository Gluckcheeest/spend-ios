import SwiftUI
import UserNotifications

// MARK: - Повторяющиеся платежи и подписки

struct RecurringView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: RecurringEdit?
    @State private var filter = 0
    @State private var guessTick = 0
    @State private var month = Date()
    @State private var list: String?
    @State private var adding = false
    @State private var addDate: Date?
    @State private var stats = false
    @State private var debugLook: RecurringPayment?
    @State private var detail: UUID?
    @State private var day: DayPick?
    /// Как показать активные: по дате, по темам с итогом, по цене в месяц.
    @AppStorage("subsGroup") private var group = 0

    struct RecurringEdit: Identifiable {
        var item: RecurringPayment
        var isNew: Bool
        var id: UUID { item.id }
    }

    struct DayPick: Identifiable {
        var day: Date
        var items: [RecurringPayment]
        var id: Date { day }
    }

    var body: some View {
        let d = store.data
        let pass: (RecurringPayment) -> Bool = { r in
            (filter == 0 || (filter == 1 ? r.kind == .expense : r.kind == .income)) && (list == nil || r.listName == list)
        }
        let active = d.recurring.filter { $0.isActive && pass($0) }.sorted { $0.nextDate < $1.nextDate }
        let paused = d.recurring.filter { !$0.isActive && !$0.isCancelled && pass($0) }
        let cancelled = d.recurring.filter { $0.isCancelled && pass($0) }
        let monthly = d.subscriptionItems(list: list).filter { $0.isActive }.reduce(0) { $0 + d.convert($1.perMonth, from: $1.currency, to: d.base) }
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                SubsMonthCard(month: $month, list: list) { date, items in
                    if items.count == 1, let r = items.first { detail = r.id } else { day = DayPick(day: date, items: items) }
                }

                if monthly > 0 { yearStrip(d, monthly: monthly) }

                VStack(spacing: DS.s16) {
                    ForEach(d.recurring.filter { $0.unconfirmed != nil && $0.isActive }) { r in
                        UnconfirmedPaymentCard(payment: r)
                    }
                }
                .id("unconfirmed")
                ForEach(d.priceChanges.prefix(2)) { c in
                    PriceChangeCard(change: c) { guessTick += 1 }
                }
                ForEach(d.recurringGuesses.prefix(2)) { g in
                    RecurringGuessCard(guess: g) { guessTick += 1 }
                }
                .id(guessTick)

                if d.recurring.contains(where: { $0.kind == .income }) {
                    Segments(selection: $filter, items: [(0, String(localized: "Все")), (1, String(localized: "Расходы")), (2, String(localized: "Доходы"))])
                }

                if active.isEmpty && paused.isEmpty && cancelled.isEmpty {
                    EmptyState(symbol: "arrow.triangle.2.circlepath", title: String(localized: "Нет регулярных платежей"),
                               subtitle: String(localized: "Добавьте подписки, аренду, связь — Embera запишет их в нужный день и учтёт в прогнозе."),
                               button: String(localized: "Добавить подписку")) { adding = true }
                }
                if active.count > 2 {
                    Segments(selection: $group.animation(.snappy), items: [(0, String(localized: "По дате")), (1, String(localized: "По темам")), (2, String(localized: "По цене")), (3, String(localized: "Пузыри"))])
                    .id("subsList")
                }
                switch group {
                case 1:
                    // Темы по убыванию суммы в месяц, в заголовке — итог темы.
                    let groups = Dictionary(grouping: active, by: \.category)
                        .map { (cat: $0.key, items: $0.value, sum: $0.value.reduce(0) { $0 + d.convert($1.perMonth, from: $1.currency, to: d.base) }) }
                        .sorted { $0.sum > $1.sum }
                    ForEach(groups, id: \.cat) { g in
                        block(g.cat.title, g.items, symbol: g.cat.symbol, total: g.sum > 0 ? String(localized: "\(Money.format(g.sum, d.base)) в мес.") : nil)
                    }
                case 3:
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(String(localized: "Чем больше круг, тем дороже в месяц")).font(.caption).foregroundStyle(Palette.muted)
                        SubsBubbles(items: active.filter { $0.kind == .expense }) { r in detail = r.id }
                    }
                    .card(padding: 12, radius: 24)
                case 2:
                    let sorted = active.sorted { d.convert($0.perMonth, from: $0.currency, to: d.base) > d.convert($1.perMonth, from: $1.currency, to: d.base) }
                    block(String(localized: "Дороже всего в месяц"), sorted)
                default:
                    block(String(localized: "Ближайшие"), active)
                }
                block(String(localized: "На паузе"), paused)
                block(String(localized: "Отменённые"), cancelled)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s16)
        }
        .task {
            #if DEBUG
            if DebugFlags.args.contains("-subsGroup") { try? await Task.sleep(for: .milliseconds(900)); withAnimation { proxy.scrollTo("subsList", anchor: .top) } }
            if DebugFlags.args.contains("-subsAsk") { try? await Task.sleep(for: .milliseconds(900)); withAnimation { proxy.scrollTo("unconfirmed", anchor: .top) } }
            #endif
        }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            FloatBar {
                Button { adding = true } label: {
                    Label(String(localized: "Добавить подписку"), systemImage: "plus")
                        .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onControl)
                        .padding(.horizontal, DS.s24).frame(minHeight: DS.controlL)
                        .background(Palette.control, in: Capsule())
                        .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                }
                .buttonStyle(PressStyle())
            }
        }
        .backdrop(Palette.indigo)
        .navigationTitle(String(localized: "Подписки и платежи"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Длинный заголовок (kk, fr) ужимается, а не обрезается многоточием между кнопками.
            ToolbarItem(placement: .principal) {
                Text(String(localized: "Подписки и платежи")).font(.headline).lineLimit(1).minimumScaleFactor(0.65)
            }
            ToolbarItem(placement: .topBarLeading) { listMenu(d) }
            ToolbarItem(placement: .topBarTrailing) {
                Button { stats = true } label: { Image(systemName: "chart.pie").accessibilityLabel(Text(String(localized: "Статистика подписок"))) }
            }
        }
        .sheet(isPresented: $adding, onDismiss: { addDate = nil }) { AddSubscriptionSheet(startDate: addDate).environment(store) }
        .sheet(isPresented: $stats) { SubsStatsSheet().environment(store) }
        .sheet(item: $day) { p in
            SubsDaySheet(day: p.day, items: p.items, onAdd: {
                let date = p.day
                day = nil
                Task { try? await Task.sleep(for: .milliseconds(350)); addDate = date; adding = true }
            }) { r in
                day = nil
                Task { try? await Task.sleep(for: .milliseconds(350)); detail = r.id }
            }
            .environment(store)
        }
        .sheet(item: Binding(get: { detail.map(IDBox.init) }, set: { detail = $0?.id })) { box in
            SubDetailSheet(id: box.id) { r in
                detail = nil
                Task { try? await Task.sleep(for: .milliseconds(350)); editing = RecurringEdit(item: r, isNew: false) }
            }
            .environment(store)
        }
        .sheet(item: $editing) { e in LimitGate(kind: .recurring, count: store.data.recurring.count, isNew: e.isNew) { RecurringEditor(item: e.item, isNew: e.isNew).environment(store) } }
        .sheet(item: $debugLook) { r in DebugLookHost(item: r) }
        .task {
            #if DEBUG
            switch DebugFlags.value("-subs") {
            case "add": adding = true
            case "stats": stats = true
            case "detail": detail = d.recurring.first(where: { $0.serviceID != nil })?.id
            case "edit": if let r = d.recurring.first(where: { $0.serviceID != nil }) { editing = RecurringEdit(item: r, isNew: false) }
            case "detail-split": detail = d.recurring.first(where: { !($0.splitWith?.isEmpty ?? true) })?.id
            case "detail-variable": detail = d.recurring.first(where: { $0.isVariable })?.id
            case "edit-variable": if let r = d.recurring.first(where: { $0.isVariable }) { editing = RecurringEdit(item: r, isNew: false) }
            case "look": debugLook = d.recurring.first(where: { $0.serviceID != nil })
            default: break
            }
            #endif
        }
    }

    struct IDBox: Identifiable { var id: UUID }

    private func listMenu(_ d: AppData) -> some View {
        Menu {
            Button { list = nil } label: { Label(String(localized: "Все списки"), systemImage: list == nil ? "checkmark" : "") }
            ForEach(d.subscriptionLists, id: \.self) { l in
                Button { list = l } label: { Label(l, systemImage: list == l ? "checkmark" : "") }
            }
        } label: {
            HStack(spacing: DS.s4) {
                Text(list ?? String(localized: "Все")).font(.body.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold))
            }
            .foregroundStyle(Palette.ink)
        }
    }

    /// Сколько уходит в месяц и в год, и сколько это от дохода.
    private func yearStrip(_ d: AppData, monthly: Double) -> some View {
        let earned = d.earned(in: d.thisMonth)
        return HStack(spacing: DS.s10) {
            mini(String(localized: "В месяц"), Money.format(monthly, d.base), nil)
            mini(String(localized: "В год"), Money.format(monthly * 12, d.base), nil)
            if earned > 0 {
                let p = Int((monthly / earned * 100).rounded())
                mini(String(localized: "От дохода"), "\(p)%", p > 15 ? Palette.coral : Palette.income)
            }
        }
    }

    private func mini(_ title: String, _ value: String, _ tint: Color?) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
            Text(value).font(.system(.headline, design: .rounded)).monospacedDigit().foregroundStyle(tint ?? Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 22, tint: tint)
    }

    @ViewBuilder
    private func block(_ title: String, _ items: [RecurringPayment], symbol: String? = nil, total: String? = nil) -> some View {
        if !items.isEmpty {
            HStack(spacing: DS.s6) {
                if let symbol { Image(systemName: symbol).font(.caption) }
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                if let total { Text(total).font(.caption.weight(.semibold)).monospacedDigit() }
            }
            .foregroundStyle(Palette.muted).padding(.horizontal, DS.s4)
            VStack(spacing: DS.s14) {
                ForEach(items) { r in
                    Button { detail = r.id } label: { SubRow(r: r) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button { pay(r) } label: { Label(String(localized: "Записать сейчас"), systemImage: "checkmark.circle") }
                            Button { toggle(r) } label: { Label(r.isActive ? String(localized: "Поставить на паузу") : String(localized: "Возобновить"), systemImage: r.isActive ? "pause" : "play") }
                            Button { editing = RecurringEdit(item: r, isNew: false) } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                        }
                }
            }
            .card()
        }
    }

    private func newItem(_ d: AppData) -> RecurringEdit {
        RecurringEdit(item: RecurringPayment(name: "", amount: 0, currency: d.base, categoryID: "bills.subs", accountID: d.defaultAccount?.id,
                                             nextDate: Date(), colorHex: Palette.swatches.randomElement() ?? 0x818CF8), isNew: true)
    }

    private func pay(_ r: RecurringPayment) {
        store.change { d in
            let t = Txn(kind: r.kind, amount: r.amount, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                        categoryID: r.categoryID, note: r.name, source: .recurring)
            d.add(t)
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                d.recurring[i].nextDate = r.nextAfter(d.recurring[i].nextDate)
            }
        }
        store.show(String(localized: "Записано: \(r.name)"))
    }

    private func toggle(_ r: RecurringPayment) {
        store.change { d in
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) { d.recurring[i].isActive.toggle() }
        }
    }
}

/// Только для снимков: открывает вид иконки без редактора.
private struct DebugLookHost: View {
    @State var item: RecurringPayment
    var body: some View { SubAppearanceSheet(item: $item) }
}
