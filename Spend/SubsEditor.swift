import SwiftUI
import PhotosUI
import UserNotifications

// MARK: - Каталог: добавить подписку

struct AddSubscriptionSheet: View {
    /// День из календаря: первое списание — в этот день.
    var startDate: Date? = nil
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var editing: RecurringPayment?
    @State private var importing: SubImportSource?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: DS.s20) {
                    if query.isEmpty {
                        imports
                        section(String(localized: "Популярные"))
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s10), GridItem(.flexible(), spacing: DS.s10)], spacing: DS.s10) {
                            customTile
                            ForEach(ServiceCatalog.popular) { s in tile(s) }
                        }
                        ForEach(ServiceCatalog.grouped(), id: \.0) { group in
                            HStack(spacing: DS.s8) {
                                Image(systemName: group.0.symbol).foregroundStyle(Color(hex: group.0.color))
                                Text(group.0.title).font(.headline)
                                Text("\(group.1.count)").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                                    .padding(.horizontal, 7).padding(.vertical, 2).background(Capsule().fill(Palette.ink.opacity(0.08)))
                            }
                            .padding(.top, DS.s4)
                            // Строки ленивые: каждая рисует свой кусок карточки, поэтому длинный каталог не тормозит.
                            LazyVStack(spacing: 0) {
                                ForEach(Array(group.1.enumerated()), id: \.element.id) { i, s in
                                    row(s)
                                        .padding(.horizontal, 12)
                                        .padding(.top, i == 0 ? 8 : 0).padding(.bottom, i == group.1.count - 1 ? 8 : 0)
                                        .overlay(alignment: .bottom) {
                                            if i < group.1.count - 1 { Rectangle().fill(Palette.ink.opacity(0.07)).frame(height: 0.5).padding(.leading, 68) }
                                        }
                                        .background(UnevenRoundedRectangle(topLeadingRadius: i == 0 ? 22 : 0, bottomLeadingRadius: i == group.1.count - 1 ? 22 : 0,
                                                                           bottomTrailingRadius: i == group.1.count - 1 ? 22 : 0, topTrailingRadius: i == 0 ? 22 : 0,
                                                                           style: .continuous).fill(.surface))
                                }
                            }
                        }
                    } else {
                        let found = ServiceCatalog.search(query)
                        VStack(spacing: 0) {
                            ForEach(found) { s in row(s) }
                            Button { open(nil) } label: {
                                HStack(spacing: DS.s12) {
                                    Image(systemName: "plus").font(.headline).frame(width: DS.iconL, height: DS.iconL)
                                        .background(Circle().fill(Palette.ink.opacity(0.08)))
                                    Text(String(localized: "Добавить «\(query)»")).foregroundStyle(Palette.ink)
                                    Spacer()
                                }
                                .padding(.vertical, DS.s8)
                            }
                            .buttonStyle(.plain)
                        }
                        .card(padding: 12, radius: 22)
                    }
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .backdrop(Palette.indigo)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text(String(localized: "Поиск сервисов")))
            .navigationTitle(String(localized: "Добавить подписку"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) }
                }
            }
            .navigationDestination(item: $editing) { r in
                RecurringEditor(item: r, isNew: true, embedded: true) { dismiss() }.environment(store)
            }
            .sheet(item: $importing) { src in SubImportFlow(source: src) { dismiss() }.environment(store) }
            .task {
                #if DEBUG
                if let s = DebugFlags.value("-subs-import"), let src = SubImportSource(rawValue: s) {
                    try? await Task.sleep(for: .milliseconds(1500)); importing = src
                }
                if let id = DebugFlags.value("-subs-pick") {
                    try? await Task.sleep(for: .milliseconds(600)); open(ServiceCatalog.byID[id])
                }
                #endif
            }
        }
    }

    private func section(_ t: String) -> some View {
        Text(t.uppercased()).font(.footnote.weight(.medium)).tracking(1.2).foregroundStyle(Palette.muted)
    }

    private var imports: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s10) {
                ForEach(SubImportSource.allCases) { s in
                    Button { importing = s } label: {
                        HStack(spacing: DS.s8) {
                            Image(systemName: s.symbol).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .frame(width: 30, height: 30).background(Circle().fill(Palette.ink.opacity(0.1)))
                            Text(s.title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                        }
                        .padding(.leading, DS.s6).padding(.trailing, DS.s14).padding(.vertical, DS.s6)
                        .background(Capsule().fill(.surface))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var customTile: some View {
        Button { open(nil) } label: {
            VStack(spacing: DS.s10) {
                Image(systemName: "plus").font(.title2.weight(.semibold)).foregroundStyle(Palette.ink)
                    .frame(width: DS.iconXL, height: DS.iconXL)
                    .background(Circle().strokeBorder(Palette.ink.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
                Text(String(localized: "Свой сервис")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
            }
            .frame(maxWidth: .infinity, minHeight: 128)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        }
        .buttonStyle(PressStyle())
    }

    private func tile(_ s: ServiceInfo) -> some View {
        Button { open(s) } label: {
            VStack(spacing: DS.s10) {
                SubIcon(service: s, size: DS.iconXL)
                Text(s.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity, minHeight: 128)
            .padding(.horizontal, DS.s8)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        }
        .buttonStyle(PressStyle())
    }

    private func row(_ s: ServiceInfo) -> some View {
        Button { open(s) } label: {
            HStack(spacing: DS.s12) {
                SubIcon(service: s, size: DS.iconL)
                Text(s.name).foregroundStyle(Palette.ink).lineLimit(1)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint)
            }
            .padding(.vertical, DS.s6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func open(_ s: ServiceInfo?) {
        let d = store.data
        var r = RecurringPayment(name: s?.name ?? (query.isEmpty ? "" : query), amount: 0, currency: d.base,
                                 categoryID: "bills.subs", accountID: d.defaultAccount?.id,
                                 nextDate: startDate ?? Date(), colorHex: s?.color ?? (Palette.swatches.randomElement() ?? 0x818CF8))
        r.serviceID = s?.id
        r.subCat = s?.cat.rawValue
        r.startDate = Cal.current.startOfDay(for: min(startDate ?? Date(), Date()))
        editing = r
    }
}

// MARK: - Редактор подписки

struct RecurringEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var item: RecurringPayment
    var isNew: Bool
    /// Внутри другого экрана с навигацией (каталог): без своей NavigationStack.
    var embedded = false
    var onDone: (() -> Void)? = nil
    @State private var picking = false
    @State private var confirmDelete = false
    @State private var look = false
    @State private var newList = false
    @State private var listDraft = ""
    @State private var more = false
    @State private var amountPad = false

    init(item: RecurringPayment, isNew: Bool, embedded: Bool = false, onDone: (() -> Void)? = nil) {
        _item = State(initialValue: item)
        self.isNew = isNew
        self.embedded = embedded
        self.onDone = onDone
        _more = State(initialValue: item.kind == .income || item.isInstallment)
    }

    var body: some View {
        if embedded { form } else { NavigationStack { form } }
    }

    private var form: some View {
        let d = store.data
        let c = d.category(item.categoryID)
        return SpendForm(tint: Color(hex: item.colorHex)) {
            header
            Section {
                LabeledField(title: String(localized: "Название")) {
                    TextField(String(localized: "Netflix, аренда…"), text: $item.name).multilineTextAlignment(.trailing)
                }
                LabeledField(title: String(localized: "Тариф")) {
                    TextField(String(localized: "Premium, Family, Pro"), text: Binding(get: { item.plan ?? "" }, set: { item.plan = $0.isEmpty ? nil : $0 }))
                        .multilineTextAlignment(.trailing)
                }
                IconMenuRow(title: String(localized: "Тема"),
                            selection: Binding(get: { item.category }, set: { item.subCat = $0.rawValue }),
                            options: SubCat.allCases.map { .init(value: $0, title: $0.title, symbol: $0.symbol) })
            } header: { Text(String(localized: "Сервис")) }
            // Сумма уже крупно в шапке (нажатие открывает клавиатуру) — здесь только график платежей.
            Section {
                SubScheduleRow(item: $item)
                DatePicker(item.oneTime == true ? String(localized: "Дата платежа") : String(localized: "Следующий платёж"), selection: $item.nextDate, displayedComponents: .date)
                if let t = item.trialEnds {
                    DatePicker(String(localized: "Бесплатно до"), selection: Binding(get: { t }, set: { item.trialEnds = $0; item.nextDate = $0 }), displayedComponents: .date)
                }
                if item.oneTime != true {
                    Toggle(String(localized: "Дата окончания"), isOn: Binding(get: { item.endDate != nil }, set: { item.endDate = $0 ? (Cal.current.date(byAdding: .month, value: 1, to: item.nextDate) ?? item.nextDate) : nil }))
                    if let e = item.endDate {
                        DatePicker(String(localized: "Последний платёж"), selection: Binding(get: { e }, set: { item.endDate = $0 }), in: item.nextDate..., displayedComponents: .date)
                    }
                }
            } header: { Text(String(localized: "Оплата")) }
            Section {
                Button { picking = true } label: {
                    HStack {
                        Text(String(localized: "Категория трат")).foregroundStyle(Palette.ink)
                        Spacer()
                        if let c { CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: 26) }
                        Text(c?.name ?? String(localized: "Без категории")).foregroundStyle(Palette.muted)
                        Image(systemName: "chevron.right").font(.caption.weight(.medium)).foregroundStyle(Palette.faint)
                    }
                }
                IconMenuRow(title: String(localized: "Оплата"), selection: $item.accountID,
                            options: [.init(value: UUID?.none, title: String(localized: "Основной"), symbol: "star.circle.fill")]
                                + d.accounts.map { .init(value: UUID?.some($0.id), title: $0.name, symbol: $0.kind.symbol) })
                Picker(selection: Binding(get: { item.listName }, set: { v in
                    if v == "__new" { listDraft = ""; newList = true } else { item.list = v }
                })) {
                    ForEach(d.subscriptionLists + (item.list.map { d.subscriptionLists.contains($0) ? [] : [$0] } ?? []), id: \.self) { l in Text(l).tag(l) }
                    Text(String(localized: "Новый список…")).tag("__new")
                } label: { Text(String(localized: "Список")) }
                Picker(selection: $item.notifyDays) {
                    Text(notifyTitle(nil)).tag(Int?.none)
                    ForEach([0, 1, 3, 7], id: \.self) { n in Text(notifyTitle(n)).tag(Int?.some(n)) }
                    Text(notifyTitle(-1)).tag(Int?.some(-1))
                } label: { Text(String(localized: "Напоминание")) }
            }
            SubSplitSection(item: $item)
            Section {
                Toggle(String(localized: "Сумма меняется"), isOn: Binding(get: { item.isVariable }, set: { item.variable = $0 ? true : nil }))
                if !item.isVariable {
                    Toggle(String(localized: "Записывать автоматически"), isOn: $item.autoRecord)
                }
            } footer: {
                Text(item.isVariable
                     ? String(localized: "Для коммуналки, света, воды. В день платежа Embera спросит сумму из квитанции, а в прогнозах и бюджетах возьмёт среднее последних трёх.")
                     : String(localized: "С автозаписью трата появится сама в день платежа, когда вы откроете Embera. Без неё — только напоминание в прогнозе."))
            }
            Section(String(localized: "Заметка")) {
                TextField(String(localized: "Например, общий аккаунт с семьёй"), text: Binding(get: { item.note ?? "" }, set: { item.note = $0.isEmpty ? nil : $0 }), axis: .vertical)
                    .lineLimit(2...6)
            }
            Section {
                DisclosureGroup(String(localized: "Ещё: доход, рассрочка"), isExpanded: $more) {
                    Segments(selection: $item.kind, items: [(TxKind.expense, String(localized: "Расход")), (TxKind.income, String(localized: "Доход"))])
                    Toggle(String(localized: "Рассрочка"), isOn: Binding(get: { item.isInstallment }, set: { item.installments = $0 ? 12 : nil; if !$0 { item.paidCount = nil } }))
                    if item.isInstallment {
                        Stepper(value: Binding(get: { item.installments ?? 12 }, set: { item.installments = $0 }), in: 2...120) {
                            HStack { Text(String(localized: "Всего платежей")); Spacer(); Text("\(item.installments ?? 12)").foregroundStyle(Palette.muted) }
                        }
                        Stepper(value: Binding(get: { item.paidCount ?? 0 }, set: { item.paidCount = $0 }), in: 0...(max(0, (item.installments ?? 12) - 1))) {
                            HStack { Text(String(localized: "Уже оплачено")); Spacer(); Text("\(item.paidCount ?? 0)").foregroundStyle(Palette.muted) }
                        }
                    }
                    Toggle(String(localized: "Это подписка"), isOn: $item.isSubscription)
                }
            }
            if !isNew {
                Section { Button(String(localized: "Удалить подписку"), role: .destructive) { confirmDelete = true } }
            }
        }
        .navigationTitle(isNew ? String(localized: "Новая подписка") : String(localized: "Подписка"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !embedded {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(String(localized: "Готово")) { save() }
                    .fontWeight(.semibold)
                    .disabled(item.name.trimmingCharacters(in: .whitespaces).isEmpty || item.amount <= 0)
            }
        }
        .sheet(isPresented: $picking) { CategoryPickerSheet(kind: item.kind, selection: $item.categoryID).environment(store) }
        .sheet(isPresented: $look) { SubAppearanceSheet(item: $item) }
        .alert(String(localized: "Новый список"), isPresented: $newList) {
            TextField(String(localized: "Например, «Семья»"), text: $listDraft)
            Button(String(localized: "Готово")) {
                let t = listDraft.trimmingCharacters(in: .whitespaces)
                if !t.isEmpty { item.list = t }
            }
            Button(String(localized: "Отмена"), role: .cancel) {}
        }
        .confirmationDialog(String(localized: "Удалить «\(item.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
            Button(String(localized: "Удалить"), role: .destructive) {
                let r = item
                store.change { d in
                    d.recurring.removeAll { $0.id == r.id }
                    d.log(.deleted, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
                }
                if r.hasPhoto == true { SubPhoto.remove(r.id) }
                finish()
            }
        }
        .task {
            #if DEBUG
            if DebugFlags.args.contains("-subs-look") { try? await Task.sleep(for: .milliseconds(1500)); look = true }
            #endif
        }
    }

    /// Шапка-витрина: свет цвета сервиса, крупный значок по центру, под ним сумма и когда следующий платёж.
    private var header: some View {
        let c = Color(hex: item.colorHex)
        let days = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: item.nextDate)).day ?? 0
        return Section {
            VStack(spacing: DS.s12) {
                Button { look = true } label: {
                    SubIcon(item, size: 108)
                        // Свечение мягче и в пределах шапки — не обрезается о край навигации.
                        .background(Circle().fill(c.opacity(0.4)).blur(radius: 26).scaleEffect(1.25))
                        .overlay(alignment: .topTrailing) {
                            Image(systemName: "pencil").font(.footnote.weight(.bold)).foregroundStyle(Palette.ink)
                                .frame(width: 34, height: 34).glass(Circle())
                                .offset(x: 8, y: -6)
                        }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text(String(localized: "Изменить вид")))
                .padding(.top, DS.s24)
                Text(item.name.isEmpty ? String(localized: "Новая подписка") : item.name)
                    .font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Button { amountPad = true } label: {
                    if item.amount > 0 {
                        HStack(alignment: .firstTextBaseline, spacing: DS.s4) {
                            Text(Money.format(item.amount, item.currency))
                                .font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).monospacedDigit()
                                .foregroundStyle(Palette.ink).contentTransition(.numericText(value: item.amount))
                            if item.oneTime != true {
                                Text("/ " + item.scheduleTitle.lowercased()).font(.body).foregroundStyle(Palette.muted).lineLimit(1)
                            }
                        }
                    } else {
                        Label(String(localized: "Указать сумму"), systemImage: "plus")
                            .font(.headline).foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s16).frame(height: 40).glass(Capsule())
                    }
                }
                .buttonStyle(PressStyle())
                HStack(spacing: DS.s6) {
                    Circle().fill(days <= 1 ? Palette.coral : c).frame(width: 7, height: 7)
                    Text(days <= 0 ? String(localized: "Платёж сегодня") : days == 1 ? String(localized: "Платёж завтра")
                         : String(localized: "Платёж через \(days) дн. · \(DayFormat.dayMonth(item.nextDate))"))
                        .font(.subheadline.weight(.medium)).foregroundStyle(days <= 1 ? Palette.coral : Palette.muted)
                }
                .padding(.horizontal, DS.s12).frame(height: 30)
                .background(Capsule().fill(Palette.ink.opacity(0.06)))
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, DS.s8)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .animation(.snappy, value: item.amount)
            .sheet(isPresented: $amountPad) {
                SubAmountPad(amount: $item.amount, currency: $item.currency, rate: item.oneTime == true ? 0 : item.perMonthRate)
                    .environment(store)
                    .presentationDetents([.height(600), .large])
                    .themedSheet(Color(hex: item.colorHex))
            }
        }
    }

    private func save() {
        var r = item
        r.name = r.name.trimmingCharacters(in: .whitespaces)
        r.nextDate = Cal.current.startOfDay(for: r.nextDate).addingTimeInterval(9 * 3600)
        if r.serviceID == nil, let s = ServiceCatalog.match(r.name) { r.serviceID = s.id; if r.subCat == nil { r.subCat = s.cat.rawValue } }
        store.change { d in
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                d.recurring[i] = r
                d.log(.edited, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
            } else {
                d.recurring.append(r)
                d.log(.added, type: String(localized: "Платёж"), title: r.name, amount: r.amount, currency: r.currency, symbol: "arrow.triangle.2.circlepath", color: r.colorHex)
            }
            _ = d.postDueRecurring()
            d.syncSplit(r.id)
        }
        Haptic.success()
        store.show(isNew ? String(localized: "Подписка добавлена") : String(localized: "Сохранено"))
        if store.settings.paymentReminders {
            Task {
                _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
                await MainActor.run { Reminder.schedulePayments(store.data) }
            }
        }
        finish()
    }

    private func finish() {
        if let onDone { onDone() } else { dismiss() }
    }
}

// MARK: - Вид значка

struct SubAppearanceSheet: View {
    @Binding var item: RecurringPayment
    @Environment(\.dismiss) private var dismiss
    @State private var tab = 0
    @State private var photo: PhotosPickerItem?
    @State private var emojiDraft = ""

    static let emojis = ["📺", "🎬", "🎵", "🎧", "🎮", "📱", "💻", "☁️", "🛒", "💊", "💪", "🎓", "📚", "🏠", "💡", "🚗", "✈️", "🍔", "☕", "🍺", "🍕", "🤖", "👾", "🕶️", "💼", "💰", "🏦", "🔒", "🔑", "📅", "⭐", "🎤", "🎨", "🎭", "🧘", "🏊", "🚴", "🐶", "📰", "✏️"]
    static let symbols = ["creditcard.fill", "basketball.fill", "building.columns.fill", "cart.fill", "bag.fill", "play.tv.fill", "music.note", "gamecontroller.fill",
                          "icloud.fill", "phone.fill", "wifi", "bolt.fill", "drop.fill", "house.fill", "car.fill", "airplane", "cross.case.fill", "pills.fill",
                          "graduationcap.fill", "briefcase.fill", "lock.fill", "key.fill", "calendar", "globe.europe.africa.fill", "star.fill", "book.fill",
                          "newspaper.fill", "camera.fill", "paintpalette.fill", "sparkles", "heart.fill", "leaf.fill", "dumbbell.fill", "film.fill", "headphones", "envelope.fill"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s20) {
                    SubIcon(item, size: 112).padding(.top, DS.s8)
                    // Как это будет выглядеть в списке — сразу видно, читается ли значок.
                    HStack(spacing: DS.s12) {
                        SubIcon(item, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name.isEmpty ? String(localized: "Новая подписка") : item.name).font(.subheadline.weight(.medium)).lineLimit(1)
                            Text(item.scheduleTitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if item.amount > 0 {
                            Text(Money.format(item.amount, item.currency)).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                        }
                    }
                    .padding(DS.s12)
                    .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
                    .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: item.colorHex).opacity(0.25), .clear], startPoint: .leading, endPoint: .trailing)))
                    .animation(.snappy, value: item.colorHex)
                    Segments(selection: $tab, items: [(0, String(localized: "Цвет")), (1, String(localized: "Эмодзи")), (2, String(localized: "Символ")), (3, String(localized: "Фото"))])
                    colors
                    switch tab {
                    case 1: emojiGrid
                    case 2: symbolGrid
                    case 3: photoPane
                    default: colorPane
                    }
                }
                .padding(DS.s16)
            }
            .backdrop(Color(hex: item.colorHex))
            .navigationTitle(String(localized: "Вид"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() }.fontWeight(.semibold) } }
            .sensoryFeedback(.selection, trigger: item.colorHex)
            .onChange(of: photo) { _, p in
                guard let p else { return }
                Task {
                    if let data = try? await p.loadTransferable(type: Data.self), let img = UIImage(data: data) {
                        SubPhoto.save(img, for: item.id)
                        await MainActor.run {
                            item.hasPhoto = true; item.iconEmoji = nil; item.iconSymbol = nil
                            if let c = SubPhoto.averageColor(img) { item.colorHex = c }
                        }
                    }
                }
            }
        }
        .presentationDetents([.large])
    }

    /// Цвета каруселью в одну линию: выбранный крупнее и с кольцом, лента сама доезжает до него.
    private var colors: some View {
        let list: [UInt32] = (item.service.map { [$0.color] } ?? []) + Palette.swatches.filter { $0 != item.service?.color }
        return ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: DS.s12) {
                    ForEach(list, id: \.self) { c in
                        swatch(c, label: c == item.service?.color ? String(localized: "Как у сервиса") : nil).id(c)
                    }
                }
                .padding(.horizontal, DS.s16).padding(.vertical, DS.s12)
            }
            .scrollIndicators(.hidden)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
            .onAppear { proxy.scrollTo(item.colorHex, anchor: .center) }
        }
        .sensoryFeedback(.selection, trigger: item.colorHex)
    }

    private func swatch(_ c: UInt32, label: String?) -> some View {
        let on = item.colorHex == c
        return Button { withAnimation(.spring(duration: 0.3, bounce: 0.35)) { item.colorHex = c } } label: {
            Circle().fill(LinearGradient(colors: [Color(hex: c).opacity(0.85), Color(hex: c)], startPoint: .top, endPoint: .bottom))
                .frame(width: on ? 46 : 38, height: on ? 46 : 38)
                .overlay(Circle().strokeBorder(Palette.ink, lineWidth: on ? 2.5 : 0).padding(-5))
                .overlay { if label != nil { Image(systemName: "sparkles").font(.caption.weight(.bold)).foregroundStyle(isLightHex(c) ? .black : .white) } }
                .shadow(color: Color(hex: c).opacity(on ? 0.45 : 0), radius: 8, y: 3)
                .frame(width: 52, height: 52)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(label ?? String(localized: "Цвет")))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var colorPane: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Цвет плашки, свечения в календаре и карточке подписки.")).font(.footnote).foregroundStyle(Palette.muted)
            if item.iconEmoji != nil || item.iconSymbol != nil || item.hasPhoto == true {
                Button(String(localized: "Вернуть знак сервиса")) {
                    item.iconEmoji = nil; item.iconSymbol = nil
                    if item.hasPhoto == true { SubPhoto.remove(item.id); item.hasPhoto = nil }
                    if let s = item.service { item.colorHex = s.color }
                }
                .font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var emojiGrid: some View {
        VStack(spacing: DS.s12) {
            TextField(String(localized: "Свой эмодзи"), text: $emojiDraft)
                .padding(DS.s12).background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(.surface))
                .onChange(of: emojiDraft) { _, v in
                    if let last = v.last, String(last).isEmojiIcon { setEmoji(String(last)) }
                    if !emojiDraft.isEmpty { emojiDraft = "" }
                }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: DS.s10) {
                ForEach(Self.emojis, id: \.self) { e in
                    let on = item.iconEmoji == e
                    Button { setEmoji(e) } label: {
                        Text(e).font(.system(size: 28)).frame(maxWidth: .infinity, minHeight: 50)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(on ? Color(hex: item.colorHex).opacity(0.3) : Palette.ink.opacity(0.04)))
                            .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(Color(hex: item.colorHex), lineWidth: on ? 2 : 0))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(DS.s12)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        }
    }

    private var symbolGrid: some View {
        // Символы сразу на плашке цвета подписки — видно готовый значок.
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: DS.s10) {
            ForEach(Self.symbols, id: \.self) { s in
                let on = item.iconSymbol == s
                Button { item.iconSymbol = s; item.iconEmoji = nil; dropPhoto() } label: {
                    Image(systemName: s).font(.system(.title3, weight: .semibold))
                        .foregroundStyle(on ? .white : Color(hex: item.colorHex))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Color(hex: item.colorHex).opacity(on ? 0.9 : 0.14)))
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        .animation(.snappy, value: item.iconSymbol)
    }

    private var photoPane: some View {
        VStack(spacing: DS.s14) {
            if item.hasPhoto == true {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Label(String(localized: "Масштаб"), systemImage: "plus.magnifyingglass").foregroundStyle(Palette.muted)
                    Slider(value: Binding(get: { item.photoScale ?? 1 }, set: { item.photoScale = $0 }), in: 1...2.5)
                        .tint(Palette.control)
                }
                .card(padding: 16, radius: 22)
            }
            PhotosPicker(selection: $photo, matching: .images) {
                VStack(spacing: DS.s10) {
                    Image(systemName: item.hasPhoto == true ? "photo.on.rectangle.angled" : "photo.badge.plus")
                        .font(.system(size: 30, weight: .semibold)).foregroundStyle(Color(hex: item.colorHex))
                        .frame(width: 64, height: 64)
                        .background(Circle().fill(Color(hex: item.colorHex).opacity(0.16)))
                    Text(item.hasPhoto == true ? String(localized: "Выбрать другое фото") : String(localized: "Выбрать своё фото"))
                        .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                }
                .frame(maxWidth: .infinity).padding(.vertical, DS.s24)
                .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
                .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Palette.ink.opacity(0.14), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
            }
            .buttonStyle(PressStyle())
            Text(String(localized: "Цвет плашки подберётся по фото. Фото хранится только на телефоне.")).font(.footnote).foregroundStyle(Palette.muted)
        }
    }

    private func setEmoji(_ e: String) {
        item.iconEmoji = e; item.iconSymbol = nil; dropPhoto()
    }

    private func dropPhoto() {
        if item.hasPhoto == true { SubPhoto.remove(item.id); item.hasPhoto = nil }
    }
}
