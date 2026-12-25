import SwiftUI

// MARK: - Ближайшие списания: календарь-лента и список по дням

/// Что спишется дальше: неделя или месяц, лента дней со значками, список по дням.
/// Сверху — хватит ли денег: остаток на счетах после всех списаний и день, когда может не хватить.
struct UpcomingSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var onAll: () -> Void

    /// 0 — 7 дней, 1 — 30 дней, 2 — до зарплаты.
    @State private var range = 0
    @State private var expanded = DebugFlags.args.contains("-upcoming-month")
    @State private var selected: Date?
    @State private var detail: UUID?

    private var cal: Calendar { Cal.current }

    var body: some View {
        let d = store.data
        let today = cal.startOfDay(for: Date())
        // Зарплата: из регулярных доходов, иначе через месяц после последней записанной.
        let payday = d.recurring.filter { $0.isActive && $0.kind == .income && $0.nextDate > Date() }.map(\.nextDate).min()
            ?? d.txns.filter { $0.kind == .income && $0.categoryID == "in.salary" }.map(\.date).max()
                .flatMap { cal.date(byAdding: .month, value: 1, to: $0) }.flatMap { $0 > Date() ? $0 : nil }
        let end: Date = {
            switch range {
            case 0: return cal.date(byAdding: .day, value: 7, to: today) ?? today
            case 2: return payday.map { cal.startOfDay(for: $0) } ?? (cal.date(byAdding: .day, value: 30, to: today) ?? today)
            default: return cal.date(byAdding: .day, value: 30, to: today) ?? today
            }
        }()
        let items = d.upcomingPayments(until: end).filter { $0.kind == .expense }
        let byDay = Dictionary(grouping: items) { cal.startOfDay(for: $0.nextDate) }
        let days = byDay.keys.sorted()
        let total = items.reduce(0) { $0 + d.convert($1.isVariable ? $1.estimate : $1.amount, from: $1.currency, to: d.base) }
        let balance = d.netWorth
        let short = shortfall(d, days: days, byDay: byDay, balance: balance)

        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: DS.s16) {
                        VStack(alignment: .leading, spacing: DS.s6) {
                            Eyebrow(String(localized: "Спишется"), tint: Palette.indigo)
                            BigAmount(value: total, currency: d.base, size: 44).moneyPrivacy(store.hide)
                            Text(String(localized: "\(items.count) \(plural(items.count, String(localized: "платёж"), String(localized: "платежа"), String(localized: "платежей"))) · \(DayFormat.dayMonth(today)) – \(DayFormat.dayMonth(end))"))
                                .font(.subheadline).foregroundStyle(Palette.muted)
                            balanceLine(d, balance: balance, total: total, short: short)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .card(tint: Palette.indigo)

                        Segments(selection: $range.animation(.snappy), items: payday == nil
                                 ? [(0, String(localized: "7 дней")), (1, String(localized: "30 дней"))]
                                 : [(0, String(localized: "7 дней")), (1, String(localized: "30 дней")), (2, String(localized: "До зарплаты"))])

                        calendar(byDay: byDay, today: today, end: end) { day in
                            selected = day
                            withAnimation(.snappy) { proxy.scrollTo(day, anchor: .top) }
                        }

                        if items.isEmpty {
                            EmptyState(symbol: "checkmark.circle", title: String(localized: "Списаний нет"),
                                       subtitle: String(localized: "В этот период ничего не спишется."), tint: Palette.income)
                        }
                        ForEach(days, id: \.self) { day in
                            dayBlock(d, day: day, items: byDay[day] ?? [], short: short)
                                .id(day)
                        }
                        Button { dismiss(); onAll() } label: {
                            Label(String(localized: "Все подписки и платежи"), systemImage: "arrow.triangle.2.circlepath")
                                .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: DS.controlM)
                                .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                        }
                        .buttonStyle(PressStyle())
                    }
                    .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
                }
            }
            .backdrop(Palette.indigo)
            .backdrop(Palette.indigo)
            .navigationTitle(String(localized: "Ближайшие списания"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } } }
            .sheet(item: Binding(get: { detail.map { IDBox(id: $0) } }, set: { detail = $0?.id })) { b in
                SubDetailSheet(id: b.id) { _ in }
                    .presentationDetents([.large])
            }
        }
    }

    private struct IDBox: Identifiable { var id: UUID }

    /// Первый день, когда списаний становится больше, чем денег на счетах.
    private func shortfall(_ d: AppData, days: [Date], byDay: [Date: [RecurringPayment]], balance: Double) -> Date? {
        var left = balance
        for day in days {
            left -= (byDay[day] ?? []).reduce(0) { $0 + d.convert($1.isVariable ? $1.estimate : $1.amount, from: $1.currency, to: d.base) }
            if left < 0 { return day }
        }
        return nil
    }

    @ViewBuilder
    private func balanceLine(_ d: AppData, balance: Double, total: Double, short: Date?) -> some View {
        if let short {
            Label(String(localized: "Может не хватить с \(DayFormat.dayMonth(short))"), systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral)
        } else if !d.accounts.isEmpty {
            Label(String(localized: "После списаний на счетах: \(Money.format(balance - total, d.base))"), systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income).moneyPrivacy(store.hide)
        }
    }

    // MARK: Календарь

    /// Неделя лентой; по стрелке — весь месяц. Касание дня прокручивает список к нему.
    private func calendar(byDay: [Date: [RecurringPayment]], today: Date, end: Date, tap: @escaping (Date) -> Void) -> some View {
        let first: Date = expanded ? (cal.dateInterval(of: .month, for: today)?.start ?? today) : today
        let weekStart = cal.dateInterval(of: .weekOfYear, for: first)?.start ?? first
        let count = expanded ? 42 : 7
        let start = expanded ? weekStart : today
        let symbols = (0..<7).map { i -> String in
            let day = cal.date(byAdding: .day, value: i, to: start) ?? start
            return cal.veryShortWeekdaySymbols[cal.component(.weekday, from: day) - 1]
        }
        let monthOf = cal.component(.month, from: today)
        return VStack(spacing: DS.s8) {
            HStack {
                Text(DayFormat.month(today)).font(.headline)
                Spacer()
                Button { withAnimation(.spring(duration: 0.4)) { expanded.toggle() } } label: {
                    Image(systemName: "chevron.down").font(.subheadline.weight(.bold)).rotationEffect(.degrees(expanded ? 180 : 0))
                        .frame(width: 34, height: 34).background(Circle().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text(expanded ? String(localized: "Неделя") : String(localized: "Месяц")))
            }
            HStack(spacing: DS.s4) { ForEach(Array(symbols.enumerated()), id: \.offset) { _, s in Text(s).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted).frame(maxWidth: .infinity) } }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s4), count: 7), spacing: DS.s6) {
                ForEach(0..<count, id: \.self) { i in
                    let day = cal.date(byAdding: .day, value: i, to: start) ?? start
                    let items = byDay[day] ?? []
                    let past = day < today
                    let outside = expanded && cal.component(.month, from: day) != monthOf
                    dayCell(day: day, items: items, today: cal.isDate(day, inSameDayAs: today), dim: past || outside || day > end) {
                        if !items.isEmpty { tap(day) }
                    }
                }
            }
        }
        .card()
    }

    private func dayCell(day: Date, items: [RecurringPayment], today: Bool, dim: Bool, tap: @escaping () -> Void) -> some View {
        let on = selected.map { cal.isDate($0, inSameDayAs: day) } ?? false
        return Button(action: tap) {
            VStack(spacing: 3) {
                Text("\(cal.component(.day, from: day))")
                    .font(.system(size: DS.fixed(14), weight: today ? .heavy : .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(on ? Palette.onControl : today ? Palette.ink : Palette.muted)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(on ? Palette.control : today ? Palette.ink.opacity(0.12) : .clear))
                ZStack {
                    ForEach(Array(items.prefix(3).enumerated().reversed()), id: \.offset) { i, r in
                        SubIcon(r, size: 16).offset(x: CGFloat(i) * 7 - CGFloat(min(items.count, 3) - 1) * 3.5)
                    }
                }
                .frame(height: 16)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .opacity(dim ? 0.4 : 1)
        }
        .buttonStyle(PressStyle())
        .disabled(items.isEmpty)
        .accessibilityLabel(Text(DayFormat.label(day) + (items.isEmpty ? "" : ": " + items.map(\.name).joined(separator: ", "))))
    }

    // MARK: День в списке

    private func dayBlock(_ d: AppData, day: Date, items: [RecurringPayment], short: Date?) -> some View {
        let sum = items.reduce(0) { $0 + d.convert($1.isVariable ? $1.estimate : $1.amount, from: $1.currency, to: d.base) }
        let isShort = short.map { cal.isDate($0, inSameDayAs: day) } ?? false
        return VStack(alignment: .leading, spacing: DS.s10) {
            HStack {
                Text(dayTitle(day)).font(.subheadline.weight(.semibold)).foregroundStyle(isShort ? Palette.coral : Palette.muted)
                if isShort { Image(systemName: "exclamationmark.triangle.fill").font(.caption).foregroundStyle(Palette.coral) }
                Spacer()
                Text("−" + Money.format(sum, d.base)).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            }
            ForEach(Array(items.enumerated()), id: \.offset) { _, r in
                Button { detail = r.id } label: { row(d, r) }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Button { pay(r) } label: { Label(String(localized: "Записать оплату сейчас"), systemImage: "checkmark.circle") }
                        Button { skip(r) } label: { Label(String(localized: "Пропустить этот раз"), systemImage: "forward.end") }
                    }
            }
        }
        .card(padding: 14, radius: 22)
    }

    private func dayTitle(_ day: Date) -> String {
        if cal.isDateInToday(day) { return String(localized: "Сегодня") }
        if cal.isDateInTomorrow(day) { return String(localized: "Завтра") }
        return DayFormat.label(day)
    }

    private func row(_ d: AppData, _ r: RecurringPayment) -> some View {
        let account = d.accounts.first { $0.id == (r.accountID ?? d.defaultAccount?.id) }
        return HStack(spacing: DS.s12) {
            SubIcon(r, size: DS.iconML)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.name).font(.body.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text([account?.name, r.oneTime == true ? nil : r.scheduleTitle].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
            }
            Spacer(minLength: DS.s8)
            Text((r.isVariable ? "≈ " : "") + Money.format(r.isVariable ? r.estimate : r.amount, r.currency))
                .font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
        }
        .contentShape(Rectangle())
    }

    // MARK: Действия

    private func pay(_ r: RecurringPayment) {
        let value = r.isVariable ? r.estimate : r.amount
        store.change { d in
            d.add(Txn(kind: r.kind, amount: value, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                      categoryID: r.categoryID, note: r.name, source: .recurring))
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                if r.isVariable { d.recurring[i].recordPaid(value, on: Date()) }
                d.recurring[i].nextDate = r.nextAfter(d.recurring[i].nextDate)
                if r.oneTime == true { d.recurring[i].isActive = false }
            }
        }
        Haptic.success()
        store.show(String(localized: "Записано: \(r.name)"))
    }

    private func skip(_ r: RecurringPayment) {
        store.change { d in
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                d.recurring[i].nextDate = r.nextAfter(d.recurring[i].nextDate)
                if r.oneTime == true { d.recurring[i].isActive = false }
            }
        }
        store.show(String(localized: "Пропущено: \(r.name)"), symbol: "forward.end")
    }
}
