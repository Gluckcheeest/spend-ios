import SwiftUI

// MARK: - Сумма подписки: своя клавиатура с валютами и живым пересчётом

/// Строка суммы в редакторе: крупная цифра, по нажатию открывает клавиатуру.
struct SubAmountRow: View {
    @Environment(SpendStore.self) private var store
    @Binding var item: RecurringPayment
    @State private var pad = false

    var body: some View {
        let d = store.data
        Button { pad = true } label: {
            HStack(alignment: .firstTextBaseline) {
                Label(String(localized: "Сумма"), systemImage: "banknote").foregroundStyle(Palette.ink)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(item.amount > 0 ? Money.format(item.amount, item.currency) : String(localized: "Ввести"))
                        .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                        .foregroundStyle(item.amount > 0 ? Palette.ink : Palette.muted)
                    if item.amount > 0, item.currency != d.base {
                        Text("≈ " + Money.format(d.convert(item.amount, from: item.currency, to: d.base), d.base))
                            .font(.caption).foregroundStyle(Palette.muted).monospacedDigit()
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $pad) {
            SubAmountPad(amount: $item.amount, currency: $item.currency, rate: item.oneTime == true ? 0 : item.perMonthRate)
                .environment(store)
                .presentationDetents([.height(600), .large])
                .presentationCornerRadius(DS.rSheet)
                .themedSheet(Color(hex: item.colorHex))
        }
        .task {
            #if DEBUG
            if DebugFlags.args.contains("-subs-pad") { try? await Task.sleep(for: .milliseconds(2000)); pad = true }
            #endif
        }
    }
}

struct SubAmountPad: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var amount: Double
    @Binding var currency: String
    /// Платежей в месяц: для подсказки «в год». 0 — разовый платёж.
    var rate: Double
    @State private var text: String

    init(amount: Binding<Double>, currency: Binding<String>, rate: Double) {
        _amount = amount; _currency = currency; self.rate = rate
        let v = amount.wrappedValue
        _text = State(initialValue: v > 0 ? SubAmountPad.plain(v) : "")
    }

    private static let sep = Locale.current.decimalSeparator ?? ","

    private static func plain(_ v: Double) -> String {
        let s = v.rounded() == v ? String(Int(v)) : String(format: "%.2f", v)
        return s.replacingOccurrences(of: ".", with: sep)
    }

    private var value: Double { Double(text.replacingOccurrences(of: SubAmountPad.sep, with: ".")) ?? 0 }

    /// Валюты под рукой: текущая, основная, валюты счетов и других подписок.
    private var quick: [String] {
        let d = store.data
        var out: [String] = []
        for c in [currency, d.base] + d.accounts.map(\.currency) + d.recurring.map(\.currency) + ["EUR", "USD"] where !out.contains(c) {
            out.append(c)
        }
        return Array(out.prefix(7))
    }

    var body: some View {
        let d = store.data
        VStack(spacing: DS.s16) {
            VStack(spacing: DS.s4) {
                Text(Money.format(value, currency))
                    .font(.system(size: DS.fixed(52), weight: .bold, design: .rounded)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.4)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.2), value: text)
                    .foregroundStyle(value > 0 ? Palette.ink : Palette.muted)
                hint(d).font(.subheadline).foregroundStyle(Palette.muted).monospacedDigit()
            }
            .padding(.top, DS.s24)
            .accessibilityElement(children: .combine)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: DS.s8) {
                    ForEach(quick, id: \.self) { c in
                        Button { withAnimation(.snappy) { currency = c } } label: {
                            Text("\(Currencies.flag(c)) \(c)")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, DS.s12).frame(minHeight: 36)
                                .foregroundStyle(c == currency ? Palette.onControl : Palette.ink)
                                .background { if c == currency { Capsule().fill(Palette.control) } }
                                .modifier(GlassIfInactive(active: c == currency))
                        }
                        .buttonStyle(PressStyle())
                    }
                    Menu {
                        Picker(String(localized: "Валюта"), selection: $currency) {
                            ForEach(Currencies.all, id: \.self) { c in Text("\(Currencies.flag(c)) \(c) · \(Currencies.name(c))").tag(c) }
                        }
                    } label: {
                        Label(String(localized: "Все валюты"), systemImage: "ellipsis")
                            .font(.subheadline.weight(.semibold)).labelStyle(.iconOnly)
                            .frame(width: 44, height: 36)
                            .glassTrack(Capsule())
                            .foregroundStyle(Palette.ink)
                    }
                    .accessibilityLabel(Text(String(localized: "Все валюты")))
                }
                .padding(.horizontal, DS.s16)
            }

            // Типичные цены подписок — одно касание вместо четырёх.
            HStack(spacing: DS.s8) {
                ForEach([4.99, 9.99, 14.99, 19.99], id: \.self) { p in
                    Button { text = SubAmountPad.plain(p) } label: {
                        Text(SubAmountPad.plain(p)).font(.subheadline.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .glassTrack(Capsule())
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(.horizontal, DS.s16)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 3), spacing: DS.s8) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", SubAmountPad.sep, "0", "⌫"], id: \.self) { k in
                    Button { tap(k) } label: {
                        Group {
                            if k == "⌫" { Image(systemName: "delete.left") } else { Text(k) }
                        }
                        .font(.system(.title2, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Palette.ink)
                        .glassTrack(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                    }
                    .buttonStyle(KeyStyle())
                    .accessibilityLabel(Text(k == "⌫" ? String(localized: "Стереть") : k))
                }
            }
            .padding(.horizontal, DS.s16)
            .sensoryFeedback(.selection, trigger: text)

            PrimaryButton(title: String(localized: "Готово")) {
                amount = value
                dismiss()
            }
            .padding(.horizontal, DS.s16)
            .padding(.bottom, DS.s8)
        }
        .padding(.top, DS.s12)
    }

    /// Подсказка под суммой: пересчёт в основную валюту и сколько это в год.
    @ViewBuilder private func hint(_ d: AppData) -> some View {
        let base = currency == d.base ? value : d.convert(value, from: currency, to: d.base)
        if value <= 0 {
            Text(String(localized: "Сколько списывают за раз"))
        } else if rate > 0 {
            let year = base * rate * 12
            if currency != d.base {
                Text(String(localized: "≈ \(Money.format(base, d.base)) · \(Money.format(year, d.base)) в год"))
            } else {
                Text(String(localized: "\(Money.format(year, d.base)) в год"))
            }
        } else if currency != d.base {
            Text("≈ " + Money.format(base, d.base))
        }
    }

    private func tap(_ k: String) {
        switch k {
        case "⌫": if !text.isEmpty { text.removeLast() }
        case SubAmountPad.sep:
            if !text.contains(SubAmountPad.sep) { text = (text.isEmpty ? "0" : text) + SubAmountPad.sep }
        default:
            if let r = text.range(of: SubAmountPad.sep), text[r.upperBound...].count >= 2 { return }
            if text.filter(\.isNumber).count >= 9 { return }
            text = text == "0" ? k : text + k
        }
    }
}

// MARK: - График: чипы вместо длинного списка + свой интервал + превью ближайших дат

struct SubScheduleRow: View {
    @Binding var item: RecurringPayment

    private enum Mode: String, CaseIterable { case month, year, week, once, custom }

    private var mode: Mode {
        if item.oneTime == true { return .once }
        if item.everyN != nil { return .custom }
        switch item.interval {
        case .monthly: return .month
        case .yearly: return .year
        case .weekly: return .week
        default: return .custom
        }
    }

    private func title(_ m: Mode) -> String {
        switch m {
        case .month: return String(localized: "Месяц")
        case .year: return String(localized: "Год")
        case .week: return String(localized: "Неделя")
        case .once: return String(localized: "Один раз")
        case .custom: return String(localized: "Свой")
        }
    }

    /// Свой интервал в виде (N, единица), даже если сейчас выбран стандартный.
    private var custom: (n: Int, unit: String) {
        if let n = item.everyN, let u = item.everyUnit { return (n, u) }
        switch item.interval {
        case .daily: return (1, "day")
        case .weekly: return (1, "week")
        case .biweekly: return (2, "week")
        case .monthly: return (1, "month")
        case .bimonthly: return (2, "month")
        case .quarterly: return (3, "month")
        case .yearly: return (1, "year")
        }
    }

    private func set(_ m: Mode) {
        withAnimation(.snappy) {
            switch m {
            case .once: item.oneTime = true; item.everyN = nil; item.everyUnit = nil
            case .custom:
                let c = custom
                item.oneTime = nil
                item.everyN = c.unit == "month" && c.n == 1 ? 6 : c.n
                item.everyUnit = c.unit
            default:
                item.oneTime = nil; item.everyN = nil; item.everyUnit = nil
                item.interval = m == .month ? .monthly : m == .year ? .yearly : .weekly
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Как платите")).font(.subheadline).foregroundStyle(Palette.muted)
            // Чипы переносятся на следующую строку — ни одно слово не обрезается краем.
            FlowLayout(spacing: DS.s8) {
                    ForEach(Mode.allCases, id: \.self) { m in
                        chip(title(m), on: mode == m) { set(m) }
                    }
                    chip(String(localized: "Пробный"), symbol: "gift", on: item.trialEnds != nil) {
                        withAnimation(.snappy) {
                            if item.trialEnds == nil {
                                let t = Cal.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()
                                item.trialEnds = t; item.nextDate = t
                            } else { item.trialEnds = nil }
                        }
                    }
            }
            if mode == .custom {
                HStack(spacing: DS.s12) {
                    Stepper(value: Binding(get: { custom.n }, set: { item.everyN = $0; item.everyUnit = custom.unit }), in: 1...99) {
                        Text(String(localized: "Каждые \(custom.n)")).monospacedDigit()
                    }
                }
                Segments(selection: Binding(get: { custom.unit }, set: { item.everyN = custom.n; item.everyUnit = $0 }), items: [("day", String(localized: "дн.")), ("week", String(localized: "нед.")), ("month", String(localized: "мес.")), ("year", String(localized: "г."))])
            }
            if mode != .once {
                // Чего нет у других: сразу видно три ближайших списания.
                HStack(spacing: DS.s6) {
                    Image(systemName: "calendar").foregroundStyle(Palette.muted)
                    Text(upcoming).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, DS.s4)
    }

    private var upcoming: String {
        var d = item.nextDate
        var out: [String] = []
        for _ in 0..<3 {
            if let e = item.endDate, d > e { break }
            out.append(DayFormat.dayMonth(d))
            d = item.nextAfter(d)
        }
        return out.joined(separator: " · ")
    }

    private func chip(_ t: String, symbol: String? = nil, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.s4) {
                if let symbol { Image(systemName: symbol) }
                Text(t)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.horizontal, DS.s12).frame(minHeight: 36)
            .foregroundStyle(on ? Palette.onControl : Palette.ink)
            .background(Capsule().fill(on ? Palette.control : Palette.ink.opacity(0.08)))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
