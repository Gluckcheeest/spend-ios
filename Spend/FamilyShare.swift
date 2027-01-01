import SwiftUI

// MARK: - Семья: честная доля (поровну, по доходу, свои доли) и общая оценка

enum FamilyMath {
    /// Кто сколько заплатил за общие траты в периоде.
    static func paid(_ d: AppData, in iv: DateInterval) -> [String: Double] {
        let me = myName(d)
        var m: [String: Double] = [:]
        for t in d.txns where t.shared == true && t.kind == .expense && t.excluded != true && iv.contains(t.date) { m[me, default: 0] += d.baseAmount(t) }
        for t in d.familyFeed where t.kind == .expense && iv.contains(t.date) {
            m[t.author.isEmpty ? "?" : t.author, default: 0] += d.convert(t.amount, from: t.currency, to: d.base)
        }
        return m
    }

    static func myName(_ d: AppData) -> String { d.family.myName.isEmpty ? String(localized: "Я") : d.family.myName }

    /// Все, кто когда-либо записывал общие траты, плюс те, кому вписали доход или долю.
    static func members(_ d: AppData) -> [String] {
        var set = Set(d.familyFeed.map { $0.author.isEmpty ? "?" : $0.author })
        set.insert(myName(d))
        for k in (d.family.incomes ?? [:]).keys { set.insert(k) }
        for k in (d.family.percents ?? [:]).keys { set.insert(k) }
        let me = myName(d)
        return [me] + set.subtracting([me]).sorted()
    }

    /// Мой доход в месяц по операциям: среднее трёх полных месяцев, иначе текущий.
    static func myIncome(_ d: AppData) -> Double {
        let cal = Cal.current
        var sums: [Double] = []
        for i in 1...3 {
            guard let day = cal.date(byAdding: .month, value: -i, to: Date()), let iv = cal.dateInterval(of: .month, for: day) else { continue }
            let v = d.earned(in: iv)
            if v > 0 { sums.append(v) }
        }
        return sums.isEmpty ? d.earned(in: d.thisMonth) : sums.reduce(0, +) / Double(sums.count)
    }

    static func income(of name: String, _ d: AppData) -> Double {
        if let v = d.family.incomes?[name], v > 0 { return v }
        return name == myName(d) ? myIncome(d) : 0
    }

    /// Доли участников (в сумме 1). Если для «по доходу» дохода нет у кого-то — делим поровну.
    static func weights(_ d: AppData, members: [String]) -> (weights: [String: Double], fallback: Bool) {
        let equal = Dictionary(uniqueKeysWithValues: members.map { ($0, 1.0 / Double(max(1, members.count))) })
        switch d.family.shareMode ?? 0 {
        case 1:
            let inc = members.map { ($0, income(of: $0, d)) }
            let sum = inc.reduce(0) { $0 + $1.1 }
            guard sum > 0, inc.allSatisfy({ $0.1 > 0 }) else { return (equal, true) }
            return (Dictionary(uniqueKeysWithValues: inc.map { ($0.0, $0.1 / sum) }), false)
        case 2:
            let p = members.map { ($0, max(0, d.family.percents?[$0] ?? 100.0 / Double(members.count))) }
            let sum = p.reduce(0) { $0 + $1.1 }
            guard sum > 0 else { return (equal, true) }
            return (Dictionary(uniqueKeysWithValues: p.map { ($0.0, $0.1 / sum) }), false)
        default:
            return (equal, false)
        }
    }

    struct Part: Identifiable {
        var id: Int
        var title: String
        var symbol: String
        var value: Double
        var note: String
    }

    struct Score {
        var value: Int
        var title: String
        var parts: [Part]
        var tip: String
    }

    /// Оценка семьи 0–10: баланс вкладов, темп общих трат и участие всех.
    static func score(_ d: AppData) -> Score {
        let month = d.thisMonth
        let paid = paid(d, in: month)
        let members = members(d)
        let total = paid.values.reduce(0, +)
        let w = weights(d, members: members).weights

        // 1. Баланс: насколько вклады близки к честным долям.
        let gap = members.reduce(0) { $0 + abs((paid[$1] ?? 0) - total * (w[$1] ?? 0)) }
        let fair = total > 0 ? max(0, 1 - gap / (2 * total)) : 1

        // 2. Темп: траты к этому дню против бюджета или обычного месяца.
        let cal = Cal.current
        let dayShare = min(1, max(0.03, Date().timeIntervalSince(month.start) / month.duration))
        var usual: Double = 0
        var months = 0
        for i in 1...3 {
            guard let day = cal.date(byAdding: .month, value: -i, to: Date()), let iv = cal.dateInterval(of: .month, for: day) else { continue }
            let v = FamilyMath.paid(d, in: iv).values.reduce(0, +)
            if v > 0 { usual += v; months += 1 }
        }
        let base = d.family.budget ?? (months > 0 ? usual / Double(months) : 0)
        let pace: Double
        let paceNote: String
        if base > 0 {
            let ratio = total / (base * dayShare)
            pace = min(1, max(0, 1.6 - ratio))
            paceNote = ratio <= 1 ? (d.family.budget != nil ? String(localized: "В рамках бюджета семьи") : String(localized: "Не больше обычного месяца"))
                                  : String(localized: "Быстрее обычного на \((ratio - 1).formatted(.percent.precision(.fractionLength(0))))")
        } else {
            pace = 0.7
            paceNote = String(localized: "Задайте бюджет семьи — будет с чем сравнить")
        }

        // 3. Участие: кто вносил общие траты в этом месяце.
        let active = members.filter { (paid[$0] ?? 0) > 0 }.count
        let part = members.count > 1 ? Double(active) / Double(members.count) : (total > 0 ? 1 : 0.5)

        let value = Int((10 * (0.35 * fair + 0.4 * pace + 0.25 * part)).rounded())
        let title = value >= 8 ? String(localized: "Отлично") : value >= 6 ? String(localized: "Хорошо") : value >= 4 ? String(localized: "Нормально") : String(localized: "Требует внимания")
        let parts = [
            Part(id: 0, title: String(localized: "Баланс вкладов"), symbol: "scalemass.fill", value: fair,
                 note: fair > 0.9 ? String(localized: "Каждый несёт свою долю") : String(localized: "Кто-то платит больше своей доли")),
            Part(id: 1, title: String(localized: "Темп общих трат"), symbol: "speedometer", value: pace, note: paceNote),
            Part(id: 2, title: String(localized: "Участие"), symbol: "person.2.fill", value: part, note: String(localized: "Вносили траты: \(active) из \(members.count)")),
        ]
        // Совет — по самой слабой части.
        let tip: String
        switch parts.min(by: { $0.value < $1.value })?.id {
        case 0: tip = String(localized: "Сведите счёты — ниже видно, кто кому сколько.")
        case 1: tip = d.family.budget == nil ? String(localized: "Следующий шаг: задать бюджет семьи на месяц.") : String(localized: "Притормозите общие траты до конца месяца.")
        default: tip = String(localized: "Попросите всех отмечать общие траты «В семью».")
        }
        return Score(value: value, title: title, parts: parts, tip: tip)
    }
}

// MARK: - Оценка семьи

struct FamilyScoreCard: View {
    @Environment(SpendStore.self) private var store
    @State private var askBudget = false
    @State private var budgetText = ""

    var body: some View {
        let d = store.data
        let s = FamilyMath.score(d)
        VStack(alignment: .leading, spacing: DS.s14) {
            HStack(spacing: DS.s16) {
                ZStack {
                    ProgressRing(progress: Double(s.value) / 10, lineWidth: 10, tint: Palette.violet)
                    VStack(spacing: 0) {
                        Text("\(s.value)").font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text(String(localized: "из 10")).font(.caption2).foregroundStyle(Palette.muted)
                    }
                }
                .frame(width: 84, height: 84)
                VStack(alignment: .leading, spacing: DS.s4) {
                    Eyebrow(String(localized: "Оценка семьи"), tint: Palette.violet)
                    Text(s.title).font(.system(.title3, design: .rounded).weight(.bold))
                    Text(s.tip).font(.footnote).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
            }
            VStack(spacing: DS.s10) {
                ForEach(s.parts) { p in
                    VStack(alignment: .leading, spacing: DS.s6) {
                        HStack(spacing: DS.s8) {
                            Image(systemName: p.symbol).font(.caption).foregroundStyle(Palette.violet).frame(width: 18)
                            Text(p.title).font(.subheadline.weight(.medium))
                            Spacer()
                            Text(p.note).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Palette.ink.opacity(0.07))
                                Capsule().fill(p.value > 0.66 ? Palette.income : p.value > 0.33 ? Palette.amber : Palette.coral)
                                    .frame(width: max(4, geo.size.width * p.value))
                            }
                        }
                        .frame(height: 5).padding(.leading, 26)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Button {
                budgetText = d.family.budget.map { String(format: "%.0f", $0) } ?? ""
                askBudget = true
            } label: {
                HStack {
                    Image(systemName: "chart.pie")
                    Text(d.family.budget.map { String(localized: "Бюджет семьи: \(Money.format($0, d.base)) в месяц") } ?? String(localized: "Задать бюджет семьи"))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .moneyPrivacy(store.hide)
        }
        .card(tint: Palette.violet)
        .alert(String(localized: "Бюджет семьи в месяц"), isPresented: $askBudget) {
            TextField(d.base, text: $budgetText).keyboardType(.decimalPad)
            Button(String(localized: "Сохранить")) {
                let v = AmountParser.parse(budgetText)
                store.change { $0.family.budget = (v ?? 0) > 0 ? v : nil }
            }
            if d.family.budget != nil {
                Button(String(localized: "Убрать бюджет"), role: .destructive) { store.change { $0.family.budget = nil } }
            }
            Button(String(localized: "Отмена"), role: .cancel) {}
        } message: {
            Text(String(localized: "Только общие траты, отмеченные «В семью». С ним оценка сравнивает темп с бюджетом, без него — с обычным месяцем."))
        }
    }
}

// MARK: - Кто сколько несёт

struct FamilyShareCard: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: String?
    @State private var editText = ""
    @State private var tick = 0

    var body: some View {
        let d = store.data
        let paid = FamilyMath.paid(d, in: d.thisMonth)
        let members = FamilyMath.members(d)
        let total = paid.values.reduce(0, +)
        let (w, fallback) = FamilyMath.weights(d, members: members)
        let mode = d.family.shareMode ?? 0
        let balances = members.map { ($0, (paid[$0] ?? 0) - total * (w[$0] ?? 0)) }
        let moves = FairShare.settle(balances)
        VStack(alignment: .leading, spacing: DS.s14) {
            CardHeader(symbol: "scalemass.fill", title: String(localized: "Честная доля"), tint: Palette.violet) { EmptyView() }
            Segments(selection: Binding(get: { mode }, set: { v in tick += 1; store.change { $0.family.shareMode = v == 0 ? nil : v } }),
                     items: [(0, String(localized: "Поровну")), (1, String(localized: "По доходу")), (2, String(localized: "Свои доли"))])
            Text(modeNote(mode)).font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)

            ForEach(members, id: \.self) { m in
                memberRow(d, m, paid: paid[m] ?? 0, fair: total * (w[m] ?? 0), share: w[m] ?? 0, mode: mode)
            }
            if mode == 1 && fallback {
                Label(String(localized: "Впишите доход каждого — пока делим поровну"), systemImage: "info.circle")
                    .font(.caption).foregroundStyle(Palette.amber)
            }
            Divider().opacity(0.3)
            if total <= 0 {
                Text(String(localized: "Общих трат в этом месяце пока нет")).font(.subheadline).foregroundStyle(Palette.muted)
            } else if moves.isEmpty {
                Label(String(localized: "Всё ровно — никто никому не должен"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
            } else {
                Eyebrow(String(localized: "Чтобы было честно"), tint: Palette.violet)
                ForEach(moves, id: \.self) { s in
                    HStack(spacing: DS.s8) {
                        Text(s.from).font(.subheadline.weight(.semibold))
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(Palette.muted)
                        Text(s.to).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(Money.format(s.amount, d.base)).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit().moneyPrivacy(store.hide)
                    }
                }
            }
            if mode == 1 {
                Text(String(localized: "Доходы хранятся только на этом iPhone и никому не отправляются."))
                    .font(.caption2).foregroundStyle(Palette.faint)
            }
        }
        .card()
        .haptic(.selection, trigger: tick)
        .alert(alertTitle(mode), isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField(mode == 2 ? "%" : d.base, text: $editText).keyboardType(.decimalPad)
            Button(String(localized: "Сохранить")) { save(mode) }
            Button(String(localized: "Отмена"), role: .cancel) { editing = nil }
        } message: { Text(editing ?? "") }
    }

    private func modeNote(_ mode: Int) -> String {
        switch mode {
        case 1: String(localized: "Каждый платит долю, равную доле своего дохода в общем. Больше зарабатываешь — больше вносишь.")
        case 2: String(localized: "Доли задаёте сами, например 60 на 40.")
        default: String(localized: "Каждый несёт одинаковую часть общих трат.")
        }
    }

    private func alertTitle(_ mode: Int) -> String { mode == 2 ? String(localized: "Доля, %") : String(localized: "Доход в месяц") }

    private func memberRow(_ d: AppData, _ m: String, paid: Double, fair: Double, share: Double, mode: Int) -> some View {
        let diff = paid - fair
        let isMe = m == FamilyMath.myName(d)
        return VStack(alignment: .leading, spacing: DS.s6) {
            HStack(spacing: DS.s10) {
                Text(String(m.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                    .frame(width: 30, height: 30).background(Circle().fill(Color(hex: Palette.swatches[abs(members(d).firstIndex(of: m) ?? 0) * 3 % Palette.swatches.count])))
                VStack(alignment: .leading, spacing: 1) {
                    Text(m).font(.subheadline.weight(.semibold))
                    Text(String(localized: "Доля \(share.formatted(.percent.precision(.fractionLength(0)))) · честно \(Money.format(fair, d.base))"))
                        .font(.caption).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                }
                Spacer(minLength: DS.s6)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Money.format(paid, d.base)).font(.subheadline.weight(.medium)).monospacedDigit().moneyPrivacy(store.hide)
                    if abs(diff) >= 0.5 {
                        Text((diff > 0 ? "+" : "−") + Money.format(abs(diff), d.base))
                            .font(.caption.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(diff > 0 ? Palette.income : Palette.coral).moneyPrivacy(store.hide)
                    }
                }
            }
            // Полоса: заплачено против честной доли (засечка).
            GeometryReader { geo in
                let maxV = max(paid, fair, 0.01) * 1.15
                ZStack(alignment: .leading) {
                    Capsule().fill(Palette.ink.opacity(0.07))
                    Capsule().fill(Palette.violet).frame(width: max(4, geo.size.width * paid / maxV))
                    Capsule().fill(Palette.ink).frame(width: 2, height: 12).offset(x: geo.size.width * fair / maxV - 1)
                }
            }
            .frame(height: 6).padding(.leading, 40)
            if mode == 1 || mode == 2 {
                Button {
                    editText = mode == 2 ? String(format: "%.0f", d.family.percents?[m] ?? share * 100)
                                         : (d.family.incomes?[m]).map { String(format: "%.0f", $0) } ?? ""
                    editing = m
                } label: {
                    Text(mode == 2 ? String(localized: "Изменить долю")
                         : (d.family.incomes?[m]).map { String(localized: "Доход \(Money.format($0, d.base)) · изменить") }
                            ?? (isMe && FamilyMath.myIncome(d) > 0 ? String(localized: "Доход по вашим операциям ~\(Money.format(FamilyMath.myIncome(d), d.base)) · изменить")
                                : String(localized: "Вписать доход")))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.ink.opacity(0.8))
                        .moneyPrivacy(store.hide)
                }
                .buttonStyle(.plain).padding(.leading, 40)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func members(_ d: AppData) -> [String] { FamilyMath.members(d) }

    private func save(_ mode: Int) {
        guard let m = editing else { return }
        let v = AmountParser.parse(editText)
        store.change { d in
            if mode == 2 {
                var p = d.family.percents ?? [:]; p[m] = v; d.family.percents = p
            } else {
                var inc = d.family.incomes ?? [:]; inc[m] = (v ?? 0) > 0 ? v : nil; d.family.incomes = inc
            }
        }
        tick += 1
        editing = nil
    }
}
