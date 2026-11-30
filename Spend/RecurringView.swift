import SwiftUI
import UserNotifications

// MARK: - Повторяющиеся платежи и подписки

struct RecurringView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: RecurringEdit?
    @State private var filter = 0
    @State private var guessTick = 0

    struct RecurringEdit: Identifiable {
        var item: RecurringPayment
        var isNew: Bool
        var id: UUID { item.id }
    }

    var body: some View {
        let d = store.data
        let pass: (RecurringPayment) -> Bool = { r in filter == 0 || (filter == 1 ? r.kind == .expense : r.kind == .income) }
        let active = d.recurring.filter { $0.isActive && pass($0) }.sorted { $0.nextDate < $1.nextDate }
        let paused = d.recurring.filter { !$0.isActive && pass($0) }
        let monthly = d.subscriptionsMonthly
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(String(localized: "Регулярные траты")).font(.subheadline).foregroundStyle(Palette.muted)
                        .explained(String(localized: "Все повторяющиеся платежи приведены к одному месяцу, чтобы их можно было сравнить с доходом. Значок молнии — платёж запишется сам в день списания."))
                    HStack(alignment: .firstTextBaseline, spacing: DS.s6) {
                        Text(Money.format(monthly, d.base)).font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).moneyPrivacy(store.hide)
                        Text(String(localized: "/ мес")).foregroundStyle(Palette.muted)
                    }
                    Text(String(localized: "≈ \(Money.format(monthly * 12, d.base)) в год")).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    let earned = d.earned(in: d.thisMonth)
                    if earned > 0 && monthly > 0 {
                        Text(String(localized: "\(Int((monthly / earned * 100).rounded()))% дохода этого месяца")).font(.caption.weight(.semibold))
                            .foregroundStyle(monthly / earned > 0.15 ? Palette.coral : Palette.income)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card()

                calendarStrip(d)

                ForEach(d.recurring.filter { $0.unconfirmed != nil && $0.isActive }) { r in
                    UnconfirmedPaymentCard(payment: r)
                }

                ForEach(d.priceChanges.prefix(2)) { c in
                    PriceChangeCard(change: c) { guessTick += 1 }
                }

                ForEach(d.recurringGuesses.prefix(2)) { g in
                    RecurringGuessCard(guess: g) { guessTick += 1 }
                }
                .id(guessTick)

                if d.recurring.contains(where: { $0.kind == .income }) {
                    Picker("", selection: $filter) {
                        Text(String(localized: "Все")).tag(0)
                        Text(String(localized: "Расходы")).tag(1)
                        Text(String(localized: "Доходы")).tag(2)
                    }
                    .pickerStyle(.segmented)
                }

                if active.isEmpty && paused.isEmpty {
                    EmptyState(symbol: "arrow.triangle.2.circlepath", title: String(localized: "Нет регулярных платежей"),
                               subtitle: String(localized: "Добавьте подписки, аренду, связь — Spend запишет их в нужный день и учтёт в прогнозе."),
                               button: String(localized: "Добавить платёж")) { editing = newItem(d) }
                }
                if !active.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s14) {
                        ForEach(active) { r in row(d, r) }
                    }
                    .card()
                }
                if !paused.isEmpty {
                    Text(String(localized: "На паузе")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).padding(.leading, DS.s4)
                    VStack(alignment: .leading, spacing: DS.s14) {
                        ForEach(paused) { r in row(d, r).opacity(0.5) }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Платежи"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { editing = newItem(d) } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) }
            }
        }
        .sheet(item: $editing) { e in LimitGate(kind: .recurring, count: store.data.recurring.count, isNew: e.isNew) { RecurringEditor(item: e.item, isNew: e.isNew).environment(store) } }
    }

    private func newItem(_ d: AppData) -> RecurringEdit {
        RecurringEdit(item: RecurringPayment(name: "", amount: 0, currency: d.base, categoryID: "bills.subs", accountID: d.defaultAccount?.id,
                                             nextDate: Date(), colorHex: Palette.swatches.randomElement() ?? 0x818CF8), isNew: true)
    }

    /// Ближайшие 14 дней с отметками платежей.
    private func calendarStrip(_ d: AppData) -> some View {
        let cal = Cal.current
        let today = cal.startOfDay(for: Date())
        let end = cal.date(byAdding: .day, value: 14, to: today) ?? today
        let upcoming = d.upcomingPayments(until: end)
        return VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Ближайшие две недели")).font(.headline)
            ScrollView(.horizontal) {
                HStack(spacing: DS.s8) {
                    ForEach(0..<14, id: \.self) { i in
                        let day = cal.date(byAdding: .day, value: i, to: today) ?? today
                        let items = upcoming.filter { cal.isDate($0.nextDate, inSameDayAs: day) }
                        VStack(spacing: DS.s6) {
                            Text(day.formatted(.dateTime.weekday(.abbreviated))).font(.caption2).foregroundStyle(Palette.muted)
                            Text("\(cal.component(.day, from: day))").font(.system(.headline, design: .rounded))
                                .foregroundStyle(i == 0 ? Palette.control : Palette.ink)
                            HStack(spacing: DS.s2) {
                                ForEach(items.prefix(3), id: \.id) { r in Circle().fill(Color(hex: r.colorHex)).frame(width: 6, height: 6) }
                            }
                            .frame(height: 6)
                        }
                        .frame(width: 44).padding(.vertical, DS.s10)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(items.isEmpty ? Palette.ink.opacity(0.04) : Palette.ink.opacity(0.1)))
                    }
                }
            }
            .scrollIndicators(.hidden)
            let sum = upcoming.filter { $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
            if sum > 0 {
                Text(String(localized: "Спишется \(Money.format(sum, d.base)) за \(upcoming.count) \(plural(upcoming.count, String(localized: "платёж"), String(localized: "платежа"), String(localized: "платежей")))"))
                    .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            }
        }
        .card()
    }

    private func trialLabel(_ r: RecurringPayment) -> String? {
        guard let t = r.trialEnds, t > Date() else { return nil }
        return String(localized: "пробный период до \(DayFormat.dayMonth(t))")
    }

    private func row(_ d: AppData, _ r: RecurringPayment) -> some View {
        let c = d.category(r.categoryID)
        let days = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: r.nextDate)).day ?? 0
        return Button { editing = RecurringEdit(item: r, isNew: false) } label: {
            HStack(spacing: DS.s12) {
                CategoryIcon(symbol: c?.symbol ?? "arrow.triangle.2.circlepath", color: Color(hex: r.colorHex), size: DS.iconML)
                VStack(alignment: .leading, spacing: DS.s2) {
                    HStack(spacing: DS.s6) {
                        Text(r.name).foregroundStyle(Palette.ink)
                        if r.autoRecord { Image(systemName: "bolt.fill").font(.caption2).foregroundStyle(Palette.amber) }
                    }
                    Text(trialLabel(r) ?? (r.isActive ? (days <= 0 ? String(localized: "сегодня") : days == 1 ? String(localized: "завтра") : String(localized: "через \(days) \(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней")))")) + " · \(r.interval.title.lowercased())" : String(localized: "на паузе")))
                        .font(.caption).foregroundStyle(days <= 2 && r.isActive ? Palette.amber : Palette.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: DS.s2) {
                    Text(Money.signed(r.amount, r.currency, kind: r.kind)).font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(r.kind == .income ? Palette.income : Palette.ink)
                        .moneyPrivacy(store.hide)
                    Text(r.isInstallment ? String(localized: "\((r.paidCount ?? 0)) из \(r.installments ?? 0)") : "/ \(r.interval.short)").font(.caption2).foregroundStyle(r.isInstallment ? Palette.violet : Palette.muted)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button { pay(r) } label: { Label(String(localized: "Записать сейчас"), systemImage: "checkmark.circle") }
            Button { toggle(r) } label: { Label(r.isActive ? String(localized: "Поставить на паузу") : String(localized: "Возобновить"), systemImage: r.isActive ? "pause" : "play") }
        }
    }

    private func pay(_ r: RecurringPayment) {
        store.change { d in
            let t = Txn(kind: r.kind, amount: r.amount, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                        categoryID: r.categoryID, note: r.name, source: .recurring)
            d.add(t)
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                d.recurring[i].nextDate = r.interval.next(after: d.recurring[i].nextDate)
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

struct RecurringEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var item: RecurringPayment
    var isNew: Bool
    @State private var picking = false
    @State private var confirmDelete = false

    init(item: RecurringPayment, isNew: Bool) {
        _item = State(initialValue: item)
        self.isNew = isNew
    }

    var body: some View {
        let d = store.data
        let c = d.category(item.categoryID)
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: c?.symbol ?? "arrow.triangle.2.circlepath", color: Color(hex: item.colorHex), title: item.name)
                Section {
                    TextField(String(localized: "Название (Netflix, аренда…)"), text: $item.name)
                    Picker(String(localized: "Тип"), selection: $item.kind) {
                        Text(String(localized: "Расход")).tag(TxKind.expense)
                        Text(String(localized: "Доход")).tag(TxKind.income)
                    }
                    .pickerStyle(.segmented)
                    AmountField(placeholder: String(localized: "Сумма"), value: $item.amount.optional, currency: item.currency)
                    CurrencyMenu(code: $item.currency)
                }
                Section {
                    Picker(String(localized: "Повторять"), selection: $item.interval) {
                        ForEach(RepeatInterval.allCases) { i in Text(i.title).tag(i) }
                    }
                    DatePicker(String(localized: "Следующий платёж"), selection: $item.nextDate, displayedComponents: .date)
                    Toggle(String(localized: "Пробный период"), isOn: Binding(get: { item.trialEnds != nil }, set: { item.trialEnds = $0 ? (Cal.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()) : nil }))
                    if let t = item.trialEnds {
                        DatePicker(String(localized: "Бесплатно до"), selection: Binding(get: { t }, set: { item.trialEnds = $0; item.nextDate = $0 }), displayedComponents: .date)
                    }
                    Toggle(String(localized: "Рассрочка"), isOn: Binding(get: { item.isInstallment }, set: { item.installments = $0 ? 12 : nil; if !$0 { item.paidCount = nil } }))
                    if item.isInstallment {
                        Stepper(value: Binding(get: { item.installments ?? 12 }, set: { item.installments = $0 }), in: 2...120) {
                            HStack { Text(String(localized: "Всего платежей")); Spacer(); Text("\(item.installments ?? 12)").foregroundStyle(Palette.muted) }
                        }
                        Stepper(value: Binding(get: { item.paidCount ?? 0 }, set: { item.paidCount = $0 }), in: 0...(max(0, (item.installments ?? 12) - 1))) {
                            HStack { Text(String(localized: "Уже оплачено")); Spacer(); Text("\(item.paidCount ?? 0)").foregroundStyle(Palette.muted) }
                        }
                    }
                    Button { picking = true } label: {
                        HStack {
                            Text(String(localized: "Категория")).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(c?.name ?? String(localized: "Без категории")).foregroundStyle(Palette.muted)
                        }
                    }
                    Picker(String(localized: "Счёт"), selection: $item.accountID) {
                        Text(String(localized: "Основной")).tag(UUID?.none)
                        ForEach(d.accounts) { a in Text(a.name).tag(UUID?.some(a.id)) }
                    }
                }
                Section {
                    Toggle(String(localized: "Записывать автоматически"), isOn: $item.autoRecord)
                    Toggle(String(localized: "Это подписка"), isOn: $item.isSubscription)
                    Toggle(String(localized: "Активен"), isOn: $item.isActive)
                } footer: {
                    Text(String(localized: "С автозаписью трата появится сама в день платежа, когда вы откроете Spend. Без неё — только напоминание в прогнозе."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $item.colorHex) }
                if !isNew {
                    Section { Button(String(localized: "Удалить платёж"), role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новый платёж") : String(localized: "Платёж"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }
                        .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty || item.amount <= 0)
                }
            }
            .sheet(isPresented: $picking) {
                CategoryPickerSheet(kind: item.kind, selection: $item.categoryID).environment(store)
            }
            .confirmationDialog(String(localized: "Удалить «\(item.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    let r = item
                    store.change { d in
                        d.recurring.removeAll { $0.id == r.id }
                        d.log(.deleted, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
                    }
                    dismiss()
                }
            }
        }
    }

    private func save() {
        var r = item
        r.name = r.name.trimmingCharacters(in: .whitespaces)
        r.nextDate = Cal.current.startOfDay(for: r.nextDate).addingTimeInterval(9 * 3600)
        store.change { d in
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                d.recurring[i] = r
                d.log(.edited, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
            } else {
                d.recurring.append(r)
                d.log(.added, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
            }
            _ = d.postDueRecurring()
        }
        store.show(isNew ? String(localized: "Платёж добавлен") : String(localized: "Сохранено"))
        if store.settings.paymentReminders {
            Task {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                await MainActor.run { Reminder.schedulePayments(store.data) }
            }
        }
        dismiss()
    }
}
