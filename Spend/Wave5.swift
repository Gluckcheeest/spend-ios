import Charts
import SwiftUI

// MARK: - Гарантии

struct WarrantiesView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: Warranty?
    @State private var adding = false

    var body: some View {
        let list = store.data.warranties.sorted { $0.expires < $1.expires }
        let active = list.filter { $0.daysLeft >= 0 }, expired = list.filter { $0.daysLeft < 0 }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                if list.isEmpty {
                    EmptyState(symbol: "checkmark.shield.fill", title: String(localized: "Гарантии под рукой"),
                               subtitle: String(localized: "Запишите покупку и срок гарантии — Embera покажет, сколько осталось, и напомнит заранее."),
                               tint: Palette.sky, button: String(localized: "Добавить гарантию")) { adding = true }
                }
                if !list.isEmpty { summary(active) }
                if !active.isEmpty { Text(String(localized: "Действуют")).font(.headline).padding(.top, DS.s4).padding(.horizontal, DS.s4) }
                ForEach(active) { w in Button { editing = w } label: { row(w) }.buttonStyle(PressStyle()) }
                if !expired.isEmpty {
                    Text(String(localized: "Истекли")).font(.headline).padding(.top, DS.s8)
                    ForEach(expired) { w in Button { editing = w } label: { row(w).opacity(0.5) }.buttonStyle(.plain) }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.income)
        .navigationTitle(String(localized: "Гарантии"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } } }
        .sheet(isPresented: $adding) { WarrantyEditor(item: nil).environment(store) }
        .sheet(item: $editing) { w in WarrantyEditor(item: w).environment(store) }
    }

    /// Сводка сверху: сколько вещей под защитой, на какую сумму и что истекает первым.
    private func summary(_ active: [Warranty]) -> some View {
        let d = store.data
        let value = active.reduce(0) { $0 + d.convert($1.price ?? 0, from: $1.currency, to: d.base) }
        let next = active.first
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: DS.s4) {
                    Eyebrow(String(localized: "Под защитой"), tint: Palette.sky)
                    Text(verbatim: "\(active.count)").font(.system(size: DS.fixed(44), weight: .bold, design: .rounded)).monospacedDigit()
                    if value > 0 {
                        Text(String(localized: "вещей на \(Money.format(value, d.base))")).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                }
                Spacer()
                Image(systemName: "checkmark.shield.fill").font(.system(size: DS.fixed(30), weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 64, height: 64)
                    .background(Circle().fill(LinearGradient(colors: [Palette.sky, Palette.blue], startPoint: .top, endPoint: .bottom)))
                    .shadow(color: Palette.sky.opacity(0.4), radius: 12, y: 4)
            }
            if let next {
                HStack(spacing: DS.s8) {
                    Image(systemName: "hourglass").font(.footnote.weight(.semibold)).foregroundStyle(next.daysLeft < 30 ? Palette.coral : Palette.amber)
                    Text(String(localized: "Первой истечёт «\(next.name)» — \(DayFormat.dayMonth(next.expires))")).font(.footnote.weight(.medium)).lineLimit(2)
                }
                .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                .background(Capsule().fill(Palette.ink.opacity(0.06)))
            }
        }
        .card(padding: DS.s16, radius: DS.r2XL, tint: Palette.sky)
    }

    private func row(_ w: Warranty) -> some View {
        let total = max(1, Double(w.months) * 30.4)
        let left = Double(max(0, w.daysLeft))
        let tint = w.daysLeft < 0 ? Palette.muted : w.daysLeft < 30 ? Palette.coral : w.daysLeft < 90 ? Palette.amber : Palette.sky
        return VStack(alignment: .leading, spacing: DS.s10) {
            HStack(spacing: DS.s12) {
                ZStack {
                    ProgressRing(progress: left / total, lineWidth: 4, tint: tint)
                    Image(systemName: w.daysLeft < 0 ? "xmark.shield.fill" : "checkmark.shield.fill")
                        .font(.headline).foregroundStyle(tint)
                }
                .frame(width: DS.iconL, height: DS.iconL)
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(w.name).font(.system(.body, design: .rounded).weight(.semibold))
                    Text([w.store, DayFormat.dayMonth(w.purchased)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: DS.s2) {
                    Text(w.daysLeft < 0 ? String(localized: "истекла") : String(localized: "\(w.daysLeft) дн.")).font(.system(.headline, design: .rounded)).foregroundStyle(tint)
                    Text(String(localized: "до \(DayFormat.chip(w.expires))")).font(.caption2).foregroundStyle(Palette.muted)
                }
            }
            RulerBar(fraction: (left) / max(total, 0.0001)).tint(tint)
        }
        .card(padding: 14, radius: 22)
    }
}

struct WarrantyEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let item: Warranty?
    @State private var w = Warranty(name: "")

    var body: some View {
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: "checkmark.shield.fill", color: Palette.blue, title: w.name, amount: w.price, currency: w.currency)
                Section {
                    IconField(symbol: "bag.fill") { TextField(String(localized: "Что купили"), text: $w.name) }
                    IconField(symbol: "storefront.fill") { TextField(String(localized: "Магазин"), text: $w.store) }
                    IconField(symbol: "calendar") { DatePicker(String(localized: "Дата покупки"), selection: $w.purchased, in: ...Date(), displayedComponents: .date) }
                    IconField(symbol: "checkmark.shield.fill") {
                        Stepper(value: $w.months, in: 1...120) {
                            HStack { Text(String(localized: "Гарантия")); Spacer(); Text(String(localized: "\(w.months) мес")).foregroundStyle(Palette.muted).monospacedDigit() }
                        }
                    }
                    HStack(spacing: DS.s8) {
                        ForEach([6, 12, 24, 36], id: \.self) { m in
                            let on = w.months == m
                            Button { withAnimation(.snappy) { w.months = m } } label: {
                                Text(m % 12 == 0 ? (m == 12 ? String(localized: "1 год") : String(localized: "\(m / 12) г.")) : String(localized: "\(m) мес."))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                    .frame(maxWidth: .infinity).frame(height: 34)
                                    .background(Capsule().fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.07))))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    IconField(symbol: "banknote.fill") { AmountField(placeholder: String(localized: "Цена"), value: $w.price, currency: w.currency) }
                    IconField(symbol: "text.alignleft") { TextField(String(localized: "Заметка, номер чека"), text: $w.note, axis: .vertical) }
                } footer: {
                    Text(String(localized: "Гарантия до \(DayFormat.dayMonth(w.expires)) \(String(Cal.current.component(.year, from: w.expires)))."))
                }
                if item != nil {
                    Section {
                        Button(String(localized: "Удалить"), role: .destructive) {
                            store.change { $0.warranties.removeAll { $0.id == w.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? String(localized: "Новая гарантия") : String(localized: "Гарантия"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        store.change { d in
                            if let i = d.warranties.firstIndex(where: { $0.id == w.id }) { d.warranties[i] = w } else { d.warranties.append(w) }
                        }
                        dismiss()
                    }
                    .bold().disabled(w.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { if let item { w = item } else { w.currency = store.data.base } }
        }
    }
}

// MARK: - Работа и смены

struct WorkView: View {
    @Environment(SpendStore.self) private var store
    @State private var adding = false
    @State private var editing: WorkShift?
    @State private var job: String?
    @State private var span = 1
    @State private var offset = 0
    @State private var prefill: WorkShift?
    @State private var confirmPayAll = false
    @AppStorage("workShiftStart") private var liveStart: Double = 0

    private var range: DateInterval {
        let cal = Cal.current
        let unit: Calendar.Component = span == 0 ? .weekOfYear : span == 1 ? .month : .year
        let ref = cal.date(byAdding: unit, value: offset, to: Date()) ?? Date()
        return cal.dateInterval(of: unit, for: ref) ?? DateInterval(start: ref, duration: 86_400)
    }

    private var rangeTitle: String {
        let r = range
        switch span {
        case 0: return "\(DayFormat.dayMonth(r.start)) – \(DayFormat.dayMonth(r.end.addingTimeInterval(-1)))"
        case 1: return DayFormat.month(r.start)
        default: return r.start.formatted(.dateTime.year())
        }
    }

    var body: some View {
        let all = store.data
        let jobs = all.shifts.compactMap(\.job).filter { !$0.isEmpty }.uniqued()
        let d: AppData = {
            var x = all
            if let job { x.shifts = x.shifts.filter { $0.job == job } }
            return x
        }()
        let r = range
        let inRange = d.shifts.filter { r.contains($0.date) }
        let hours = inRange.reduce(0) { $0 + $1.paidHours }
        let earned = inRange.reduce(0) { $0 + d.convert($1.earned, from: $1.currency, to: d.base) }
        let unpaidList = d.shifts.filter { !$0.paid }
        let unpaid = unpaidList.reduce(0) { $0 + d.convert($1.earned, from: $1.currency, to: d.base) }
        let byMonth = Dictionary(grouping: inRange) { Cal.current.dateInterval(of: .month, for: $0.date)?.start ?? $0.date }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                if !jobs.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: DS.s8) {
                            Button { job = nil } label: { Chip(title: String(localized: "Все работы"), active: job == nil) }.buttonStyle(.plain)
                            ForEach(jobs, id: \.self) { j in Button { job = j } label: { Chip(title: j, symbol: "briefcase.fill", active: job == j, tint: Palette.amber) }.buttonStyle(.plain) }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                liveCard(d)
                if !d.shifts.isEmpty {
                    Segments(selection: Binding(get: { span }, set: { span = $0; offset = 0 }).animation(.snappy),
                             items: [(0, String(localized: "Неделя")), (1, String(localized: "Месяц")), (2, String(localized: "Год"))])
                    PeriodPill(title: rangeTitle, canForward: offset < 0,
                               back: { withAnimation(.snappy) { offset -= 1 } }, forward: { withAnimation(.snappy) { offset += 1 } })
                    WorkHero(shifts: d.shifts, earned: earned, base: d.base, title: String(localized: "Заработано за период"))
                    // Четыре показателя одной полосой, а не россыпью полупустых плиток.
                    HStack(spacing: 0) {
                        stat(String(localized: "Часов"), hoursText(hours), "clock.fill", Palette.amber)
                        Divider().frame(height: 40)
                        stat(String(localized: "Смен"), "\(inRange.count)", "calendar", Palette.sky)
                        Divider().frame(height: 40)
                        stat(String(localized: "За час"), hours > 0 ? Money.short(earned / hours, d.base) : "—", "gauge.with.needle", Palette.income)
                        Divider().frame(height: 40)
                        stat(String(localized: "Смена"), inRange.isEmpty ? "—" : hoursText(hours / Double(inRange.count)), "timer", Palette.violet)
                    }
                    .padding(.vertical, DS.s14)
                    .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
                    if unpaid > 0 {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "hourglass").font(.title3).foregroundStyle(Palette.coral)
                                .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: Palette.coral))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "Ждёт оплаты")).font(.caption.weight(.semibold)).foregroundStyle(Palette.coral)
                                Text(Money.format(unpaid, d.base)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit().moneyPrivacy(store.hide)
                                Text(String(localized: "Смен без оплаты: \(unpaidList.count)")).font(.caption2).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Button { confirmPayAll = true } label: {
                                Text(String(localized: "Получил")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.onInk)
                                    .padding(.horizontal, DS.s14).frame(height: 36).background(Capsule().fill(Palette.ink))
                            }
                            .buttonStyle(PressStyle())
                        }
                        .card(tint: Palette.coral)
                    }
                }
                if d.shifts.isEmpty {
                    EmptyState(symbol: "clock.badge.checkmark.fill", title: String(localized: "Учёт смен"),
                               subtitle: String(localized: "Записывайте смены и часы — Embera посчитает заработок и отметит, что уже оплачено."),
                               tint: Palette.amber, button: String(localized: "Добавить смену")) { adding = true }
                } else if inRange.isEmpty {
                    Text(String(localized: "В этом периоде смен нет.")).font(.subheadline).foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, DS.s16)
                }
                ForEach(byMonth.keys.sorted(by: >), id: \.self) { m in
                    HStack {
                        Text(DayFormat.month(m)).font(.headline)
                        Spacer()
                        let list = byMonth[m] ?? []
                        Text(hoursText(list.reduce(0) { $0 + $1.paidHours })).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                    }
                    .padding(.top, DS.s6)
                    ForEach((byMonth[m] ?? []).sorted { $0.date > $1.date }) { s in
                        Button { editing = s } label: { row(s) }.buttonStyle(.plain)
                            .contextMenu {
                                if !s.paid { Button { markPaid([s]) } label: { Label(String(localized: "Оплачено"), systemImage: "checkmark.seal") } }
                                Button { var c = s; c.id = UUID(); c.date = Date(); c.paid = false; prefill = c } label: { Label(String(localized: "Повторить сегодня"), systemImage: "arrow.clockwise") }
                            }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.amber)
        .navigationTitle(String(localized: "Работа и смены"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } } }
        .sheet(isPresented: $adding) { ShiftEditor(item: nil).environment(store).presentationDetents([.large]) }
        .sheet(item: $editing) { s in ShiftEditor(item: s).environment(store).presentationDetents([.large]) }
        .sheet(item: $prefill) { s in ShiftEditor(item: nil, prefill: s).environment(store).presentationDetents([.large]) }
        .alert(String(localized: "Отметить все смены оплаченными?"), isPresented: $confirmPayAll) {
            Button(String(localized: "Отметить и записать доход")) { markPaid(store.data.shifts.filter { !$0.paid && (job == nil || $0.job == job) }) }
            Button(String(localized: "Отмена"), role: .cancel) {}
        } message: { Text(String(localized: "Каждая смена станет доходом на основном счёте.")) }
        .sensoryFeedback(.success, trigger: liveStart == 0)
    }

    private func hoursText(_ h: Double) -> String {
        let m = Int((h * 60).rounded())
        return m % 60 == 0 ? String(localized: "\(m / 60) ч") : String(localized: "\(m / 60) ч \(m % 60) мин")
    }

    private func markPaid(_ list: [WorkShift]) {
        let ids = Set(list.map(\.id))
        store.change { d in
            for i in d.shifts.indices where ids.contains(d.shifts[i].id) && !d.shifts[i].paid {
                d.shifts[i].paid = true
                let s = d.shifts[i]
                d.add(Txn(kind: .income, amount: s.earned, currency: s.currency, accountID: d.defaultAccount?.id,
                          categoryID: d.categories.first { $0.kind == .income }?.id,
                          note: String(localized: "Смена · \(DayFormat.dayMonth(s.date))"), date: s.date, source: .manual))
            }
        }
    }

    /// Таймер смены: «Начать» запоминает время, «Закончить» открывает смену с готовыми часами.
    @ViewBuilder private func liveCard(_ d: AppData) -> some View {
        if liveStart > 0 {
            let start = Date(timeIntervalSince1970: liveStart)
            let rate = d.shifts.last?.rate ?? store.settings.hourlyRate ?? 0
            let cur = d.shifts.last?.currency ?? d.base
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                let sec = max(0, ctx.date.timeIntervalSince(start))
                VStack(alignment: .leading, spacing: DS.s12) {
                    HStack {
                        StatusPill(text: String(localized: "На смене"), tint: Palette.income, live: true)
                        Spacer()
                        Text(String(localized: "с \(start.formatted(date: .omitted, time: .shortened))")).font(.caption).foregroundStyle(Palette.muted)
                    }
                    Text(Duration.seconds(Int(sec)).formatted(.time(pattern: .hourMinuteSecond)))
                        .font(.system(size: DS.fixed(48), weight: .bold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText(countsDown: false))
                    if rate > 0 {
                        Text(String(localized: "Уже заработано ≈ \(Money.format(sec / 3600 * rate, cur))")).font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.income).monospacedDigit().moneyPrivacy(store.hide)
                    }
                    HStack(spacing: DS.s10) {
                        Button { liveStart = 0 } label: {
                            Text(String(localized: "Сбросить")).font(.headline).foregroundStyle(Palette.ink)
                                .frame(maxWidth: .infinity).frame(height: 48).glass(Capsule())
                        }
                        .buttonStyle(PressStyle())
                        Button {
                            let h = max(0.25, (sec / 3600 * 4).rounded() / 4)
                            prefill = WorkShift(date: start, hours: h, rate: rate, currency: cur, job: job ?? d.shifts.last?.job)
                            liveStart = 0
                        } label: {
                            Label(String(localized: "Закончить"), systemImage: "stop.fill").font(.headline).foregroundStyle(Palette.onInk)
                                .frame(maxWidth: .infinity).frame(height: 48).background(Capsule().fill(Palette.ink))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .card(tint: Palette.income)
            }
        } else {
            Button { liveStart = Date().timeIntervalSince1970 } label: {
                HStack(spacing: DS.s12) {
                    Image(systemName: "play.fill").font(.headline).foregroundStyle(Palette.onInk)
                        .frame(width: 44, height: 44).background(Circle().fill(Palette.ink))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Начать смену")).font(.headline).foregroundStyle(Palette.ink)
                        Text(String(localized: "Засеку время, а в конце посчитаю часы и заработок")).font(.caption).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                }
                .card(padding: 14, radius: 22)
            }
            .buttonStyle(PressStyle())
        }
    }

    private func row(_ s: WorkShift) -> some View {
        HStack(spacing: DS.s12) {
            VStack(spacing: 0) {
                Text("\(Cal.current.component(.day, from: s.date))").font(.system(.headline, design: .rounded))
                Text(s.date.formatted(.dateTime.weekday(.abbreviated))).font(.caption2).foregroundStyle(Palette.muted)
            }
            .frame(width: 42)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(String(localized: "\(String(format: "%g", s.paidHours)) ч × \(Money.format(s.rate, s.currency))")).font(.subheadline.weight(.semibold))
                let sub = [s.job ?? "", s.note, (s.breakMinutes ?? 0) > 0 ? String(localized: "перерыв \(Int(s.breakMinutes ?? 0)) мин") : ""].filter { !$0.isEmpty }.joined(separator: " · ")
                if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(Palette.muted) }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text(Money.format(s.earned, s.currency)).font(.system(.body, design: .rounded).weight(.semibold)).moneyPrivacy(store.hide)
                Text(s.paid ? String(localized: "оплачено") : String(localized: "ждёт оплаты")).font(.caption2).foregroundStyle(s.paid ? Palette.income : Palette.amber)
            }
        }
        .card(padding: 14, radius: 20)
    }

    private func stat(_ title: String, _ value: String, _ symbol: String, _ tint: Color) -> some View {
        VStack(spacing: DS.s4) {
            Image(systemName: symbol).font(.caption.weight(.semibold)).foregroundStyle(tint)
            Text(value).font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, DS.s4)
    }
}

struct ShiftEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let item: WorkShift?
    var prefill: WorkShift? = nil
    @State private var s = WorkShift(hours: 8, rate: 0, currency: "EUR")
    @State private var rate: Double?
    @State private var recordIncome = true

    var body: some View {
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: "briefcase.fill", color: Palette.amber, title: Money.format(s.hours * (rate ?? 0), s.currency))
                Section {
                    IconField(symbol: "calendar") { DatePicker(String(localized: "Дата"), selection: $s.date, displayedComponents: .date) }
                    IconField(symbol: "clock.fill") {
                        Stepper(value: $s.hours, in: 0.5...24, step: 0.5) {
                            HStack { Text(String(localized: "Часы")); Spacer(); Text(String(format: "%g", s.hours)).foregroundStyle(Palette.muted) }
                        }
                    }
                    IconField(symbol: "cup.and.saucer.fill") {
                        Stepper(value: Binding(get: { s.breakMinutes ?? 0 }, set: { s.breakMinutes = $0 > 0 ? $0 : nil }), in: 0...240, step: 15) {
                            HStack { Text(String(localized: "Перерыв")); Spacer(); Text(String(localized: "\(Int(s.breakMinutes ?? 0)) мин")).foregroundStyle(Palette.muted) }
                        }
                    }
                }
                Section {
                    IconField(symbol: "banknote.fill") { AmountField(placeholder: String(localized: "Ставка в час"), value: $rate, currency: s.currency) }
                    IconField(symbol: "dollarsign.arrow.circlepath") { CurrencyMenu(code: $s.currency) }
                    IconField(symbol: "briefcase.fill") { TextField(String(localized: "Работа (если их несколько)"), text: Binding(get: { s.job ?? "" }, set: { s.job = $0.isEmpty ? nil : $0 })) }
                    IconField(symbol: "text.alignleft") { TextField(String(localized: "Заметка, например объект"), text: $s.note) }
                } footer: {
                    Text(String(localized: "За смену: \(Money.format(s.paidHours * (rate ?? 0), s.currency))"))
                }
                Section {
                    IconField(symbol: "checkmark.seal.fill", tint: Palette.income) { Toggle(String(localized: "Оплачено"), isOn: $s.paid.animation()) }
                    if s.paid && item?.paid != true { IconField(symbol: "arrow.down.circle.fill", tint: Palette.income) { Toggle(String(localized: "Записать как доход"), isOn: $recordIncome) } }
                }
                if item != nil {
                    Section {
                        Button(String(localized: "Удалить"), role: .destructive) {
                            store.change { $0.shifts.removeAll { $0.id == s.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? String(localized: "Новая смена") : String(localized: "Смена"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.bold().disabled((rate ?? 0) <= 0)
                }
            }
            .onAppear {
                if let item { s = item; rate = item.rate } else if let prefill { s = prefill; rate = prefill.rate > 0 ? prefill.rate : (store.data.shifts.last?.rate ?? store.settings.hourlyRate) } else {
                    s.currency = store.data.base
                    rate = store.data.shifts.last?.rate ?? store.settings.hourlyRate
                }
            }
        }
    }

    private func save() {
        s.rate = rate ?? 0
        let becamePaid = s.paid && item?.paid != true
        store.change { d in
            if let i = d.shifts.firstIndex(where: { $0.id == s.id }) { d.shifts[i] = s } else { d.shifts.append(s) }
            if becamePaid && recordIncome {
                d.add(Txn(kind: .income, amount: s.earned, currency: s.currency, accountID: d.defaultAccount?.id,
                          categoryID: d.categories.first { $0.kind == .income }?.id,
                          note: String(localized: "Смена · \(DayFormat.dayMonth(s.date))"), date: s.date, source: .manual))
            }
        }
        dismiss()
    }
}

// MARK: - Бизнес

struct BusinessView: View {
    @Environment(SpendStore.self) private var store
    @State private var newClient = ""
    @State private var confirmReset = false
    @State private var sel = 0

    private func current(_ d: AppData) -> BusinessInfo {
        sel == 0 || sel > d.moreBusinesses.count ? d.business : d.moreBusinesses[sel - 1]
    }

    private func edit(_ f: @escaping (inout BusinessInfo) -> Void) {
        let i = sel
        store.change { d in
            if i == 0 || i > d.moreBusinesses.count { f(&d.business) } else { f(&d.moreBusinesses[i - 1]) }
        }
    }

    private func title(_ b: BusinessInfo, _ i: Int) -> String {
        if let n = b.name, !n.isEmpty { return n }
        return i == 0 ? String(localized: "Основной") : String(localized: "Бизнес \(i + 1)")
    }

    @State private var pickedMonth: Int?

    var body: some View {
        let d = store.data
        let b = current(d)
        let all = [d.business] + d.moreBusinesses
        let month = d.thisMonth
        let tagged = d.items(in: month).filter { t in t.tags.contains { $0.lowercased() == b.tag.lowercased() } || b.clients.contains { c in !c.isEmpty && t.merchant.localizedCaseInsensitiveContains(c) } }
        let income = tagged.filter { $0.kind == .income }.reduce(0) { $0 + d.baseAmount($1) }
        let expense = tagged.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        let tax = max(0, income - expense) * b.taxRate / 100
        GlassList {
            Section {
                BusinessHero(income: income, expense: expense, tax: tax, base: d.base)
            } footer: {
                Text(String(localized: "За \(DayFormat.monthName(Date())). Отложите на налог \(Money.format(tax, d.base)) — прибыль после налога \(Money.format(income - expense - tax, d.base))."))
            }
            // Бизнесы — лентой чипов с «+» в конце: переключение одним касанием.
            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: DS.s8) {
                        ForEach(Array(all.enumerated()), id: \.offset) { i, x in
                            let on = sel == i
                            Button { withAnimation(.snappy) { sel = i } } label: {
                                Label(title(x, i), systemImage: "briefcase.fill")
                                    .font(.subheadline.weight(.semibold)).lineLimit(1)
                                    .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                    .padding(.horizontal, DS.s14).frame(height: 38)
                                    .background(Capsule().fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.08))))
                            }
                            .buttonStyle(PressStyle())
                        }
                        Button {
                            let n = d.moreBusinesses.count + 2
                            store.change { $0.moreBusinesses.append(BusinessInfo(tag: String(localized: "бизнес") + " \(n)")) }
                            withAnimation(.snappy) { sel = d.moreBusinesses.count + 1 }
                        } label: {
                            Image(systemName: "plus").font(.subheadline.weight(.bold)).foregroundStyle(Palette.ink)
                                .frame(width: 38, height: 38).background(Circle().fill(Palette.ink.opacity(0.08)))
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel(Text(String(localized: "Добавить бизнес")))
                    }
                    .padding(.horizontal, DS.s16)
                }
                .scrollIndicators(.hidden)
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
            }
            Section {
                IconField(symbol: "textformat") {
                    TextField(String(localized: "Название"), text: Binding(get: { b.name ?? "" }, set: { v in edit { $0.name = v } }))
                }
                IconField(symbol: "number") {
                    Text(String(localized: "Тег операций"))
                    Spacer()
                    TextField("бизнес", text: Binding(get: { b.tag }, set: { v in edit { $0.tag = v } }))
                        .multilineTextAlignment(.trailing).frame(width: 140).foregroundStyle(Palette.muted)
                }
                IconField(symbol: "percent") {
                    Text(String(localized: "Налог"))
                    Spacer()
                    TextField("0", value: Binding(get: { b.taxRate }, set: { v in edit { $0.taxRate = max(0, min(100, v)) } }), format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 56).monospacedDigit()
                    Text(verbatim: "%").foregroundStyle(Palette.muted)
                }
                HStack(spacing: DS.s8) {
                    ForEach([1.0, 3, 10, 16, 20], id: \.self) { v in
                        let on = b.taxRate == v
                        Button { withAnimation(.snappy) { edit { $0.taxRate = v } } } label: {
                            Text(verbatim: "\(Int(v))%").font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                .frame(maxWidth: .infinity).frame(height: 34)
                                .background(Capsule().fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.07))))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            } footer: {
                Text(String(localized: "Сюда попадают операции с этим тегом или с клиентом в поле «Где»."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                let cal = Cal.current
                let year = cal.component(.year, from: Date())
                let months: [Double] = (1...12).map { m in
                    guard let start = cal.date(from: DateComponents(year: year, month: m, day: 1)), let i = cal.dateInterval(of: .month, for: start) else { return 0 }
                    return d.items(in: i, kind: .income).filter { t in t.tags.contains { $0.lowercased() == b.tag.lowercased() } || b.clients.contains { c in !c.isEmpty && t.merchant.localizedCaseInsensitiveContains(c) } }.reduce(0) { $0 + d.baseAmount($1) }
                }
                let mx = max(1, months.max() ?? 1)
                VStack(alignment: .leading, spacing: DS.s8) {
                    CardHeader(symbol: "chart.bar.fill", title: String(localized: "Доход по месяцам · \(String(year))"), tint: Palette.income) { EmptyView() }
                    HStack(alignment: .bottom, spacing: DS.s6) {
                        ForEach(0..<12, id: \.self) { i in
                            VStack(spacing: DS.s4) {
                                Capsule().fill(months[i] > 0 ? Palette.income.opacity(pickedMonth == nil || pickedMonth == i ? 1 : 0.35) : Palette.ink.opacity(0.08)).frame(height: max(6, CGFloat(months[i] / mx) * 90))
                                Text(cal.veryShortMonthSymbols[i]).font(.system(size: DS.fixed(9))).foregroundStyle(pickedMonth == i ? Palette.ink : Palette.muted)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                            // Касание столбца показывает доход этого месяца.
                            .onTapGesture { withAnimation(.snappy) { pickedMonth = pickedMonth == i ? nil : i } }
                            .accessibilityLabel(Text(verbatim: "\(cal.standaloneMonthSymbols[i]): \(Money.format(months[i], d.base))"))
                        }
                    }
                    .frame(height: 108, alignment: .bottom)
                    Text(pickedMonth.map { "\(cal.standaloneMonthSymbols[$0].capitalized): \(Money.format(months[$0], d.base))" } ?? String(localized: "За год: \(Money.format(months.reduce(0, +), d.base))"))
                        .font(.caption).foregroundStyle(pickedMonth == nil ? Palette.muted : Palette.ink).moneyPrivacy(store.hide)
                        .contentTransition(.opacity)
                }
                .padding(.vertical, DS.s4)
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                ForEach(b.clients, id: \.self) { c in
                    let sum = tagged.filter { $0.kind == .income && $0.merchant.localizedCaseInsensitiveContains(c) }.reduce(0) { $0 + d.baseAmount($1) }
                    HStack {
                        Text(String(c.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                            .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.violet))
                        Text(c)
                        Spacer()
                        Text(Money.format(sum, d.base)).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                }
                .onDelete { idx in edit { $0.clients.remove(atOffsets: idx) } }
                HStack {
                    TextField(String(localized: "Новый клиент"), text: $newClient).onSubmit(addClient)
                    Button(action: addClient) { Image(systemName: "plus.circle.fill").font(.title3) }.disabled(newClient.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } header: { Text(String(localized: "Клиенты")) }
            .listRowBackground(Rectangle().fill(.surface))
            if !tagged.isEmpty {
                Section(String(localized: "Операции месяца")) {
                    ForEach(tagged.sorted { $0.date > $1.date }.prefix(30)) { t in
                        HStack {
                            Text(d.title(of: t)).lineLimit(1)
                            Spacer()
                            Text(Money.signed(t.amount, t.currency, kind: t.kind)).foregroundStyle(t.kind == .income ? Palette.income : Palette.ink).moneyPrivacy(store.hide)
                        }
                        .font(.subheadline)
                    }
                }
                .listRowBackground(Rectangle().fill(.surface))
            }
            Section {
                Button(sel == 0 ? String(localized: "Сбросить бизнес-профиль") : String(localized: "Удалить этот бизнес"), role: .destructive) { confirmReset = true }
            } footer: {
                Text(String(localized: "Удаляет клиентов, налог и тег бизнеса. Сами операции остаются в истории."))
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.blue)
        .navigationTitle(String(localized: "Бизнес"))
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(String(localized: "Сбросить бизнес-профиль?"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(String(localized: "Сбросить"), role: .destructive) {
                let i = sel
                if i == 0 { store.change { $0.business = BusinessInfo() } } else {
                    sel = 0
                    store.change { d in if i - 1 < d.moreBusinesses.count { d.moreBusinesses.remove(at: i - 1) } }
                }
            }
        }
    }

    private func addClient() {
        let n = newClient.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        edit { if !$0.clients.contains(n) { $0.clients.append(n) } }
        newClient = ""
    }

    private func cell(_ title: String, _ v: Double, _ tint: Color, _ code: String) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(Money.short(v, code)).font(.system(.headline, design: .rounded)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s14)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
    }
}

// MARK: - Активы и вклады

struct AssetsView: View {
    @Environment(SpendStore.self) private var store
    @State private var adding = false
    @State private var editing: Asset?

    var body: some View {
        let d = store.data
        let total = d.assets.reduce(0) { $0 + d.convert($1.current, from: $1.currency, to: d.base) }
        let yearly = d.assets.reduce(0) { $0 + d.convert($1.current * ($1.apy ?? 0) / 100, from: $1.currency, to: d.base) }
        let invested = d.assets.reduce(0) { $0 + d.convert($1.invested ?? $1.value, from: $1.currency, to: d.base) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(String(localized: "Портфель")).font(.subheadline).foregroundStyle(Palette.muted)
                    BigAmount(value: total, currency: d.base, size: 40).moneyPrivacy(store.hide)
                    HStack(spacing: DS.s14) {
                        if invested > 0, abs(total - invested) > 0.01 {
                            Label(Money.signed(abs(total - invested), d.base, kind: total >= invested ? .income : .expense), systemImage: total >= invested ? "arrow.up.right" : "arrow.down.right")
                                .foregroundStyle(total >= invested ? Palette.income : Palette.coral)
                        }
                        if yearly > 0 {
                            Label(String(localized: "≈ \(Money.short(yearly, d.base)) в год"), systemImage: "percent").foregroundStyle(Palette.amber)
                        }
                    }
                    .font(.caption.weight(.semibold)).moneyPrivacy(store.hide)
                    Text(String(localized: "Капитал на счетах: \(Money.short(d.netWorth, d.base)) · вместе: \(Money.short(d.netWorth + total, d.base))"))
                        .font(.caption).foregroundStyle(Palette.faint).moneyPrivacy(store.hide)
                    AssetMix(parts: AssetKind.allCases.compactMap { k in
                        let v = d.assets.filter { $0.kind == k }.reduce(0) { $0 + d.convert($1.current, from: $1.currency, to: d.base) }
                        return v > 0 ? (k, v) : nil
                    })
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .card(tint: Palette.income)
                if d.assets.isEmpty {
                    EmptyState(symbol: "chart.line.uptrend.xyaxis", title: String(localized: "Вклады и инвестиции"),
                               subtitle: String(localized: "Добавьте вклад со ставкой, акции, крипту или недвижимость — увидите весь капитал и доход за год."),
                               tint: Palette.income, button: String(localized: "Добавить актив")) { adding = true }
                }
                ForEach(AssetKind.allCases) { k in
                    let list = d.assets.filter { $0.kind == k }
                    if !list.isEmpty {
                        Text(k.title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).padding(.top, DS.s4)
                        ForEach(list) { a in Button { editing = a } label: { row(a, d) }.buttonStyle(.plain) }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.income)
        .navigationTitle(String(localized: "Активы"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } } }
        .sheet(isPresented: $adding) { AssetEditor(item: nil).environment(store) }
        .sheet(item: $editing) { a in AssetEditor(item: a).environment(store) }
    }

    private func row(_ a: Asset, _ d: AppData) -> some View {
        HStack(spacing: DS.s12) {
            CategoryIcon(symbol: a.kind.symbol, color: Palette.income, size: DS.iconML)
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(a.name).font(.system(.body, design: .rounded).weight(.semibold))
                if let apy = a.apy, apy > 0 {
                    Text(String(localized: "\(String(format: "%g", apy) + "%") годовых · +\(Money.short(a.value * apy / 100 / 12, a.currency)) в мес")).font(.caption).foregroundStyle(Palette.muted)
                } else if let inv = a.invested, inv > 0 {
                    let p = (a.value - inv) / inv * 100
                    Text(String(localized: "вложено \(Money.short(inv, a.currency)) · \((p >= 0 ? "+" : "") + "\(Int(p.rounded()))%")")).font(.caption).foregroundStyle(p >= 0 ? Palette.income : Palette.coral)
                }
            }
            Spacer(minLength: DS.s8)
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text(Money.format(a.current, a.currency)).font(.system(.body, design: .rounded).weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.7).moneyPrivacy(store.hide)
                if a.current - a.value > 0.005 {
                    Text("+" + Money.format(a.current - a.value, a.currency)).font(.caption2).foregroundStyle(Palette.income).moneyPrivacy(store.hide)
                }
            }
        }
        .card(padding: 14, radius: 20)
    }
}

struct AssetEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let item: Asset?
    @State private var a = Asset(name: "", kind: .deposit, value: 0, currency: "EUR")
    @State private var value: Double?

    var body: some View {
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: a.kind.symbol, color: Palette.violet, title: a.name.isEmpty ? a.kind.title : a.name, amount: value, currency: a.currency)
                Section {
                    // Тип — плитками в ленту: видно все варианты сразу.
                    ScrollView(.horizontal) {
                        HStack(spacing: DS.s8) {
                            ForEach(AssetKind.allCases) { k in
                                let on = a.kind == k
                                Button { withAnimation(.snappy) { a.kind = k } } label: {
                                    VStack(spacing: DS.s6) {
                                        Image(systemName: k.symbol).font(.title3.weight(.medium))
                                        Text(k.title).font(.caption.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                                    }
                                    .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                    .frame(width: 92, height: 70)
                                    .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                                        .fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.06))))
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        .padding(.horizontal, DS.s16)
                    }
                    .scrollIndicators(.hidden)
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                    .sensoryFeedback(.selection, trigger: a.kind)
                }
                Section {
                    IconField(symbol: "textformat") { TextField(String(localized: "Название"), text: $a.name) }
                    IconField(symbol: "banknote.fill") { AmountField(placeholder: a.kind == .deposit ? String(localized: "Сумма при открытии") : String(localized: "Сколько стоит сейчас"), value: $value, currency: a.currency) }
                    IconField(symbol: "dollarsign.arrow.circlepath") { CurrencyMenu(code: $a.currency) }
                }
                Section {
                    IconField(symbol: "arrow.down.to.line.circle.fill") { AmountField(placeholder: String(localized: "Сколько вложено"), value: $a.invested, currency: a.currency) }
                    IconField(symbol: "percent") {
                        Text(String(localized: "Доходность в год")).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer()
                        TextField("0", value: $a.apy, format: .number).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 56).monospacedDigit()
                        Text(verbatim: "%").foregroundStyle(Palette.muted)
                    }
                    IconField(symbol: "calendar") { DatePicker(String(localized: "С какого числа"), selection: $a.start, displayedComponents: .date) }
                } footer: {
                    if let apy = a.apy, apy > 0, let v = value {
                        Text(String(localized: "Через год: \(Money.format(v * (1 + apy / 100), a.currency)), через 5 лет: \(Money.format(v * pow(1 + apy / 100, 5), a.currency)) — со сложным процентом."))
                    }
                }
                if let h = a.history, h.count > 1 {
                    Section(String(localized: "История цены")) {
                        Chart(h, id: \.date) { p in
                            LineMark(x: .value("d", p.date), y: .value("v", p.value)).foregroundStyle(Palette.income)
                            PointMark(x: .value("d", p.date), y: .value("v", p.value)).foregroundStyle(Palette.income).symbolSize(20)
                        }
                        .chartYAxis(.hidden)
                        .frame(height: 140)
                        .reveal(.leading)
                        ForEach(h.reversed(), id: \.date) { p in
                            LabeledContent(DayFormat.chip(p.date), value: Money.format(p.value, a.currency))
                        }
                    }
                }
                if item != nil {
                    Section {
                        Button(String(localized: "Удалить"), role: .destructive) {
                            store.change { $0.assets.removeAll { $0.id == a.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(item == nil ? String(localized: "Новый актив") : String(localized: "Актив"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        let newValue = value ?? 0
                        if a.kind != .deposit, newValue > 0, newValue != item?.value || (a.history ?? []).isEmpty {
                            var h = a.history ?? []
                            if h.isEmpty, let old = item?.value, old != newValue { h.append(AssetPoint(date: item?.start ?? Date(), value: old)) }
                            h.append(AssetPoint(date: Date(), value: newValue))
                            a.history = Array(h.suffix(120))
                        }
                        a.value = newValue
                        store.change { d in
                            if let i = d.assets.firstIndex(where: { $0.id == a.id }) { d.assets[i] = a } else { d.assets.append(a) }
                        }
                        dismiss()
                    }
                    .bold().disabled(a.name.trimmingCharacters(in: .whitespaces).isEmpty || (value ?? 0) <= 0)
                }
            }
            .onAppear { if let item { a = item; value = item.value } else { a.currency = store.data.base } }
        }
    }
}

// MARK: - Календарь платежей

struct PaymentsCalendarView: View {
    @Environment(SpendStore.self) private var store
    @State private var month = Date()
    @State private var selected = Cal.current.startOfDay(for: Date())
    @State private var filter = 0
    @State private var pickingMonth = false

    /// Плановые платежи месяца: день → список.
    private func planned(_ d: AppData, in m: DateInterval) -> [Date: [RecurringPayment]] {
        var out: [Date: [RecurringPayment]] = [:]
        for r in d.recurring where r.isActive && (filter == 0 || (filter == 1 && !r.isInstallment && r.kind == .expense) || (filter == 2 && r.isInstallment) || (filter == 3 && r.kind == .income)) {
            var date = r.nextDate
            var guardCount = 0
            let left = r.paymentsLeft ?? 400
            while date < m.end && guardCount < min(400, left) {
                if date >= m.start && date >= Cal.current.startOfDay(for: Date()) { out[Cal.current.startOfDay(for: date), default: []].append(r) }
                date = r.nextAfter(date)
                guardCount += 1
            }
        }
        return out
    }

    var body: some View {
        let d = store.data
        let cal = Cal.current
        let m = cal.dateInterval(of: .month, for: month) ?? DateInterval(start: month, duration: 30 * 86_400)
        let plan = planned(d, in: m)
        let spent = d.dailyExpenses(in: m)
        let days = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let offset = (cal.component(.weekday, from: m.start) - cal.firstWeekday + 7) % 7
        let symbols = Array(cal.veryShortWeekdaySymbols[(cal.firstWeekday - 1)...] + cal.veryShortWeekdaySymbols[..<(cal.firstWeekday - 1)])
        let planTotal = plan.values.flatMap { $0 }.filter { $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                Segments(selection: $filter, items: [(0, String(localized: "Все")), (1, String(localized: "Расходы")), (2, String(localized: "Рассрочки")), (3, String(localized: "Доходы"))])
                PeriodPill(title: DayFormat.month(month), onTitle: { pickingMonth = true }, back: { withAnimation(.snappy) { month = cal.date(byAdding: .month, value: -1, to: month) ?? month } }, forward: { withAnimation(.snappy) { month = cal.date(byAdding: .month, value: 1, to: month) ?? month } })
                VStack(spacing: DS.s8) {
                    HStack { ForEach(Array(symbols.enumerated()), id: \.offset) { _, s in Text(s).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted).frame(maxWidth: .infinity) } }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s4), count: 7), spacing: DS.s6) {
                        ForEach((0..<offset).map { -1 - $0 }, id: \.self) { _ in Color.clear.frame(height: DS.controlM) } // id < 0: не совпадают с днями 1…5
                        ForEach(1...days, id: \.self) { n in
                            let day = cal.date(byAdding: .day, value: n - 1, to: m.start) ?? m.start
                            let p = plan[day] ?? []
                            let s = spent[day] ?? 0
                            let isSel = cal.isDate(day, inSameDayAs: selected)
                            Button { selected = day } label: {
                                VStack(spacing: DS.s4) {
                                    Text("\(n)").font(.system(.subheadline, design: .rounded).weight(cal.isDateInToday(day) ? .heavy : .medium))
                                        .foregroundStyle(cal.isDateInToday(day) ? Palette.accent : Palette.ink)
                                    HStack(spacing: DS.s2) {
                                        ForEach(Array(p.prefix(3).enumerated()), id: \.offset) { _, r in Circle().fill(Color(hex: r.colorHex)).frame(width: 5, height: 5) }
                                        if p.isEmpty && s > 0 { Circle().fill(Palette.muted.opacity(0.6)).frame(width: 4, height: 4) }
                                    }
                                    .frame(height: 6)
                                }
                                .frame(maxWidth: .infinity).frame(height: DS.controlM)
                                .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(isSel ? Palette.ink.opacity(0.12) : Palette.ink.opacity(0.03)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .card(padding: 12, radius: 24, tint: Palette.coral)
                if planTotal > 0 {
                    HStack(spacing: DS.s10) {
                        Image(systemName: "calendar.badge.clock").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral)
                            .frame(width: 34, height: 34).background(Circle().fill(Palette.coral.opacity(0.15)))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(String(localized: "Запланировано на месяц")).font(.caption).foregroundStyle(Palette.muted)
                            Text(Money.format(planTotal, d.base)).font(.headline).monospacedDigit().moneyPrivacy(store.hide)
                        }
                        Spacer()
                        Text(String(localized: "Платежей: \(plan.values.reduce(0) { $0 + $1.count })")).font(.footnote.weight(.medium)).foregroundStyle(Palette.muted)
                    }
                    .padding(.horizontal, DS.s4)
                }
                let p = plan[selected] ?? []
                let txns = d.txns.filter { cal.isDate($0.date, inSameDayAs: selected) }.sorted { $0.date > $1.date }
                let dayTotal = p.filter { $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
                    + txns.filter { $0.kind == .expense }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
                VStack(alignment: .leading, spacing: DS.s12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(DayFormat.label(selected)).font(.headline)
                        Spacer()
                        if dayTotal > 0 { Text(Money.format(dayTotal, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted).moneyPrivacy(store.hide) }
                    }
                    if p.isEmpty && txns.isEmpty {
                        HStack(spacing: DS.s10) {
                            Image(systemName: "sun.max").font(.title3).foregroundStyle(Palette.amber)
                            Text(String(localized: "Ни платежей, ни трат")).font(.subheadline).foregroundStyle(Palette.muted)
                        }
                        .padding(.vertical, DS.s4)
                    }
                    if !p.isEmpty {
                        Eyebrow(String(localized: "Платежи"), tint: Palette.coral)
                        ForEach(p) { r in
                            HStack(spacing: DS.s12) {
                                SubIcon(r, size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name).font(.body.weight(.medium)).lineLimit(1)
                                    Text(r.isInstallment ? String(localized: "Рассрочка") : r.scheduleTitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                                }
                                Spacer(minLength: DS.s8)
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(Money.signed(r.amount, r.currency, kind: r.kind)).font(.body.weight(.medium)).monospacedDigit().moneyPrivacy(store.hide)
                                    if r.currency != d.base {
                                        Text(verbatim: "≈ " + Money.format(d.convert(r.amount, from: r.currency, to: d.base), d.base)).font(.caption2).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                                    }
                                }
                            }
                        }
                    }
                    if !txns.isEmpty {
                        Eyebrow(String(localized: "Записано"), tint: Palette.income)
                        ForEach(txns) { t in
                            let c = d.category(t.categoryID)
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: c?.symbol ?? t.kind.symbol, color: Color(hex: c?.colorHex ?? 0x94A3B8), size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(d.title(of: t)).font(.body.weight(.medium)).lineLimit(1)
                                    Text(c?.name ?? t.kind.title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                                }
                                Spacer(minLength: DS.s8)
                                Text(Money.signed(t.amount, t.currency, kind: t.kind)).font(.body.weight(.medium)).monospacedDigit()
                                    .foregroundStyle(t.kind == .income ? Palette.income : Palette.ink).moneyPrivacy(store.hide)
                            }
                        }
                    }
                }
                .card()
                .animation(.snappy, value: selected)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.indigo)
        .sheet(isPresented: $pickingMonth) {
            MonthPickerSheet(selected: month, maxDate: Cal.current.date(byAdding: .year, value: 5, to: Date()) ?? Date()) { date in
                withAnimation(.snappy) { month = date; selected = Cal.current.startOfDay(for: date) }
            }
            .themedSheet(Palette.indigo)
        }
        .navigationTitle(String(localized: "Календарь платежей"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
