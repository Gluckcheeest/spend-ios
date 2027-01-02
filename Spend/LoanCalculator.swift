import SwiftUI
import Charts

/// Расчёт кредита: аннуитет или дифференцированные платежи, досрочное погашение.
struct LoanPlan {
    struct Row { let n: Int; let payment: Double; let interest: Double; let principal: Double; let balance: Double }
    let rows: [Row]
    var first: Double { rows.first?.payment ?? 0 }
    var last: Double { rows.last?.payment ?? 0 }
    var interest: Double { rows.reduce(0) { $0 + $1.interest } }
    var total: Double { rows.reduce(0) { $0 + $1.payment } }

    static func make(principal: Double, yearRate: Double, months: Int, annuity: Bool, extra: Double = 0) -> LoanPlan {
        guard principal > 0, months > 0 else { return LoanPlan(rows: []) }
        let r = yearRate / 100 / 12
        let base = annuity
            ? (r > 0 ? principal * r / (1 - pow(1 + r, -Double(months))) : principal / Double(months))
            : 0
        var balance = principal
        var rows: [Row] = []
        var n = 0
        while balance > 0.005 && n < 1200 {
            n += 1
            let interest = balance * r
            var body = annuity ? base - interest : principal / Double(months)
            body = min(balance, body + extra)
            balance -= body
            rows.append(Row(n: n, payment: body + interest, interest: interest, principal: body, balance: max(0, balance)))
        }
        return LoanPlan(rows: rows)
    }
}

struct LoanCalculatorView: View {
    @Environment(SpendStore.self) private var store
    @State private var price: Double? = 25_000
    @State private var downPct = 20.0
    @State private var rate: Double? = 7.5
    @State private var months = 60
    @State private var annuity = true
    @State private var extra: Double?
    @State private var showAll = false
    @State private var pricePad = false

    var body: some View {
        let d = store.data
        let cur = d.base
        let p = price ?? 0
        let principal = max(0, p * (1 - downPct / 100))
        let plan = LoanPlan.make(principal: principal, yearRate: rate ?? 0, months: months, annuity: annuity)
        let fast = (extra ?? 0) > 0 ? LoanPlan.make(principal: principal, yearRate: rate ?? 0, months: months, annuity: annuity, extra: extra ?? 0) : nil
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                // Итог сверху: кольцо «тело / проценты» и платёж в центре — ради него открывают калькулятор.
                let share = plan.total > 0 ? plan.interest / plan.total : 0
                VStack(spacing: DS.s14) {
                    ZStack {
                        Circle().stroke(Palette.income.opacity(0.85), style: StrokeStyle(lineWidth: 14, lineCap: .round))
                        Circle().trim(from: 0, to: share)
                            .stroke(Palette.coral, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .animation(.snappy, value: share)
                        VStack(spacing: 2) {
                            Text(annuity ? String(localized: "в месяц") : String(localized: "первый платёж")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                            Text(Money.format(plan.first, cur))
                                .font(.system(size: DS.fixed(30), weight: .bold, design: .rounded)).monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.5)
                                .contentTransition(.numericText(value: plan.first))
                                .moneyPrivacy(store.hide)
                            Text(termTitle(months)).font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                        }
                        .padding(.horizontal, DS.s24)
                    }
                    .frame(width: 210, height: 210)
                    .animation(.snappy, value: plan.first)
                    HStack(spacing: DS.s16) {
                        legend(Palette.income, String(localized: "Тело"), Money.format(principal, cur))
                        legend(Palette.coral, String(localized: "Переплата"), Money.format(plan.interest, cur))
                    }
                    if !annuity { Text(String(localized: "Последний: \(Money.format(plan.last, cur))")).font(.footnote).foregroundStyle(Palette.muted) }
                    HStack(spacing: DS.s6) {
                        Text(String(localized: "Всего отдадите"))
                        Text(Money.format(plan.total + p - principal, cur)).fontWeight(.semibold).foregroundStyle(Palette.ink).monospacedDigit()
                    }
                    .font(.footnote).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s12).frame(height: 30)
                    .background(Capsule().fill(Palette.ink.opacity(0.06)))
                    if let h = d.settings.hourlyRate, h > 0, plan.first > 0 {
                        let hours = String(format: "%.0f", plan.first / h)
                        Text(String(localized: "Это ≈ \(hours) ч работы каждый месяц")).font(.caption).foregroundStyle(Palette.muted)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, DS.s8)

                VStack(alignment: .leading, spacing: DS.s14) {
                    CardHeader(symbol: "bag.fill", title: String(localized: "Покупка"), tint: Palette.sky) { EmptyView() }
                    Button { pricePad = true } label: {
                        HStack(alignment: .firstTextBaseline) {
                            Text(String(localized: "Цена")).foregroundStyle(Palette.muted)
                            Spacer()
                            Text(Money.format(p, cur)).font(.system(.title2, design: .rounded, weight: .bold)).monospacedDigit().foregroundStyle(Palette.ink)
                            Image(systemName: "pencil").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                        }
                    }
                    .buttonStyle(PressStyle())
                    VStack(alignment: .leading, spacing: DS.s8) {
                        HStack {
                            Text(String(localized: "Первый взнос"))
                            Spacer()
                            Text("\(Money.format(p * downPct / 100, cur)) · \(Int(downPct))%").monospacedDigit().foregroundStyle(Palette.muted)
                        }
                        .font(.subheadline)
                        Slider(value: $downPct, in: 0...90, step: 5).tint(Palette.sky)
                        chips([0, 10, 20, 30, 50].map { ("\($0)%", Double($0)) }, selected: downPct) { downPct = $0 }
                    }
                    HStack {
                        Text(String(localized: "В кредит")).foregroundStyle(Palette.muted)
                        Spacer()
                        Text(Money.format(principal, cur)).font(.body.weight(.semibold)).monospacedDigit()
                    }
                    .padding(.horizontal, DS.s14).frame(height: 44)
                    .background(Capsule().fill(Palette.sky.opacity(0.12)))
                }
                .card()

                VStack(alignment: .leading, spacing: DS.s14) {
                    CardHeader(symbol: "percent", title: String(localized: "Условия"), tint: Palette.violet) { EmptyView() }
                    HStack {
                        Text(String(localized: "Ставка в год"))
                        Spacer()
                        stepButton("minus") { rate = max(0, ((rate ?? 0) - 0.5)) }
                        Text(verbatim: (String(format: "%.1f", rate ?? 0)).replacingOccurrences(of: ".", with: AppLocale.decimalSeparator) + " %")
                            .font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            .frame(minWidth: 76)
                            .contentTransition(.numericText(value: rate ?? 0))
                        stepButton("plus") { rate = min(60, ((rate ?? 0) + 0.5)) }
                    }
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(String(localized: "Срок")).foregroundStyle(Palette.muted).font(.subheadline)
                        chips([12, 24, 36, 60, 120, 240, 360].map { (termTitle($0), Double($0)) }, selected: Double(months)) { months = Int($0) }
                    }
                    Segments(selection: $annuity.animation(.snappy), items: [(true, String(localized: "Равные")), (false, String(localized: "Убывающие"))])
                    Text(annuity ? String(localized: "Каждый месяц одна сумма; в начале больше уходит на проценты.")
                                 : String(localized: "Тело кредита делится поровну, платёж уменьшается; переплата меньше."))
                        .font(.caption).foregroundStyle(Palette.muted)
                }
                .card()

                if plan.rows.count > 1 {
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(String(localized: "Из чего платёж")).font(.headline)
                        Chart(plan.rows.filter { $0.n % max(1, plan.rows.count / 40) == 0 || $0.n == 1 }, id: \.n) { r in
                            AreaMark(x: .value(String(localized: "Месяц"), r.n), y: .value(String(localized: "Сумма"), r.interest))
                                .foregroundStyle(by: .value("", String(localized: "Проценты")))
                            AreaMark(x: .value(String(localized: "Месяц"), r.n), y: .value(String(localized: "Сумма"), r.principal))
                                .foregroundStyle(by: .value("", String(localized: "Тело кредита")))
                        }
                        .chartForegroundStyleScale([String(localized: "Проценты"): Palette.coral, String(localized: "Тело кредита"): Palette.income])
                        .frame(height: 160)
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: DS.s12) {
                    Text(String(localized: "Гасить досрочно")).font(.headline)
                    AmountField(placeholder: String(localized: "Сверху каждый месяц"), value: $extra, currency: cur)
                    if let fast, fast.rows.count < plan.rows.count {
                        HStack(spacing: DS.s10) {
                            fact(String(localized: "Закроете раньше"), String(localized: "на \(plan.rows.count - fast.rows.count) мес."), Palette.income)
                            fact(String(localized: "Сэкономите"), Money.format(plan.interest - fast.interest, cur), Palette.income)
                        }
                    }
                }
                .card()

                if !plan.rows.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(String(localized: "График")).font(.headline)
                        HStack {
                            Text(verbatim: "#").frame(width: 34, alignment: .leading)
                            Text(String(localized: "Платёж")); Spacer(); Text(String(localized: "Проценты")); Spacer(); Text(String(localized: "Остаток"))
                        }
                        .font(.caption.weight(.medium)).foregroundStyle(Palette.muted)
                        ForEach(showAll ? plan.rows : Array(plan.rows.prefix(12)), id: \.n) { r in
                            HStack {
                                Text("\(r.n)").frame(width: 34, alignment: .leading).foregroundStyle(Palette.muted)
                                Text(Money.format(r.payment, cur)); Spacer()
                                Text(Money.format(r.interest, cur)).foregroundStyle(Palette.coral); Spacer()
                                Text(Money.format(r.balance, cur))
                            }
                            .font(.caption).monospacedDigit()
                        }
                        if plan.rows.count > 12 {
                            Button(showAll ? String(localized: "Свернуть") : String(localized: "Весь график")) { withAnimation { showAll.toggle() } }
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        }
                    }
                    .card()

                    PrimaryButton(title: String(localized: "Добавить в платежи")) { addPayment(plan, cur) }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s24)
        }
        .scrollDismissesKeyboard(.interactively)
        .backdrop(Palette.blue)
        .sheet(isPresented: $pricePad) {
            SubAmountPad(amount: Binding(get: { price ?? 0 }, set: { price = $0 }), currency: .constant(store.data.base), rate: 0)
                .environment(store)
                .presentationDetents([.height(600), .large])
                .themedSheet(Palette.sky)
        }
        .navigationTitle(String(localized: "Калькулятор кредита"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func termTitle(_ m: Int) -> String {
        if m < 12 || m % 12 != 0 { return String(localized: "\(m) мес.") }
        return m == 12 ? String(localized: "1 год") : String(localized: "\(m / 12) г.")
    }

    private func legend(_ c: Color, _ t: String, _ v: String) -> some View {
        HStack(spacing: DS.s8) {
            Circle().fill(c).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 0) {
                Text(t).font(.caption).foregroundStyle(Palette.muted)
                Text(v).font(.subheadline.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
            }
        }
    }

    private func stepButton(_ symbol: String, _ run: @escaping () -> Void) -> some View {
        Button { withAnimation(.snappy) { run() } } label: {
            Image(systemName: symbol).font(.footnote.weight(.bold)).foregroundStyle(Palette.ink)
                .frame(width: 34, height: 34).background(Circle().fill(Palette.ink.opacity(0.08)))
        }
        .buttonStyle(PressStyle())
    }

    private func fact(_ t: String, _ v: String, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(t).font(.caption).foregroundStyle(Palette.muted)
            Text(v).font(.headline).monospacedDigit().foregroundStyle(c)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(c.opacity(0.08)))
    }

    private func chips(_ items: [(String, Double)], selected: Double, pick: @escaping (Double) -> Void) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: DS.s8) {
                ForEach(items, id: \.0) { t, v in
                    Button { withAnimation(.snappy) { pick(v) } } label: {
                        Text(t).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, DS.s12).frame(minHeight: 34)
                            .foregroundStyle(v == selected ? Palette.onControl : Palette.ink)
                            .background(Capsule().fill(v == selected ? Palette.control : Palette.ink.opacity(0.08)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    /// Кредит становится рассрочкой в платежах: напоминания и прогноз сразу знают о нём.
    private func addPayment(_ plan: LoanPlan, _ cur: String) {
        var r = RecurringPayment(name: String(localized: "Кредит"), amount: (plan.first * 100).rounded() / 100, currency: cur,
                                 categoryID: nil, accountID: store.data.defaultAccount?.id, interval: .monthly,
                                 nextDate: Cal.current.date(byAdding: .month, value: 1, to: Date()) ?? Date(), colorHex: 0x38BDF8)
        r.isSubscription = false
        r.installments = plan.rows.count
        r.paidCount = 0
        store.change { $0.recurring.append(r) }
        Haptic.success()
        store.show(String(localized: "Кредит добавлен в платежи"))
    }
}
