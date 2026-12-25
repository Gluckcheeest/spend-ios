import SwiftUI

/// «Свой период» в аналитике: две даты сверху, быстрые варианты, календарь с выделенным диапазоном
/// и итог за выбранные дни.
struct RangeSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var start: Date
    @Binding var end: Date
    /// Какой конец сейчас выбирается касанием в календаре.
    @State private var pickingEnd = false
    @State private var month = Date()
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cal: Calendar { Cal.current }
    private let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
    private let tint = Palette.violet

    var body: some View {
        let d = store.data
        let a = cal.startOfDay(for: min(start, end)), b = cal.startOfDay(for: max(start, end))
        let interval = DateInterval(start: a, end: cal.date(byAdding: .day, value: 1, to: b) ?? b)
        let days = (cal.dateComponents([.day], from: a, to: b).day ?? 0) + 1
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    HStack(spacing: DS.s10) {
                        endTile(String(localized: "С"), a, active: !pickingEnd) { pickingEnd = false; jump(to: a) }
                        Image(systemName: "arrow.right").font(.subheadline.weight(.bold)).foregroundStyle(Palette.faint)
                        endTile(String(localized: "По"), b, active: pickingEnd) { pickingEnd = true; jump(to: b) }
                    }
                    presets
                    calendar.card(padding: DS.s16, radius: DS.r2XL)
                    summary(d, interval, days)
                }
                .padding(.horizontal, DS.s16)
                .padding(.bottom, DS.s24)
            }
            .backdrop(tint)
            .navigationTitle(String(localized: "Свой период"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { dismiss() }.fontWeight(.semibold)
                }
            }
            .onAppear { month = startOfMonth(b) }
        }
        .sensoryFeedback(.selection, trigger: start)
        .sensoryFeedback(.selection, trigger: end)
    }

    // MARK: Даты сверху

    private func endTile(_ title: String, _ date: Date, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(title).font(.caption.weight(.semibold)).foregroundStyle(active ? tint : Palette.muted)
                Text(DayFormat.dayMonth(date))
                    .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                    .contentTransition(.numericText())
                Text(verbatim: "\(cal.component(.year, from: date))")
                    .font(.caption).foregroundStyle(Palette.faint).monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(DS.s14)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                .strokeBorder(active ? Palette.ink : Palette.ink.opacity(0.06), lineWidth: active ? 2 : 1))
            .shadow(color: active ? tint.opacity(0.35) : .clear, radius: 14)
            .animation(.snappy(duration: 0.25), value: active)
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    // MARK: Быстрые варианты

    private struct Preset: Identifiable { let id: String; let title: String; let symbol: String; let range: (Date, Date) }

    private var presetList: [Preset] {
        let today = cal.startOfDay(for: Date())
        func ago(_ n: Int) -> Date { cal.date(byAdding: .day, value: -n, to: today) ?? today }
        let monthStart = startOfMonth(today)
        let prevStart = cal.date(byAdding: .month, value: -1, to: monthStart) ?? monthStart
        let prevEnd = cal.date(byAdding: .day, value: -1, to: monthStart) ?? monthStart
        let yearStart = cal.date(from: cal.dateComponents([.year], from: today)) ?? today
        return [
            Preset(id: "7", title: String(localized: "7 дней"), symbol: "7.circle", range: (ago(6), today)),
            Preset(id: "30", title: String(localized: "30 дней"), symbol: "calendar", range: (ago(29), today)),
            Preset(id: "m", title: String(localized: "Этот месяц"), symbol: "calendar.circle", range: (monthStart, today)),
            Preset(id: "pm", title: String(localized: "Прошлый месяц"), symbol: "arrow.uturn.backward.circle", range: (prevStart, prevEnd)),
            Preset(id: "90", title: String(localized: "3 месяца"), symbol: "chart.bar", range: (ago(89), today)),
            Preset(id: "y", title: String(localized: "С начала года"), symbol: "sparkles", range: (yearStart, today)),
        ]
    }

    private var presets: some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s8) {
                ForEach(presetList) { p in
                    let on = cal.isDate(start, inSameDayAs: p.range.0) && cal.isDate(end, inSameDayAs: p.range.1)
                    Button {
                        withAnimation(.spring(duration: 0.35, bounce: 0.25)) {
                            start = p.range.0; end = p.range.1; pickingEnd = false
                        }
                        jump(to: p.range.1)
                    } label: { Chip(title: p.title, symbol: p.symbol, active: on, tint: tint) }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .contentMargins(.horizontal, DS.s16, for: .scrollContent)
        .scrollClipDisabled()
        .padding(.horizontal, -DS.s16)
    }

    // MARK: Календарь с диапазоном

    private var calendar: some View {
        VStack(spacing: DS.s12) {
            HStack {
                Text(DayFormat.month(month))
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .contentTransition(.numericText(countsDown: !forward))
                Spacer()
                arrow("chevron.left", -1)
                arrow("chevron.right", 1)
            }
            HStack(spacing: 0) {
                ForEach(weekdays, id: \.self) { w in
                    Text(w).font(.caption2.weight(.bold)).foregroundStyle(Palette.faint).frame(maxWidth: .infinity)
                }
            }
            LazyVGrid(columns: cols, spacing: DS.s6) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, d in
                    if let d { day(d) } else { Color.clear.frame(height: 44) }
                }
            }
            .id(month)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                                                             removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
            .clipped()
            Text(pickingEnd ? String(localized: "Выберите последний день") : String(localized: "Выберите первый день"))
                .font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                .contentTransition(.opacity)
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            if v.translation.width < -40 { shift(1) } else if v.translation.width > 40 { shift(-1) }
        })
    }

    private func day(_ d: Date) -> some View {
        let a = cal.startOfDay(for: min(start, end)), b = cal.startOfDay(for: max(start, end))
        let x = cal.startOfDay(for: d)
        let isA = x == a, isB = x == b
        let inside = x > a && x < b
        let future = x > cal.startOfDay(for: Date())
        let today = cal.isDateInToday(d)
        return Button { pick(x) } label: {
            ZStack {
                // Полоса диапазона: от начала к концу, у краёв — только половина клетки.
                if a != b && (inside || isA || isB) {
                    HStack(spacing: 0) {
                        Rectangle().fill(isA ? .clear : tint.opacity(0.22))
                        Rectangle().fill(isB ? .clear : tint.opacity(0.22))
                    }
                    .frame(height: 40)
                }
                if isA || isB {
                    Circle().fill(Palette.ink)
                        .frame(width: 40, height: 40)
                        .shadow(color: tint.opacity(0.5), radius: 10)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else if today {
                    Circle().strokeBorder(Palette.amber, lineWidth: 2).frame(width: 40, height: 40)
                }
                Text(verbatim: "\(cal.component(.day, from: d))")
                    .font(.system(.body, design: .rounded).weight(isA || isB || today ? .bold : .medium)).monospacedDigit()
                    .foregroundStyle(isA || isB ? Palette.onInk : future ? Palette.faint : Palette.ink)
            }
            .frame(height: 44)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(KeyStyle())
        .disabled(future)
        .accessibilityLabel(Text(DayFormat.dayMonth(d)))
        .accessibilityAddTraits(isA || isB ? .isSelected : [])
    }

    private func pick(_ x: Date) {
        withAnimation(.spring(duration: 0.32, bounce: 0.3)) {
            if !pickingEnd {
                start = x; end = x; pickingEnd = true
            } else {
                let s = cal.startOfDay(for: start)
                if x < s { end = s; start = x } else { end = x }
                pickingEnd = false
            }
        }
    }

    // MARK: Итог

    private func summary(_ d: AppData, _ interval: DateInterval, _ days: Int) -> some View {
        let spent = d.spent(in: interval), earned = d.earned(in: interval)
        return HStack(spacing: DS.s10) {
            stat(String(localized: "Дней"), Text(verbatim: "\(days)"), "calendar", Palette.violet)
            stat(String(localized: "Расходы"), Text(Money.format(spent, d.base)), "arrow.down.right", Palette.coral)
            stat(String(localized: "Доходы"), Text(Money.format(earned, d.base)), "arrow.up.right", Palette.income)
        }
        .moneyPrivacy(store.hide)
    }

    private func stat(_ title: String, _ value: Text, _ symbol: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.s6) {
            Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(color).lineLimit(1)
            value.font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6).contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: DS.s12, radius: DS.rXL)
    }

    // MARK: Помощники

    private func arrow(_ symbol: String, _ step: Int) -> some View {
        Button { shift(step) } label: {
            Image(systemName: symbol).font(.system(.subheadline, weight: .bold)).foregroundStyle(Palette.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Palette.ink.opacity(0.08)))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(step < 0 ? String(localized: "Назад") : String(localized: "Дальше")))
    }

    private func jump(to d: Date) {
        let m = startOfMonth(d)
        guard m != month else { return }
        forward = m > month
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { month = m }
    }

    private func shift(_ step: Int) {
        guard let m = cal.date(byAdding: .month, value: step, to: month) else { return }
        forward = step > 0
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { month = m }
    }

    private func startOfMonth(_ d: Date) -> Date { cal.date(from: cal.dateComponents([.year, .month], from: d)) ?? d }

    private var weekdays: [String] {
        let s = cal.shortStandaloneWeekdaySymbols
        let first = cal.firstWeekday - 1
        return (0..<7).map { s[(first + $0) % 7].uppercased() }
    }

    private var cells: [Date?] {
        let first = startOfMonth(month)
        let count = cal.range(of: .day, in: .month, for: first)?.count ?? 30
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        var out: [Date?] = Array(repeating: nil, count: lead)
        for i in 0..<count { out.append(cal.date(byAdding: .day, value: i, to: first)) }
        while out.count % 7 != 0 { out.append(nil) }
        return out
    }
}
