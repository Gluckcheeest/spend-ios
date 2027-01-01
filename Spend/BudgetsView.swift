import SwiftUI

struct BudgetsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: LimitEdit?
    /// Перенос остатка: что тянут, над чем держат и открытый лист переноса.
    @State private var moving: BudgetMove?
    @State private var dropTarget: String?
    @State private var editingMonthly = false
    @State private var editingWeekend = false
    @State private var offset = 0
    @State private var pickingMonth = false
    @State private var confirmPlan = false
    @State private var showSettings = DebugFlags.args.contains("-budget-settings")

    struct LimitEdit: Identifiable {
        var categoryID: String?
        var amount: Double?
        var id: String { categoryID ?? "new" }
    }

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                periodNav(d)
                if offset == 0 { monthly(d) } else { pastPeriod(d) }
                // Лимиты — сразу под кольцом: это то, за чем сюда приходят.
                limits(d)
                CustomBudgetsSection()
                weekend(d)
                Text(String(localized: "Бюджеты считаются в \(d.base). Траты в других валютах пересчитываются по текущему курсу."))
                    .font(.caption).foregroundStyle(Palette.faint).padding(.horizontal, DS.s4)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop(Palette.income)
        .navigationTitle(String(localized: "Бюджеты"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { e in LimitEditor(edit: e).environment(store).presentationDetents([.large]) }
        .sheet(isPresented: $editingMonthly) {
            AmountPromptSheet(title: d.settings.budgetPeriod == .month ? String(localized: "Бюджет на месяц") : String(localized: "Бюджет на период"), subtitle: String(localized: "Сколько вы готовы тратить в месяц, не считая переводов."),
                              value: d.settings.monthlyBudget, currency: d.base, allowRemove: d.budget != nil) { v in
                store.updateSettings { $0.monthlyBudget = v }
            }
            .presentationDetents([.height(690), .large])
            .themedSheet(Palette.accent)
        }
        .sheet(isPresented: $pickingMonth) {
            MonthPickerSheet(selected: viewDate) { date in withAnimation(.snappy) { offset = periodsBack(to: date) } }
                .themedSheet(Palette.income)
        }
        .sheet(isPresented: $editingWeekend) {
            AmountPromptSheet(title: String(localized: "Бюджет на выходные"), subtitle: String(localized: "С вечера пятницы до конца воскресенья. Одна сумма — меньше соблазна."),
                              value: d.settings.weekendBudget, currency: d.base, allowRemove: d.settings.weekendBudget != nil) { v in
                store.updateSettings { $0.weekendBudget = v }
            }
            .presentationDetents([.height(690), .large])
            .themedSheet(Palette.accent)
        }
    }

    /// Процент без нелепых «11150%»: больше 999 — показываем во сколько раз превышено.
    static func percent(_ p: Double) -> String {
        let v = Int((p * 100).rounded())
        if v > 999 { return "×" + String(format: "%.0f", p) }
        return "\(v)%"
    }

    // MARK: Месяц

    private func monthly(_ d: AppData) -> some View {
        let spent = d.spentThisMonth
        return VStack(spacing: DS.s16) {
            if let b = d.budget {
                let progress = spent / b
                let left = b - spent
                // Ожидаемая доля бюджета к сегодняшнему дню.
                let span = d.budgetSpan
                let expected = min(1, max(0, Date().timeIntervalSince(span.start) / span.duration))
                let ahead = progress > expected + 0.05
                let tint = progress > 1 ? Palette.coral : ahead ? Palette.amber : Palette.income
                CardHeader(symbol: "chart.pie.fill", title: String(localized: "Бюджет на месяц"), tint: tint) {
                    StatusPill(text: progress > 1 ? String(localized: "Перерасход") : progress > expected + 0.05 ? String(localized: "Быстрее плана") : String(localized: "В графике"),
                               tint: progress > 1 ? Palette.coral : progress > expected + 0.05 ? Palette.amber : Palette.income)
                }
                ZStack {
                    ProgressRing(progress: min(progress, 1), lineWidth: 20, tint: tint, tint2: progress > 1 || ahead ? nil : Palette.cyan)
                    // Метка «где должны быть сегодня».
                    Circle()
                        .trim(from: max(0, expected - 0.003), to: min(1, expected + 0.003))
                        .stroke(Palette.ink.opacity(0.9), style: StrokeStyle(lineWidth: 26, lineCap: .butt))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: DS.s4) {
                        Text(left >= 0 ? String(localized: "Осталось") : String(localized: "Перерасход")).font(.subheadline).foregroundStyle(Palette.muted)
                        Text(Money.format(abs(left), d.base))
                            .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            .foregroundStyle(left >= 0 ? Palette.ink : Palette.coral)
                            .moneyPrivacy(store.hide)
                        Text(String(localized: "из \(Money.format(b, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                }
                .frame(width: 220, height: 220)
                .padding(.top, DS.s6)
                HStack(spacing: DS.s10) {
                    stat(String(localized: "В день можно"), d.perDayAllowance.map { Money.format($0, d.base) } ?? "—", Palette.accent)
                    stat(String(localized: "Дней осталось"), "\(d.daysLeftInMonth)", Palette.ink)
                    stat(String(localized: "Потрачено"), Self.percent(progress), tint)
                }
                Text(progress > expected + 0.05 ? String(localized: "Вы идёте быстрее плана — белая метка показывает, где стоило бы быть сегодня.")
                     : String(localized: "Вы в графике — белая метка показывает, где стоило бы быть сегодня."))
                    .font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                HStack(spacing: DS.s8) {
                    Button { editingMonthly = true } label: {
                        Label(String(localized: "Изменить бюджет"), systemImage: "pencil")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                            .frame(maxWidth: .infinity).frame(minHeight: 44)
                            .background(Capsule().fill(Palette.ink.opacity(0.08)))
                    }
                    // Правила периода спрятаны: они меняются редко и не должны отодвигать лимиты вниз.
                    Button { withAnimation(.spring(duration: 0.35, bounce: 0.12)) { showSettings.toggle() } } label: {
                        Label(String(localized: "Период и правила"), systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(showSettings ? Palette.onInk : Palette.ink)
                            .frame(maxWidth: .infinity).frame(minHeight: 44)
                            .background(Capsule().fill(showSettings ? Palette.ink : Palette.ink.opacity(0.08)))
                    }
                    .accessibilityAddTraits(showSettings ? .isSelected : [])
                }
                .buttonStyle(PressStyle())
                .labelStyle(.titleOnly)
                .lineLimit(1).minimumScaleFactor(0.8)
                if showSettings { periodSettings(d).transition(.opacity.combined(with: .move(edge: .top))) }
            } else {
                EmptyState(symbol: "chart.pie.fill", title: String(localized: "Бюджет на месяц"),
                           subtitle: String(localized: "Задайте сумму — и главная покажет, сколько можно тратить в день, а виджет подскажет остаток."),
                           button: String(localized: "Задать бюджет")) { editingMonthly = true }
            }
        }
        .frame(maxWidth: .infinity)
        .card(tint: (d.budget.map { spent / $0 > 1 } ?? false) ? Palette.coral : Palette.accent)
    }

    private func periodSettings(_ d: AppData) -> some View {
        let s = d.settings
        return VStack(spacing: 0) {
            Segments(selection: Binding(get: { s.budgetPeriod }, set: { v in store.updateSettings { $0.budgetPeriod = v } }), items: BudgetPeriod.allCases.map { ($0, $0.title) })
            .padding(.bottom, DS.s12)
            if s.budgetPeriod == .payday {
                Text(String(localized: "Период начинается в день зарплаты и длится до следующей. Зарплатой считаются доходы в категории «Зарплата»; пока их нет — считаем по месяцу."))
                    .font(.caption).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, DS.s8)
            }
            if s.budgetPeriod == .month {
                Stepper(value: Binding(get: { s.budgetStartDay }, set: { v in store.updateSettings { $0.budgetStartDay = v } }), in: 1...28) {
                    HStack {
                        Text(String(localized: "Начало месяца"))
                        Spacer()
                        Text(String(localized: "\(s.budgetStartDay)-е число")).foregroundStyle(Palette.muted)
                    }
                }
                .padding(.vertical, DS.s6)
            }
            NavigationLink {
                BudgetCategoriesView()
            } label: {
                HStack {
                    Text(String(localized: "Категории в бюджете"))
                    Spacer()
                    Text(s.budgetExcluded.isEmpty ? String(localized: "все") : String(localized: "без \(s.budgetExcluded.count)")).foregroundStyle(Palette.muted)
                }
            }
            .padding(.vertical, DS.s6)
            Toggle(String(localized: "Переносить остаток"), isOn: Binding(get: { s.budgetRollover }, set: { v in store.updateSettings { $0.budgetRollover = v } }))
                .padding(.vertical, DS.s6)
            Toggle(String(localized: "Учитывать будущие платежи"), isOn: Binding(get: { s.budgetIncludePlanned }, set: { v in store.updateSettings { $0.budgetIncludePlanned = v } }))
                .padding(.vertical, DS.s6)
            Text(String(localized: "Остаток прошлого периода добавится к бюджету, перерасход — вычтется. Будущие платежи заранее уменьшают остаток."))
                .font(.caption2).foregroundStyle(Palette.faint).frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.subheadline)
        .tint(Palette.control)
        .padding(DS.s14)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.ink.opacity(0.04)))
    }

    private func stat(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(spacing: DS.s4) {
            Text(value).font(.system(.headline, design: .rounded)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }

    // MARK: Лимиты категорий

    /// Сколько периодов назад лежит выбранная дата: шагаем от текущего периода, пока он её не накроет.
    private func periodsBack(to date: Date) -> Int {
        let d = store.data
        var iv = d.budgetSpan
        var n = 0
        while !iv.contains(date) && iv.start > date && n > -240 {
            iv = d.budgetSpan(containing: iv.start.addingTimeInterval(-1)); n -= 1
        }
        return n
    }

    private var viewDate: Date {
        let span = store.data.budgetSpan
        guard offset != 0 else { return Date() }
        var date = span.start
        for _ in 0..<abs(offset) {
            let iv = store.data.budgetSpan(containing: date)
            date = offset < 0 ? iv.start.addingTimeInterval(-1) : iv.end.addingTimeInterval(1)
        }
        return date
    }

    private func periodNav(_ d: AppData) -> some View {
        let span = d.budgetSpan(containing: viewDate)
        let f = Date.FormatStyle().day().month(.abbreviated)
        let title = d.settings.budgetPeriod == .month && d.settings.budgetStartDay == 1
            ? DayFormat.monthName(span.start).capitalizedFirst
            : "\(span.start.formatted(f)) – \(span.end.addingTimeInterval(-1).formatted(f))"
        return PeriodPill(title: title, canForward: offset < 0, onTitle: { pickingMonth = true }, back: { withAnimation { offset -= 1 } }, forward: { withAnimation { offset += 1 } })
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, DS.s6)
    }

    private func pastPeriod(_ d: AppData) -> some View {
        let span = d.budgetSpan(containing: viewDate)
        let spent = d.spent(in: span)
        let b = d.settings.monthlyBudget
        return VStack(spacing: DS.s12) {
            ZStack {
                ProgressRing(progress: b.map { min(spent / max($0, 0.01), 1) } ?? 0, lineWidth: 18, tint: (b ?? .infinity) < spent ? Palette.coral : Palette.income, tint2: (b ?? .infinity) < spent ? nil : Palette.cyan)
                VStack(spacing: DS.s4) {
                    Text(String(localized: "Потрачено")).font(.subheadline).foregroundStyle(Palette.muted)
                    BigAmount(value: spent, currency: d.base, size: 30).moneyPrivacy(store.hide)
                    if let b { Text(String(localized: "из \(Money.format(b, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide) }
                }
            }
            .frame(width: 200, height: 200)
            if let b {
                Text(spent <= b ? String(localized: "Уложились, запас \(Money.format(b - spent, d.base))") : String(localized: "Перерасход \(Money.format(spent - b, d.base))"))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(spent <= b ? Palette.income : Palette.coral).moneyPrivacy(store.hide)
            }
        }
        .frame(maxWidth: .infinity)
        .card()
    }

    private func limits(_ d: AppData) -> some View {
        let month = d.budgetSpan(containing: viewDate)
        let items = d.settings.categoryLimits.compactMap { id, limit -> LimitRow? in
            guard let c = d.category(id) else { return nil }
            return LimitRow(category: c, limit: limit, spent: d.limitSpent(id, in: month))
        }
        .sorted { $0.spent / $0.limit > $1.spent / $1.limit }
        return VStack(alignment: .leading, spacing: DS.s12) {
            TileHeader(symbol: "gauge.with.needle.fill", title: String(localized: "Лимиты по категориям"), tint: Palette.blue) {
                Button { editing = LimitEdit(categoryID: nil, amount: nil) } label: {
                    Image(systemName: "plus").font(.headline).foregroundStyle(Palette.ink)
                        .frame(width: 36, height: 36).background(Circle().fill(Palette.ink.opacity(0.08)))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text(String(localized: "Добавить")))
            }
            .padding(.horizontal, DS.s4).padding(.top, DS.s4)
            if let b = d.settings.monthlyBudget, b > 0 {
                HStack {
                    Button { confirmPlan = true } label: {
                        Label(String(localized: "Авто-план"), systemImage: "sparkles").font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
                            .background(Capsule().fill(LinearGradient(colors: [Palette.violet.opacity(0.35), Palette.blue.opacity(0.25)], startPoint: .leading, endPoint: .trailing)))
                    }
                    .buttonStyle(PressStyle())
                    Spacer()
                    if !items.isEmpty {
                        let total = d.limitsTotal
                        HStack(spacing: DS.s6) {
                            Circle().fill(total <= b ? Palette.income : Palette.coral).frame(width: 8, height: 8)
                            Text(total <= b ? String(localized: "Сбалансировано") : String(localized: "Лимиты больше бюджета на \(Money.short(total - b, d.base))"))
                                .font(.caption.weight(.semibold)).foregroundStyle(total <= b ? Palette.income : Palette.coral)
                        }
                    }
                }
                .padding(.horizontal, DS.s4)
                .confirmationDialog(String(localized: "Разложить бюджет по категориям?"), isPresented: $confirmPlan, titleVisibility: .visible) {
                    Button(String(localized: "Разложить")) {
                        let plan = d.autoPlan()
                        if plan.isEmpty {
                            store.show(String(localized: "Нужны траты хотя бы за один прошлый месяц"), symbol: "info.circle.fill")
                        } else {
                            store.updateSettings { $0.categoryLimits = plan }
                            store.show(String(localized: "Лимиты заданы по вашим обычным тратам"), symbol: "sparkles")
                        }
                    }
                } message: {
                    Text(String(localized: "Лимиты категорий будут заменены: бюджет делится пропорционально вашим средним тратам за 3 прошлых месяца."))
                }
            }
            if items.isEmpty {
                EmptyIdeas(text: String(localized: "Например, «Кафе — не больше 200 в месяц». Мы предупредим, когда останется 15%."),
                           ideas: d.categories.filter { $0.kind == .expense && $0.parentID == nil }.prefix(5).map { ($0.symbol, Color(hex: $0.colorHex)) },
                           button: String(localized: "Добавить лимит"), tint: Palette.blue) {
                    editing = LimitEdit(categoryID: nil, amount: nil)
                }
            }
            ForEach(items) { r in
                let fraction = r.spent / max(r.limit, 0.01)
                let perDay = offset == 0 && r.left > 0 && d.daysLeftInMonth > 0 ? r.left / Double(d.daysLeftInMonth) : nil
                Button { editing = LimitEdit(categoryID: r.category.id, amount: r.limit) } label: {
                    VStack(alignment: .leading, spacing: DS.s12) {
                        HStack(spacing: DS.s12) {
                            CategoryIcon(symbol: r.category.symbol, color: Color(hex: r.category.colorHex), size: DS.iconML)
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(r.category.name).font(.headline).foregroundStyle(Palette.ink).lineLimit(1)
                                (Text(Money.short(r.spent, d.base)).fontWeight(.semibold).foregroundStyle(Palette.ink)
                                 + Text(" " + String(localized: "из \(Money.short(r.limit, d.base))")).foregroundStyle(Palette.muted))
                                    .font(.caption).monospacedDigit().moneyPrivacy(store.hide)
                            }
                            Spacer(minLength: DS.s8)
                            StatusPill(text: "\(Int((fraction * 100).rounded())) %", tint: r.tint)
                        }
                        HStack(alignment: .lastTextBaseline) {
                            VStack(alignment: .leading, spacing: 0) {
                                Eyebrow(r.left >= 0 ? String(localized: "Осталось") : String(localized: "Перерасход"), tint: r.left >= 0 ? Palette.muted : Palette.coral)
                                BigAmount(value: abs(r.left), currency: d.base, size: 30, color: r.left >= 0 ? Palette.ink : Palette.coral)
                                    .moneyPrivacy(store.hide)
                            }
                            Spacer(minLength: DS.s8)
                            if let perDay {
                                VStack(alignment: .trailing, spacing: 1) {
                                    Text(Money.format(perDay, d.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                                        .foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                                    Text(String(localized: "В день можно")).font(.caption2).foregroundStyle(Palette.muted)
                                }
                            }
                        }
                        PaceLine(fraction: fraction, expected: offset == 0 ? min(1, max(0, Date().timeIntervalSince(month.start) / month.duration)) : nil, tint: r.tint)
                        ForEach(d.children(of: r.category.id).filter { (d.settings.subLimits[$0.id] ?? 0) > 0 }) { c in
                            let lim = d.settings.subLimits[c.id] ?? 1
                            let sp = d.items(in: month, kind: .expense).filter { $0.categoryID == c.id }.reduce(0) { $0 + d.baseAmount($1) }
                            HStack {
                                Text(c.name).font(.caption).foregroundStyle(Palette.ink)
                                Spacer()
                                Text("\(Money.short(sp, d.base)) / \(Money.short(lim, d.base))").font(.caption.weight(.semibold))
                                    .foregroundStyle(sp > lim ? Palette.coral : Palette.muted).moneyPrivacy(store.hide)
                            }
                        }
                    }
                    .card(padding: DS.s16, radius: DS.rCard, tint: r.tint)
                    // Над этой карточкой держат другую — она подсвечивается целиком.
                    .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous)
                        .strokeBorder(Color(hex: r.category.colorHex).opacity(dropTarget == r.id ? 0.9 : 0), lineWidth: 2))
                    .scaleEffect(dropTarget == r.id ? 1.02 : 1)
                    .contentShape(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
                }
                .buttonStyle(.plain)
                // Остаток переносится перетаскиванием карточки на карточку; то же — через долгое нажатие.
                .draggable(r.id) {
                    Label(r.category.name, systemImage: r.category.symbol).font(.subheadline.weight(.semibold))
                        .padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                        .background(Capsule().fill(.surface))
                }
                .dropDestination(for: String.self) { ids, _ in
                    guard let from = ids.first, from != r.id, items.contains(where: { $0.id == from }) else { return false }
                    moving = BudgetMove(from: from, to: r.id)
                    return true
                } isTargeted: { on in
                    withAnimation(.snappy) { dropTarget = on ? r.id : (dropTarget == r.id ? nil : dropTarget) }
                }
                .contextMenu {
                    if items.count > 1 {
                        Menu {
                            ForEach(items.filter { $0.id != r.id }) { other in
                                Button { moving = BudgetMove(from: r.id, to: other.id) } label: { Label(other.category.name, systemImage: other.category.symbol) }
                            }
                        } label: { Label(String(localized: "Перенести остаток в…"), systemImage: "arrow.left.arrow.right") }
                    }
                    Button { editing = LimitEdit(categoryID: r.category.id, amount: r.limit) } label: { Label(String(localized: "Изменить лимит"), systemImage: "pencil") }
                }
            }
            if items.count > 1 {
                Label(String(localized: "Перетащите категорию на другую, чтобы перенести остаток."), systemImage: "hand.draw")
                    .font(.caption).foregroundStyle(Palette.faint).padding(.horizontal, DS.s4)
            }
        }
        .sheet(item: $moving) { m in
            BudgetMoveSheet(move: m).environment(store)
                .presentationDetents([.height(430)])
                
                .themedSheet(Palette.income)
        }
        .onAppear {
            // `-budget-move` открывает перенос между первыми двумя лимитами — для снимков.
            if DebugFlags.args.contains("-budget-move"), moving == nil, items.count > 1 { moving = BudgetMove(from: items[0].id, to: items[1].id) }
        }
        .haptic(.selection, trigger: dropTarget)
    }

    // MARK: Выходные

    private func weekend(_ d: AppData) -> some View {
        let w = d.weekendInterval
        let spent = d.spent(in: w)
        return VStack(alignment: .leading, spacing: DS.s12) {
            TileHeader(symbol: "sun.max.fill", title: String(localized: "Бюджет на выходные"), tint: Palette.amber) {
                Button(d.settings.weekendBudget == nil ? String(localized: "Задать") : String(localized: "Изменить")) { editingWeekend = true }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
                    .background(Capsule().fill(Palette.ink.opacity(0.08)))
                    .buttonStyle(PressStyle())
            }
            if let b = d.settings.weekendBudget, b > 0 {
                let p = spent / b
                HStack(alignment: .firstTextBaseline) {
                    Text(Money.format(max(0, b - spent), d.base)).font(.system(.title, design: .rounded).weight(.bold)).moneyPrivacy(store.hide)
                    Text(d.isWeekendNow ? String(localized: "осталось на эти выходные") : String(localized: "на ближайшие выходные")).font(.subheadline).foregroundStyle(Palette.muted)
                }
                GeometryReader { g in
                    Capsule().fill(Palette.ink.opacity(0.07))
                        .overlay(alignment: .leading) {
                            Capsule().fill(p > 1 ? Palette.coral : Palette.amber).frame(width: g.size.width * min(p, 1)).growIn()
                        }
                }
                .frame(height: 8)
                Text("\(DayFormat.dayMonth(w.start)), 18:00 — \(DayFormat.dayMonth(w.end.addingTimeInterval(-1)))")
                    .font(.caption).foregroundStyle(Palette.muted)
                let streak = d.weekendStreak
                if streak > 0 {
                    Label(String(localized: "\(streak) выходных подряд в рамках бюджета"), systemImage: "flame.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
                }
            } else {
                Text(String(localized: "Одна сумма на пятницу-вечер, субботу и воскресенье. На главной в эти дни вместо «в день» будет остаток на выходные."))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
        }
        .card()
    }
}

/// Перенос части лимита из одной категории в другую.
struct BudgetMove: Identifiable, Hashable {
    var from: String
    var to: String
    var id: String { from + ">" + to }
}

struct BudgetMoveSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let move: BudgetMove
    @State private var amount: Double = 0
    @State private var ready = false

    var body: some View {
        let d = store.data
        let a = d.category(move.from), b = d.category(move.to)
        let limA = d.settings.categoryLimits[move.from] ?? 0, limB = d.settings.categoryLimits[move.to] ?? 0
        let spentA = d.limitSpent(move.from, in: d.budgetSpan(containing: Date()))
        let free = max(0, ((limA - spentA) * 100).rounded() / 100)
        VStack(spacing: DS.s16) {
            Capsule().fill(Palette.ink.opacity(0.18)).frame(width: 36, height: 5).padding(.top, DS.s8)
            Text(String(localized: "Перенести остаток")).font(.headline)
            HStack(spacing: DS.s12) {
                side(a, limit: limA - amount, base: d.base, losing: true)
                Image(systemName: "arrow.right").font(.headline.weight(.bold)).foregroundStyle(Palette.muted)
                    .symbolEffect(.bounce, value: amount)
                side(b, limit: limB + amount, base: d.base, losing: false)
            }
            if free <= 0 {
                Text(String(localized: "В этой категории свободного остатка нет — переносить нечего."))
                    .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                Spacer(minLength: 0)
            } else {
                BigAmount(value: amount, currency: d.base, size: 40, roll: false)
                Slider(value: $amount, in: 0...free)
                    .tint(Color(hex: b?.colorHex ?? 0x9CA3AF))
                    .accessibilityLabel(Text(String(localized: "Сколько перенести")))
                HStack(spacing: DS.s8) {
                    part(String(localized: "Четверть"), free / 4)
                    part(String(localized: "Половина"), free / 2)
                    part(String(localized: "Всё"), free)
                }
                Spacer(minLength: 0)
                PrimaryButton(title: String(localized: "Перенести \(Money.format(amount, d.base))")) {
                    let v = (amount * 100).rounded() / 100
                    guard v > 0 else { dismiss(); return }
                    store.updateSettings { st in
                        st.categoryLimits[move.from] = max(0, (st.categoryLimits[move.from] ?? 0) - v)
                        st.categoryLimits[move.to] = (st.categoryLimits[move.to] ?? 0) + v
                    }
                    store.show(String(localized: "Перенесено: \(Money.format(v, d.base))"), symbol: "arrow.left.arrow.right")
                    Haptic.success()
                    dismiss()
                }
                .disabled(amount <= 0).opacity(amount <= 0 ? 0.5 : 1)
            }
        }
        .padding(.horizontal, DS.s20).padding(.bottom, DS.s12)
        .onAppear { if !ready { ready = true; amount = free } }
        .haptic(.selection, trigger: Int(free > 0 ? amount / free * 20 : 0))
    }

    private func side(_ c: SpendCategory?, limit: Double, base: String, losing: Bool) -> some View {
        let tint = Color(hex: c?.colorHex ?? 0x9CA3AF)
        return VStack(spacing: DS.s6) {
            CategoryIcon(symbol: c?.symbol ?? "questionmark", color: tint, size: DS.iconML)
            Text(c?.name ?? "—").font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
            Text(Money.short(max(0, limit), base)).font(.system(.footnote, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(amount > 0 ? (losing ? Palette.coral : Palette.income) : Palette.muted)
                .contentTransition(.numericText())
            Text(String(localized: "лимит")).font(.caption2).foregroundStyle(Palette.faint)
        }
        .frame(maxWidth: .infinity)
        .card(padding: DS.s12, radius: DS.rXL, tint: tint)
    }

    private func part(_ title: String, _ value: Double) -> some View {
        Button { withAnimation(.snappy) { amount = (value * 100).rounded() / 100 } } label: {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink)
                .frame(maxWidth: .infinity).frame(minHeight: 40)
                .background(Capsule().fill(Palette.ink.opacity(0.08)))
        }
        .buttonStyle(PressStyle())
    }
}

struct LimitRow: Identifiable {
    var category: SpendCategory
    var limit: Double
    var spent: Double
    var id: String { category.id }
    var left: Double { limit - spent }
    var tint: Color {
        let p = spent / max(limit, 0.01)
        return p > 1 ? Palette.coral : p > 0.85 ? Palette.amber : Color(hex: category.colorHex)
    }
}

// MARK: - Редактор лимита

struct LimitEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let edit: BudgetsView.LimitEdit
    @State private var categoryID: String?
    @State private var amount: Double?
    @State private var picking = false
    @State private var subs: [String: Double] = [:]

    init(edit: BudgetsView.LimitEdit) {
        self.edit = edit
        _categoryID = State(initialValue: edit.categoryID)
        _amount = State(initialValue: edit.amount)
    }

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: store.data.category(categoryID)?.symbol ?? "gauge.with.dots.needle.33percent", color: store.data.category(categoryID).map { Color(hex: $0.colorHex) } ?? Palette.accent, title: store.data.category(categoryID)?.name ?? "", amount: amount, currency: store.data.base)
                Section {
                    Button { picking = true } label: {
                        IconField(symbol: "tag.fill") {
                            Text(String(localized: "Категория")).foregroundStyle(Palette.ink)
                            Spacer()
                            if let c = d.category(categoryID) {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: 24)
                                Text(c.name).foregroundStyle(Palette.ink).lineLimit(1)
                            } else {
                                Text(String(localized: "Выбрать")).foregroundStyle(Palette.muted)
                            }
                            if edit.categoryID == nil {
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                            }
                        }
                    }
                    .disabled(edit.categoryID != nil)
                    IconField(symbol: "gauge.with.dots.needle.33percent") {
                        AmountField(placeholder: String(localized: "Лимит в месяц"), value: $amount, currency: d.base)
                    }
                    // Подсказки по своей истории: обычная сумма за месяц и чуть строже.
                    if let id = categoryID {
                        let usual = usualSpend(d, id)
                        if usual > 0 {
                            ScrollView(.horizontal) {
                                HStack(spacing: DS.s8) {
                                    ForEach([0.8, 1.0, 1.2], id: \.self) { k in
                                        let v = (usual * k / 10).rounded() * 10
                                        Button { withAnimation(.snappy) { amount = v } } label: {
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(k < 1 ? String(localized: "Строже") : k > 1 ? String(localized: "С запасом") : String(localized: "Как обычно"))
                                                    .font(.caption2).foregroundStyle(Palette.muted)
                                                Text(Money.short(v, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink)
                                            }
                                            .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(amount == v ? Palette.accent.opacity(0.22) : Palette.ink.opacity(0.06)))
                                            .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).strokeBorder(Palette.accent, lineWidth: amount == v ? 1.5 : 0))
                                        }
                                        .buttonStyle(PressStyle())
                                    }
                                }
                            }
                            .scrollIndicators(.hidden)
                        }
                    }
                } footer: {
                    if let id = categoryID {
                        Text(String(localized: "В этом месяце уже потрачено \(Money.format(d.limitSpent(id, in: d.budgetSpan), d.base))."))
                    }
                }
                if let id = categoryID, let top = d.topCategory(id), !d.children(of: top.id).isEmpty {
                    Section {
                        ForEach(d.children(of: top.id)) { c in
                            HStack {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconS)
                                Text(c.name)
                                Spacer()
                                AmountField(placeholder: String(localized: "нет"), value: Binding(get: { subs[c.id] }, set: { subs[c.id] = $0 }), currency: d.base)
                                    .frame(width: 110)
                            }
                        }
                    } header: { Text(String(localized: "Лимиты подкатегорий")) } footer: {
                        Text(String(localized: "Необязательно. Например, внутри «Кафе» отдельно ограничить кофе."))
                    }
                }
                if edit.categoryID != nil {
                    Section {
                        Button(role: .destructive) {
                            if let id = edit.categoryID { store.updateSettings { $0.categoryLimits[id] = nil } }
                            dismiss()
                        } label: {
                            Label(String(localized: "Убрать лимит"), systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .foregroundStyle(Palette.coral)
                    }
                }
            }
            .navigationTitle(String(localized: "Лимит"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) {
                        if let id = categoryID, let a = amount, a > 0 {
                            // Лимит ставится на категорию верхнего уровня.
                            let top = d.topCategory(id)?.id ?? id
                            let kids = Set(d.children(of: top).map(\.id))
                            let s = subs
                            store.updateSettings { st in
                                st.categoryLimits[top] = a
                                for k in kids { st.subLimits[k] = (s[k] ?? 0) > 0 ? s[k] : nil }
                            }
                        }
                        dismiss()
                    }
                    .disabled(categoryID == nil || (amount ?? 0) <= 0)
                }
            }
            .sheet(isPresented: $picking) { CategoryPickerSheet(kind: .expense, selection: $categoryID).environment(store) }
            .onAppear { subs = d.settings.subLimits }
        }
    }
}

// MARK: - Ввод одной суммы

struct AmountPromptSheet: View {
    @Environment(\.dismiss) private var dismiss
    var title: String
    var subtitle: String
    var currency: String
    var allowRemove = false
    var preview: ((Double) -> String)? = nil
    var onSave: (Double?) -> Void
    @State private var text: String

    init(title: String, subtitle: String, value: Double?, currency: String, allowRemove: Bool = false,
         preview: ((Double) -> String)? = nil, onSave: @escaping (Double?) -> Void) {
        self.title = title; self.subtitle = subtitle; self.currency = currency
        self.allowRemove = allowRemove; self.preview = preview; self.onSave = onSave
        _text = State(initialValue: (value ?? 0) > 0 ? NumberPad.plain(value ?? 0) : "")
    }

    private var value: Double { NumberPad.value(text) }

    /// Окно суммы — своя клавиатура, а не системная: лист не прыгает и не подлагивает при открытии.
    var body: some View {
        VStack(spacing: DS.s12) {
            HStack {
                GlassButton(symbol: "xmark") { dismiss() }
                Spacer()
                Text(title).font(.headline).lineLimit(1)
                Spacer()
                GlassButton(symbol: "checkmark", label: String(localized: "Сохранить")) { save() }
                    .opacity(value > 0 ? 1 : 0.35).disabled(value <= 0)
            }
            Text(subtitle).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            BigAmount(value: value, currency: currency, size: 52, color: value > 0 ? Palette.ink : Palette.faint, roll: false)
                .padding(.top, DS.s4)
            if let preview, value > 0 {
                Text(preview(value)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                    .monospacedDigit().contentTransition(.numericText())
            }
            HStack(spacing: DS.s8) {
                ForEach(steps, id: \.self) { v in
                    Button { text = NumberPad.plain(v) } label: {
                        Text(Money.short(v, currency)).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, DS.s14).frame(minHeight: 36)
                            .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                    }
                    .buttonStyle(PressStyle())
                }
            }
            NumberPad(text: $text).padding(.top, DS.s4)
            PrimaryButton(title: String(localized: "Сохранить")) { save() }
                .opacity(value > 0 ? 1 : 0.4).disabled(value <= 0)
            if allowRemove {
                Button(String(localized: "Убрать")) { onSave(nil); dismiss() }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral)
            }
        }
        .padding(DS.s16)
        .backdrop(Palette.income)
    }

    private var steps: [Double] {
        let unit = Money.roundUnit(currency)
        return [unit * 5, unit * 10, unit * 50]
    }

    private func save() {
        guard value > 0 else { return }
        onSave(value)
        dismiss()
    }
}

struct BudgetCategoriesView: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let ex = Set(d.settings.budgetExcluded)
        GlassList {
            Section {
                ForEach(d.topCategories(.expense)) { c in
                    Toggle(isOn: Binding(get: { !ex.contains(c.id) }, set: { on in
                        store.updateSettings { s in s.budgetExcluded.removeAll { $0 == c.id }; if !on { s.budgetExcluded.append(c.id) } }
                    })) {
                        HStack(spacing: DS.s12) {
                            CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconS)
                            Text(c.name)
                        }
                    }
                }
            } footer: {
                Text(String(localized: "Выключенные категории не тратят общий бюджет — например, аренда или крупные покупки."))
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.income)
        .navigationTitle(String(localized: "Категории в бюджете"))
        .navigationBarTitleDisplayMode(.inline)
    }
}


extension LimitEditor {
    /// Сколько в среднем уходило на категорию за три прошлых месяца.
    func usualSpend(_ d: AppData, _ id: String) -> Double {
        let cal = Cal.current
        var total = 0.0, n = 0
        for back in 1...3 {
            guard let ref = cal.date(byAdding: .month, value: -back, to: Date()) else { continue }
            let span = d.budgetSpan(containing: ref)
            let v = d.limitSpent(id, in: span)
            if v > 0 { total += v; n += 1 }
        }
        return n > 0 ? total / Double(n) : 0
    }
}
