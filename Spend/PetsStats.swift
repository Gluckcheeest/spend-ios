import Charts
import SwiftUI

// MARK: - Аналитика «Питомцы»: все вместе или один питомец

struct PetsStatsView: View {
    @Environment(SpendStore.self) private var store
    /// Экран одного питомца; nil — все питомцы.
    var petID: UUID? = nil

    @State private var period: Period = .month
    @State private var anchor = Date()
    @State private var customStart = Cal.current.date(byAdding: .month, value: -2, to: Date()) ?? Date()
    @State private var customEnd = Date()
    @State private var pickingRange = false
    @State private var scrub: Date?
    @State private var editing: Pet?
    @State private var glow = 0

    init(petID: UUID? = nil, from interval: DateInterval? = nil) {
        self.petID = petID
        // Открыли из общей аналитики — тот же период, что был там.
        guard let interval else { return }
        // Сравниваем с тем же расчётом месяца, что и везде (учитывает свой первый день месяца).
        if Period.month.interval(containing: interval.start) == interval {
            _period = State(initialValue: .month); _anchor = State(initialValue: interval.start)
        } else if Period.year.interval(containing: interval.start) == interval {
            _period = State(initialValue: .year); _anchor = State(initialValue: interval.start)
        } else {
            _period = State(initialValue: .custom)
            _customStart = State(initialValue: interval.start)
            _customEnd = State(initialValue: interval.end.addingTimeInterval(-1))
        }
    }

    // MARK: Период

    private var interval: DateInterval {
        if period == .custom {
            let a = Cal.current.startOfDay(for: min(customStart, customEnd))
            let b = Cal.current.date(byAdding: .day, value: 1, to: Cal.current.startOfDay(for: max(customStart, customEnd))) ?? a
            return DateInterval(start: a, end: b)
        }
        return period.interval(containing: anchor)
    }
    private var isCurrent: Bool { period == .custom || interval.contains(Date()) }

    private var compareLabel: String {
        switch period {
        case .month: String(localized: "к прошлому месяцу")
        case .year: String(localized: "к прошлому году")
        default: String(localized: "к прошлому периоду")
        }
    }

    // MARK: Суммы

    /// Сколько из траты приходится на этот экран: доля питомца или вся сумма.
    private func amount(_ d: AppData, _ t: Txn) -> Double { petID.map { d.petShare(t, $0) } ?? d.baseAmount(t) }
    private func list(_ d: AppData, _ iv: DateInterval) -> [Txn] { d.petTxns(in: iv).filter { amount(d, $0) > 0.0001 } }
    private func total(_ d: AppData, _ iv: DateInterval) -> Double { list(d, iv).reduce(0) { $0 + amount(d, $1) } }

    var body: some View {
        let d = store.data
        let pet = d.pet(petID)
        let items = list(d, interval)
        let sum = items.reduce(0) { $0 + amount(d, $1) }
        let everSpent = !d.petTxns(in: DateInterval(start: .distantPast, end: .distantFuture)).filter { amount(d, $0) > 0 }.isEmpty
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if let pet { petHeader(pet).entrance(0) }
                periodBar.entrance(1)
                if !everSpent {
                    empty(d, pet: pet).entrance(2)
                } else {
                    hero(d, sum: sum).entrance(2)
                    if petID == nil { byPets(d).entrance(3) }
                    bySubcategory(d, items: items, sum: sum).entrance(4)
                    monthly(d).entrance(5)
                    average(d).entrance(6)
                    txnList(d, items: items).entrance(7)
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s24)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop(PetStyle.glow(pet?.tint))
        .animation(DS.Motion.move, value: interval)
        .haptic(.selection, trigger: glow)
        .navigationTitle(pet?.name ?? String(localized: "Питомцы"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let pet {
                    Button { editing = pet } label: { Image(systemName: "pencil").spokenSymbol("pencil") }
                        .accessibilityLabel(String(localized: "Изменить"))
                } else {
                    NavigationLink { PetsView() } label: { Image(systemName: "pawprint").spokenSymbol("pawprint") }
                        .accessibilityLabel(String(localized: "Мои питомцы"))
                }
            }
        }
        .sheet(item: $editing) { p in PetEditor(pet: p, isNew: false).environment(store) }
        .sheet(isPresented: $pickingRange) {
            NavigationStack {
                SpendForm {
                    DatePicker(String(localized: "С"), selection: $customStart, in: ...Date(), displayedComponents: .date)
                    DatePicker(String(localized: "По"), selection: $customEnd, in: ...Date(), displayedComponents: .date)
                }
                .navigationTitle(String(localized: "Свой период"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { pickingRange = false; glow += 1 } } }
            }
            .presentationDetents([.height(260)])
        }
    }

    // MARK: Шапка питомца

    private func petHeader(_ p: Pet) -> some View {
        HStack(spacing: DS.s14) {
            PetAvatar(pet: p, size: 64)
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(p.name).font(.system(.title2, design: .rounded).weight(.bold)).lineLimit(1)
                HStack(spacing: DS.s6) {
                    Text(p.species.title)
                    if p.isArchived { StatusPill(text: String(localized: "В архиве"), tint: Palette.muted) }
                }
                .font(.subheadline).foregroundStyle(Palette.muted)
            }
            Spacer()
        }
        .padding(.top, DS.s8)
    }

    // MARK: Период

    private var periodBar: some View {
        VStack(spacing: DS.s10) {
            Segments(selection: Binding(get: { period }, set: { p in
                withAnimation(DS.Motion.move) { period = p; if p != .custom { anchor = Date() } }
                glow += 1
                if p == .custom { pickingRange = true }
            }), items: [(.month, String(localized: "Месяц")), (.year, String(localized: "Год")), (.custom, String(localized: "Свой период"))])
            PeriodPill(title: period == .custom ? "\(DayFormat.dayMonth(interval.start)) – \(DayFormat.dayMonth(interval.end.addingTimeInterval(-1)))" : period.label(anchor),
                       canBack: period != .custom, canForward: period != .custom && !isCurrent,
                       onTitle: period == .custom ? { pickingRange = true } : nil,
                       back: { anchor = period.shift(anchor, by: -1); glow += 1 },
                       forward: { anchor = period.shift(anchor, by: 1); glow += 1 })
        }
    }

    // MARK: Итог и сравнение

    private func hero(_ d: AppData, sum: Double) -> some View {
        let prev = total(d, d.previousInterval(interval))
        let tint = d.pet(petID).map { Color(hex: $0.tint) } ?? PetStyle.tint
        return VStack(alignment: .leading, spacing: DS.s10) {
            Eyebrow(String(localized: "Потрачено"), tint: tint)
            BigAmount(value: sum, currency: d.base, size: 44, roll: true).moneyPrivacy(store.hide)
            if prev > 0.005 {
                let delta = (sum - prev) / prev
                HStack(spacing: DS.s8) {
                    StatusPill(text: (delta >= 0 ? "+" : "−") + abs(delta).formatted(.percent.precision(.fractionLength(0))),
                               tint: delta > 0.05 ? Palette.coral : delta < -0.05 ? Palette.income : Palette.muted)
                    Text("\(compareLabel) · \(Money.format(prev, d.base))")
                        .font(.footnote).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                }
            } else {
                Text(String(localized: "В прошлом периоде трат не было"))
                    .font(.footnote).foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: tint)
    }

    // MARK: По питомцам

    private func byPets(_ d: AppData) -> some View {
        let parts: [(pet: Pet?, value: Double)] = (d.pets.map { ($0, d.petSpend($0.id, in: interval)) } + [(nil, d.petSpend(nil, in: interval))])
            .filter { $0.1 > 0.005 }.sorted { $0.1 > $1.1 }
        let sum = parts.reduce(0) { $0 + $1.value }
        return VStack(alignment: .leading, spacing: DS.s12) {
            CardHeader(symbol: "pawprint.fill", title: String(localized: "По питомцам"), tint: PetStyle.tint) { EmptyView() }
            if parts.isEmpty {
                Text(String(localized: "За этот период трат на питомцев нет")).font(.footnote).foregroundStyle(Palette.muted)
            }
            ForEach(parts.indices, id: \.self) { i in
                let part = parts[i]
                let share = sum > 0 ? part.value / sum : 0
                if let p = part.pet {
                    NavigationLink { PetsStatsView(petID: p.id, from: interval) } label: {
                        shareRow(icon: AnyView(PetAvatar(pet: p, size: 36)), title: p.name, value: part.value, share: share, color: Color(hex: p.tint), chevron: true)
                    }
                    .buttonStyle(PressStyle())
                } else {
                    shareRow(icon: AnyView(CategoryIcon(symbol: "pawprint.fill", color: Palette.muted, size: 36)),
                             title: String(localized: "Общее"), value: part.value, share: share, color: Palette.muted, chevron: false)
                }
            }
            if d.pets.isEmpty {
                NavigationLink { PetsView() } label: {
                    Label(String(localized: "Добавить питомца"), systemImage: "plus").font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.plain).foregroundStyle(Palette.ink)
            }
        }
        .card()
    }

    private func shareRow(icon: AnyView, title: String, value: Double, share: Double, color: Color, chevron: Bool) -> some View {
        VStack(spacing: DS.s6) {
            HStack(spacing: DS.s12) {
                icon
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                Spacer(minLength: DS.s8)
                Text(share.formatted(.percent.precision(.fractionLength(0)))).font(.caption).foregroundStyle(Palette.muted).monospacedDigit()
                Text(Money.format(value, store.data.base)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink)
                    .moneyPrivacy(store.hide)
                if chevron { Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Palette.faint) }
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.ink.opacity(0.07))
                    Capsule().fill(color).frame(width: max(4, geo.size.width * share))
                }
            }
            .frame(height: 4)
            .padding(.leading, 48)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: По подкатегориям

    private func bySubcategory(_ d: AppData, items: [Txn], sum: Double) -> some View {
        var sums: [String: Double] = [:]
        for t in items { sums[t.categoryID ?? "pets", default: 0] += amount(d, t) }
        let rows = sums.sorted { $0.value > $1.value }
        return VStack(alignment: .leading, spacing: DS.s12) {
            CardHeader(symbol: "square.grid.2x2.fill", title: String(localized: "На что"), tint: PetStyle.tint) { EmptyView() }
            if rows.isEmpty {
                Text(String(localized: "За этот период трат нет")).font(.footnote).foregroundStyle(Palette.muted)
            }
            ForEach(rows, id: \.key) { r in
                let c = d.category(r.key)
                shareRow(icon: AnyView(CategoryIcon(symbol: c?.symbol ?? "pawprint.fill", color: Color(hex: c?.colorHex ?? 0xD6A36A), size: 36)),
                         title: c?.name ?? String(localized: "Питомцы"), value: r.value, share: sum > 0 ? r.value / sum : 0,
                         color: PetStyle.tint, chevron: false)
            }
        }
        .card()
    }

    // MARK: По месяцам

    private func monthly(_ d: AppData) -> some View {
        let end = min(interval.end, Date())
        let months: [(Date, Double)] = (0..<12).reversed().compactMap { i in
            guard let day = Cal.current.date(byAdding: .month, value: -i, to: end.addingTimeInterval(-1)),
                  let iv = Cal.current.dateInterval(of: .month, for: day) else { return nil }
            return (iv.start, total(d, iv))
        }
        let used = months.filter { $0.1 > 0 }
        let avg = used.isEmpty ? 0 : used.reduce(0) { $0 + $1.1 } / Double(used.count)
        let picked: (Date, Double)? = scrub.flatMap { at in months.min { abs($0.0.timeIntervalSince(at)) < abs($1.0.timeIntervalSince(at)) } }
        let tint = d.pet(petID).map { Color(hex: $0.tint) } ?? PetStyle.tint
        return VStack(alignment: .leading, spacing: DS.s10) {
            CardHeader(symbol: "chart.bar.fill", title: String(localized: "По месяцам"), tint: tint) { EmptyView() }
            Chart {
                ForEach(months, id: \.0) { m in
                    BarMark(x: .value("m", m.0, unit: .month), y: .value("v", m.1))
                        .foregroundStyle(tint.opacity(picked == nil || picked?.0 == m.0 ? 1 : 0.4)).cornerRadius(4)
                }
                if avg > 0 {
                    RuleMark(y: .value("avg", avg)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Palette.muted)
                }
                if let picked {
                    RuleMark(x: .value("m", picked.0, unit: .month)).foregroundStyle(.clear)
                        .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ScrubCallout(title: picked.0.formatted(.dateTime.month(.wide).year()), value: store.hide ? "•••" : Money.format(picked.1, d.base))
                        }
                }
            }
            .chartXSelection(value: $scrub)
            .haptic(.selection, trigger: picked?.0)
            .chartYAxis(.hidden)
            .chartXAxis { AxisMarks(values: .stride(by: .month, count: 2)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
            .frame(height: 130)
            .accessibilityLabel(String(localized: "Траты на питомцев по месяцам"))
            Text(String(localized: "Пунктир — средний месяц с тратами"))
                .font(.caption).foregroundStyle(Palette.faint)
        }
        .card()
    }

    // MARK: В среднем в месяц

    @ViewBuilder private func average(_ d: AppData) -> some View {
        if let petID {
            if let avg = d.petMonthlyAverage(petID) {
                HStack(spacing: DS.s12) {
                    CategoryIcon(symbol: "calendar", color: PetStyle.tint, size: DS.iconM)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "В среднем в месяц")).font(.subheadline).foregroundStyle(Palette.muted)
                        Text(Money.format(avg, d.base)).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit().moneyPrivacy(store.hide)
                    }
                    Spacer()
                    Text(String(localized: "≈ \(Money.short(avg * 12, d.base)) в год"))
                        .font(.footnote).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                }
                .card()
            }
        } else {
            let rows = d.pets.compactMap { p in d.petMonthlyAverage(p.id).map { (p, $0) } }.sorted { $0.1 > $1.1 }
            if !rows.isEmpty {
                VStack(alignment: .leading, spacing: DS.s12) {
                    CardHeader(symbol: "calendar", title: String(localized: "В среднем в месяц"), tint: PetStyle.tint) { EmptyView() }
                    ForEach(rows, id: \.0.id) { p, avg in
                        HStack(spacing: DS.s12) {
                            PetAvatar(pet: p, size: 30)
                            Text(p.name).font(.subheadline)
                            Spacer()
                            Text(Money.format(avg, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
                        }
                    }
                    Text(String(localized: "За последние 12 месяцев, с месяца первой траты. Трата на нескольких питомцев делится между ними поровну."))
                        .font(.caption).foregroundStyle(Palette.faint)
                }
                .card()
            }
        }
    }

    // MARK: Траты

    @ViewBuilder private func txnList(_ d: AppData, items: [Txn]) -> some View {
        if !items.isEmpty {
            let sorted = items.sorted { $0.date > $1.date }
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack {
                    Text(String(localized: "Траты")).font(.headline)
                    Spacer()
                    Text("\(sorted.count)").font(.subheadline).foregroundStyle(Palette.muted).monospacedDigit()
                }
                if petID != nil, sorted.contains(where: { d.pets(of: $0).count > 1 }) {
                    Text(String(localized: "Траты на нескольких питомцев входят в итог своей долей."))
                        .font(.caption).foregroundStyle(Palette.faint)
                }
                ForEach(DayGroup.make(sorted)) { g in
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                        ForEach(g.items) { t in
                            NavigationLink { TransactionDetailView(id: t.id) } label: { TxnRow(txn: t) }
                                .buttonStyle(.plain).txnMenu(t)
                        }
                    }
                }
            }
            .padding(.top, DS.s4)
        }
    }

    // MARK: Пусто

    private func empty(_ d: AppData, pet: Pet?) -> some View {
        VStack(spacing: DS.s16) {
            EmptyState(symbol: "pawprint.fill",
                       title: pet == nil ? String(localized: "Трат на питомцев пока нет") : String(localized: "На «\(pet?.name ?? "")» трат пока нет"),
                       subtitle: String(localized: "Выберите категорию «Питомцы» при вводе траты — и укажите, для кого она."),
                       tint: PetStyle.tint)
            if d.pets.isEmpty {
                NavigationLink { PetsView() } label: {
                    Text(String(localized: "Добавить питомца"))
                        .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onControl)
                        .padding(.horizontal, DS.s24).frame(minHeight: DS.controlL)
                        .background(Palette.control, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.top, DS.s16)
    }
}
