import SwiftUI
import Charts

// MARK: - Капитал: динамика, вехи, доли счетов, покупательная способность

extension AppData {
    /// Капитал на дату: текущий минус всё, что пришло и ушло после неё.
    func netWorth(at date: Date) -> Double {
        var v = netWorth
        for t in txns where t.date > date {
            guard let a = account(t.accountID), !a.excludeFromNetWorth else { continue }
            let x = convert(t.amount, from: t.currency, to: base)
            if t.kind == .expense { v += x } else if t.kind == .income { v -= x }
        }
        return v
    }
}

struct CapitalInsightsCard: View {
    @Environment(SpendStore.self) private var store
    @AppStorage("capitalRange") private var months = 6
    @State private var showMirror = false
    @AppStorage("capitalGoal") private var goal = 0.0
    @State private var askGoal = false
    @State private var goalDraft: Double?
    @State private var scrub: Date?

    var body: some View {
        let d = store.data
        let now = d.netWorth
        let points: [(Date, Double)] = (0...max(1, months)).reversed().map { i in
            let day = Cal.current.date(byAdding: .month, value: -i, to: Date()) ?? Date()
            return (day, i == 0 ? now : d.netWorth(at: day))
        }
        let start = points.first?.1 ?? now
        let delta = now - start
        let isHigh = now > 0 && points.dropLast().allSatisfy { $0.1 < now }
        let shares = d.accounts.filter { !$0.excludeFromNetWorth }
            .map { (name: $0.name, value: max(0, d.convert(d.balance(of: $0), from: $0.currency, to: d.base))) }
            .filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let positive = shares.reduce(0) { $0 + $1.value }
        VStack(alignment: .leading, spacing: DS.s12) {
            Segments(selection: $months, items: [(1, String(localized: "1 мес.")), (3, String(localized: "3 мес.")), (6, String(localized: "6 мес.")), (12, String(localized: "1 год"))])
            // Палец на графике: каким был капитал в выбранный месяц.
            let picked: (Date, Double)? = scrub.flatMap { at in points.min { abs($0.0.timeIntervalSince(at)) < abs($1.0.timeIntervalSince(at)) } }
            Chart {
                ForEach(points, id: \.0) { p in
                    LineMark(x: .value("d", p.0), y: .value("v", p.1)).interpolationMethod(.monotone).foregroundStyle(Palette.accent)
                    AreaMark(x: .value("d", p.0), y: .value("v", p.1)).interpolationMethod(.monotone)
                        .foregroundStyle(LinearGradient(colors: [Palette.accent.opacity(0.25), .clear], startPoint: .top, endPoint: .bottom))
                }
                if let picked {
                    RuleMark(x: .value("d", picked.0)).foregroundStyle(Palette.ink.opacity(0.28)).lineStyle(StrokeStyle(lineWidth: 1))
                        .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                            ScrubCallout(title: picked.0.formatted(.dateTime.month(.wide).year()), value: store.hide ? "•••" : Money.format(picked.1, d.base))
                        }
                    PointMark(x: .value("d", picked.0), y: .value("v", picked.1)).foregroundStyle(Palette.accent).symbolSize(70)
                }
            }
            .chartYAxis(.hidden).chartXAxis(.hidden).frame(height: 90)
            .chartXSelection(value: $scrub)
            .haptic(.selection, trigger: picked?.0)
            .accessibilityLabel(String(localized: "Капитал за период"))
            if abs(delta) > 0.5 {
                Label(delta > 0 ? String(localized: "Больше на \(Money.format(delta, d.base)) за период")
                                : String(localized: "Меньше на \(Money.format(-delta, d.base)) за период"),
                      systemImage: delta > 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(delta > 0 ? Palette.income : Palette.coral).moneyPrivacy(store.hide)
            }
            if isHigh {
                Label(String(localized: "Новый максимум за период"), systemImage: "star.fill")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Palette.amber)
            }
            if positive > 0, shares.count > 1 {
                // Где лежат деньги: одна полоса долей и подписи с цветной точкой.
                let colors: [Color] = [Palette.accent, Palette.sky, Palette.violet, Palette.lime, Palette.amber]
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Где лежат деньги")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                    GeometryReader { g in
                        HStack(spacing: 2) {
                            ForEach(Array(shares.prefix(5).enumerated()), id: \.offset) { i, s in
                                Capsule().fill(colors[i % colors.count])
                                    .frame(width: max(6, (g.size.width - 8) * s.value / positive))
                            }
                        }
                    }
                    .frame(height: 8)
                    ForEach(Array(shares.prefix(3).enumerated()), id: \.offset) { i, s in
                        HStack(spacing: DS.s8) {
                            Circle().fill(colors[i % colors.count]).frame(width: 8, height: 8)
                            Text(s.name).font(.footnote).lineLimit(1)
                            Spacer()
                            Text(Money.short(s.value, d.base)).font(.footnote).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                            Text("\(Int((s.value / positive * 100).rounded()))%").font(.footnote.weight(.semibold)).monospacedDigit()
                                .frame(minWidth: 40, alignment: .trailing)
                        }
                    }
                }
                .padding(DS.s12)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
            }
            // Действия — стеклянными плашками в ряд, а не голым текстом.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: DS.s8) { mirrorButton; goalButton(d) }
                VStack(alignment: .leading, spacing: DS.s8) { mirrorButton; goalButton(d) }
            }
        }
        .card()
        .alert(String(localized: "Цель по капиталу"), isPresented: $askGoal) {
            TextField(String(localized: "Сумма"), value: $goalDraft, format: .number).keyboardType(.decimalPad)
            Button(String(localized: "Готово")) { goal = max(0, goalDraft ?? 0) }
            Button(String(localized: "Отмена"), role: .cancel) {}
        } message: { Text(String(localized: "Пустое поле убирает цель.")) }
        .sheet(isPresented: $showMirror) { InflationMirror(amount: max(0, now), currency: d.base).presentationDetents([.medium, .large]) }
    }
    private var mirrorButton: some View {
        Button { showMirror = true } label: {
            Label(String(localized: "Сколько это будет стоить потом"), systemImage: "hourglass")
                .font(.footnote.weight(.semibold)).lineLimit(1)
                .padding(.horizontal, DS.s12).frame(minHeight: 36)
        }
        .buttonStyle(.plain).foregroundStyle(Palette.control)
        .glassTrack(Capsule())
    }

    private func goalButton(_ d: AppData) -> some View {
        Button { goalDraft = goal > 0 ? goal : nil; askGoal = true } label: {
            Label(goal > 0 ? String(localized: "Цель по капиталу: \(Money.short(goal, d.base))") : String(localized: "Поставить цель по капиталу"), systemImage: "flag")
                .font(.footnote.weight(.semibold)).lineLimit(1)
                .padding(.horizontal, DS.s12).frame(minHeight: 36)
        }
        .buttonStyle(.plain).foregroundStyle(Palette.control)
        .glassTrack(Capsule())
    }

}

/// Покупательная способность накоплений через N месяцев при заданной инфляции.
struct InflationMirror: View {
    @Environment(\.dismiss) private var dismiss
    let amount: Double
    let currency: String
    @AppStorage("inflationRate") private var rate = 5.0
    @State private var months = 12.0

    var body: some View {
        let future = amount / pow(1 + rate / 100, months / 12)
        let lost = amount > 0 ? (1 - future / amount) * 100 : 0
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(String(localized: "Сейчас у вас")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                        Text(Money.format(amount, currency)).font(.system(.title, design: .rounded).weight(.bold)).monospacedDigit()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).card()
                    VStack(alignment: .leading, spacing: DS.s8) {
                        Text(String(localized: "Через \(Int(months)) мес. на эти деньги можно будет купить как на"))
                            .font(.subheadline).foregroundStyle(Palette.muted)
                        BigAmount(value: future, currency: currency, size: 36)
                            .contentTransition(.numericText())
                        Text("−\(String(format: "%.1f", lost))%").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral).monospacedDigit()
                        Slider(value: $months, in: 1...60, step: 1)
                            .accessibilityLabel(String(localized: "Срок в месяцах"))
                    }
                    .card()
                    Stepper(value: $rate, in: 0...50, step: 0.5) {
                        Text(String(localized: "Инфляция в год: \(String(format: "%.1f", rate))%")).monospacedDigit()
                    }
                    .card()
                    Text(String(localized: "Ставку задаёте вы: приложение не получает официальные данные об инфляции. Расчёт показывает, сколько потеряют деньги, которые лежат без процентов."))
                        .font(.caption).foregroundStyle(Palette.faint)
                }
                .padding(DS.s16)
            }
            .backdrop(Palette.amber)
            .navigationTitle(String(localized: "Деньги во времени")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() } } }
        }
    }
}

// MARK: - Категория по месяцам года

struct CategoryYearCard: View {
    @Environment(SpendStore.self) private var store
    let categoryID: String

    @State private var scrub: Date?

    var body: some View {
        let d = store.data
        let ids = Set([categoryID] + d.children(of: categoryID).map(\.id))
        let months: [(Date, Double)] = (0..<12).reversed().compactMap { i in
            guard let day = Cal.current.date(byAdding: .month, value: -i, to: Date()),
                  let iv = Cal.current.dateInterval(of: .month, for: day) else { return nil }
            let sum = d.txns.filter { $0.kind == .expense && $0.excluded != true && ids.contains($0.categoryID ?? "") && iv.contains($0.date) }
                .reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
            return (iv.start, sum)
        }
        let total = months.reduce(0) { $0 + $1.1 }
        let used = months.filter { $0.1 > 0 }.count
        let avg = used > 0 ? total / Double(used) : 0
        if total > 0 {
            VStack(alignment: .leading, spacing: DS.s10) {
                Text(String(localized: "\(d.category(categoryID)?.name ?? "") за год")).font(.headline)
                let picked: (Date, Double)? = scrub.flatMap { at in months.min { abs($0.0.timeIntervalSince(at)) < abs($1.0.timeIntervalSince(at)) } }
                Chart {
                    ForEach(months, id: \.0) { m in
                        BarMark(x: .value("m", m.0, unit: .month), y: .value("v", m.1))
                            .foregroundStyle(Color(hex: d.category(categoryID)?.colorHex ?? 0x818CF8).opacity(picked == nil || picked?.0 == m.0 ? 1 : 0.4)).cornerRadius(4)
                    }
                    RuleMark(y: .value("avg", avg)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Palette.muted)
                    if let picked {
                        RuleMark(x: .value("m", picked.0, unit: .month)).foregroundStyle(.clear)
                            .annotation(position: .top, spacing: DS.s4, overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                                ScrubCallout(title: picked.0.formatted(.dateTime.month(.wide)), value: store.hide ? "•••" : Money.format(picked.1, d.base))
                            }
                    }
                }
                .chartXSelection(value: $scrub)
                .haptic(.selection, trigger: picked?.0)
                .chartYAxis(.hidden)
                .chartXAxis { AxisMarks(values: .stride(by: .month, count: 3)) { _ in AxisValueLabel(format: .dateTime.month(.narrow)) } }
                .frame(height: 110)
                .accessibilityLabel(String(localized: "Траты по месяцам за год"))
                HStack {
                    Text(String(localized: "В среднем \(Money.format(avg, d.base)) в месяц"))
                    Spacer()
                    Text(String(localized: "За год \(Money.short(total, d.base))"))
                }
                .font(.footnote).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
            }
            .card()
        }
    }
}

// MARK: - Привычки: день недели, число операций, число категорий

struct HabitFactsCard: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let from = Cal.current.date(byAdding: .day, value: -90, to: Date()) ?? Date()
        let list = d.txns.filter { $0.kind == .expense && $0.excluded != true && $0.date >= from }
        if list.count >= 10 {
            let byDay = Dictionary(grouping: list) { Cal.current.component(.weekday, from: $0.date) }
            let top = byDay.max { $0.value.count < $1.value.count }
            let cats = Set(list.compactMap(\.categoryID)).count
            VStack(alignment: .leading, spacing: DS.s8) {
                Text(String(localized: "Также заметно")).font(.headline)
                if let top {
                    fact("calendar", String(localized: "Чаще всего вы тратите по дням: \(Cal.current.standaloneWeekdaySymbols[top.key - 1])"))
                }
                fact("number", String(localized: "\(list.count) трат за 90 дней"))
                fact("square.grid.2x2", String(localized: "Категорий в ходу: \(cats)"))
                Text(String(localized: "«Обычно» в приложении — это медиана за прошлые месяцы: редкие крупные покупки её не искажают."))
                    .font(.caption).foregroundStyle(Palette.faint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
    }

    private func fact(_ symbol: String, _ text: String) -> some View {
        Label(text, systemImage: symbol).font(.subheadline).foregroundStyle(Palette.ink)
    }
}

// MARK: - Долги: закрыть все долги человека

extension SpendStore {
    /// Закрывает открытые долги человека, не привязанные к счёту: у привязанных возврат должен пройти через счёт.
    func settleAll(person: String) {
        let before = data.debts
        var n = 0
        change { d in
            for i in d.debts.indices where d.debts[i].person == person && !d.debts[i].closed && d.debts[i].accountID == nil {
                d.debts[i].repaid = d.debts[i].amount; d.debts[i].closed = true; n += 1
            }
        }
        guard n > 0 else {
            show(String(localized: "Эти долги проведены через счёт — закройте их по одному"), symbol: "info.circle.fill", tint: 0xFBBF24)
            return
        }
        show(String(localized: "Закрыто долгов: \(n)"), symbol: "checkmark.circle.fill", tint: 0x4ADE80, actionTitle: String(localized: "Отменить")) { [weak self] in
            self?.change { $0.debts = before }
        }
    }
}

// MARK: - Теги категории по умолчанию

struct DefaultTagsSection: View {
    @Binding var tags: [String]?
    @State private var draft = ""

    var body: some View {
        Section {
            ForEach(tags ?? [], id: \.self) { t in
                HStack {
                    Text("#\(t)")
                    Spacer()
                    Button { tags = (tags ?? []).filter { $0 != t } } label: { Image(systemName: "minus.circle.fill").spokenSymbol("minus.circle.fill").foregroundStyle(Palette.coral) }
                        .buttonStyle(.plain).accessibilityLabel(String(localized: "Удалить"))
                }
            }
            HStack {
                TextField(String(localized: "Новый тег"), text: $draft).textInputAutocapitalization(.never).onSubmit(add)
                Button(action: add) { Image(systemName: "plus.circle.fill") }.disabled(clean.isEmpty)
                    .accessibilityLabel(String(localized: "Добавить"))
            }
        } header: { Text(String(localized: "Теги по умолчанию")) } footer: {
            Text(String(localized: "Эти теги сами добавятся к новым операциям этой категории."))
        }
    }

    private var clean: String { draft.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "").lowercased() }
    private func add() {
        let t = clean
        guard !t.isEmpty, !(tags ?? []).contains(t) else { return }
        tags = (tags ?? []) + [t]; draft = ""
    }
}

// MARK: - Трекер: цель по сбережённому

struct TrackerGoalLine: View {
    let tracker: AbstainTracker

    var body: some View {
        if let goal = tracker.goal, goal > 0 {
            let saved = tracker.saved()
            VStack(alignment: .leading, spacing: DS.s6) {
                Text(String(localized: "Сбережено \(Money.format(saved, tracker.currency)) из \(Money.short(goal, tracker.currency))"))
                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                RulerBar(fraction: min(1, saved / goal)).tint(Color(hex: tracker.colorHex))
                if saved < goal, tracker.dailyCost > 0 {
                    Text(String(localized: "Осталось дней: \(Int(((goal - saved) / tracker.dailyCost).rounded(.up)))"))
                        .font(.caption).foregroundStyle(Palette.muted).monospacedDigit()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card(padding: 14, radius: 20)
        }
    }
}

// MARK: - Балл: как это работает

struct ScoreHowCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Label(String(localized: "Как это работает"), systemImage: "questionmark.circle").font(.headline)
            Text(String(localized: "Балл складывается из четырёх областей с равным весом: сбережения, соблюдение бюджета, прогресс целей и резервный фонд. Область, которую вы ещё не настроили, считается нулём."))
                .font(.subheadline).foregroundStyle(Palette.muted)
            Text(String(localized: "Это личный ориентир, а не кредитный рейтинг и не финансовый совет."))
                .font(.caption).foregroundStyle(Palette.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Фонарик в сканере ценников

import AVFoundation

struct TorchButton: View {
    @State private var on = false

    var body: some View {
        if let device = AVCaptureDevice.default(for: .video), device.hasTorch {
            GlassButton(symbol: on ? "flashlight.on.fill" : "flashlight.off.fill", size: 48) {
                guard (try? device.lockForConfiguration()) != nil else { return }
                device.torchMode = on ? .off : .on
                device.unlockForConfiguration()
                on.toggle()
            }
            .accessibilityLabel(String(localized: "Фонарик"))
        }
    }
}

// MARK: - Поездка ещё раз

extension SpendStore {
    func planAgain(_ trip: Trip) {
        let days = max(0, Cal.current.dateComponents([.day], from: trip.start, to: trip.end).day ?? 0)
        let start = Cal.current.startOfDay(for: Date().addingTimeInterval(30 * 86_400))
        var copy = trip
        copy.id = UUID()
        copy.start = start
        copy.end = Cal.current.date(byAdding: .day, value: days, to: start) ?? start
        change { $0.trips.append(copy) }
        show(String(localized: "Поездка добавлена через месяц — поправьте даты"), symbol: "airplane", tint: 0x60A5FA)
    }
}

// MARK: - Долг одной фразой

enum DebtPhrase {
    /// iOwe — nil, если во фразе не сказано, кто кому должен: тогда выбор переключателя не трогаем.
    struct Result { var person: String; var iOwe: Bool?; var amount: Double? }

    private static let mine = ["я долж", "я винен", "я винна", "я задолжал", "i owe", "debo", "je dois", "datorez", "мен қарыз"]
    private static let theirs = ["мне", "мені", "owes me", "me debe", "me doit", "îmi dator", "маған"]
    private static let stop: Set<String> = ["я", "мне", "мені", "должен", "должна", "винен", "винна", "i", "owe", "owes", "me", "debo", "debe", "je", "dois", "doit", "datorez", "datorează", "îmi", "мен", "маған", "қарыз", "to", "à", "lui"]

    /// Разбирает «Андрей должен мне 50» или «я должен Маше 300». Возвращает nil, пока в фразе нет ни имени, ни суммы.
    static func parse(_ text: String) -> Result? {
        let low = text.lowercased()
        let words = text.split(whereSeparator: { $0 == " " || $0 == "," }).map(String.init)
        var amount: Double?
        var names: [String] = []
        for w in words {
            if let v = Double(w.replacingOccurrences(of: ",", with: ".")) { amount = amount ?? v; continue }
            if stop.contains(w.lowercased()) || w.count < 2 { continue }
            if w.first?.isLetter == true, Currencies.all.contains(w.uppercased()) == false { names.append(w) }
        }
        guard amount != nil || !names.isEmpty else { return nil }
        let direction: Bool? = mine.contains { low.contains($0) } ? true
            : theirs.contains { low.contains($0) } ? false : nil
        return Result(person: names.prefix(2).joined(separator: " "), iOwe: direction, amount: amount)
    }
}
