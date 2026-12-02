import SwiftUI

struct BudgetsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: LimitEdit?
    @State private var editingMonthly = false
    @State private var editingWeekend = false
    @State private var offset = 0
    @State private var confirmPlan = false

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
                CustomBudgetsSection()
                limits(d)
                weekend(d)
                Text(String(localized: "Бюджеты считаются в \(d.base). Траты в других валютах пересчитываются по текущему курсу."))
                    .font(.caption).foregroundStyle(Palette.faint).padding(.horizontal, DS.s4)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop()
        .navigationTitle(String(localized: "Бюджеты"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $editing) { e in LimitEditor(edit: e).environment(store).presentationDetents([.medium]) }
        .sheet(isPresented: $editingMonthly) {
            AmountPromptSheet(title: d.settings.budgetPeriod == .month ? String(localized: "Бюджет на месяц") : String(localized: "Бюджет на период"), subtitle: String(localized: "Сколько вы готовы тратить в месяц, не считая переводов."),
                              value: d.settings.monthlyBudget, currency: d.base, allowRemove: d.budget != nil) { v in
                store.updateSettings { $0.monthlyBudget = v }
            }
            .presentationDetents([.medium])
        }
        .sheet(isPresented: $editingWeekend) {
            AmountPromptSheet(title: String(localized: "Бюджет на выходные"), subtitle: String(localized: "С вечера пятницы до конца воскресенья. Одна сумма — меньше соблазна."),
                              value: d.settings.weekendBudget, currency: d.base, allowRemove: d.settings.weekendBudget != nil) { v in
                store.updateSettings { $0.weekendBudget = v }
            }
            .presentationDetents([.medium])
        }
    }

    // MARK: Месяц

    private func monthly(_ d: AppData) -> some View {
        let spent = d.spentThisMonth
        return VStack(spacing: DS.s16) {
            if let b = d.budget {
                let progress = spent / b
                let left = b - spent
                let tint = progress > 1 ? Palette.coral : progress > 0.85 ? Palette.amber : Palette.accent
                // Ожидаемая доля бюджета к сегодняшнему дню.
                let span = d.budgetSpan
                let expected = min(1, max(0, Date().timeIntervalSince(span.start) / span.duration))
                CardHeader(symbol: "chart.pie.fill", title: String(localized: "Бюджет на месяц"), tint: tint) {
                    StatusPill(text: progress > 1 ? String(localized: "Перерасход") : progress > expected + 0.05 ? String(localized: "Быстрее плана") : String(localized: "В графике"),
                               tint: progress > 1 ? Palette.coral : progress > expected + 0.05 ? Palette.amber : Palette.income)
                }
                ZStack {
                    ProgressRing(progress: min(progress, 1), lineWidth: 20, tint: tint, tint2: progress > 0.85 ? nil : Palette.accent3)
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
                    stat(String(localized: "Потрачено"), "\(Int((progress * 100).rounded()))%", tint)
                }
                Text(progress > expected + 0.05 ? String(localized: "Вы идёте быстрее плана — белая метка показывает, где стоило бы быть сегодня.")
                     : String(localized: "Вы в графике — белая метка показывает, где стоило бы быть сегодня."))
                    .font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                Button(String(localized: "Изменить бюджет")) { editingMonthly = true }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                periodSettings(d)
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
            Picker(String(localized: "Период"), selection: Binding(get: { s.budgetPeriod }, set: { v in store.updateSettings { $0.budgetPeriod = v } })) {
                ForEach(BudgetPeriod.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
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
        return HStack {
            Button { withAnimation { offset -= 1 } } label: { Image(systemName: "chevron.left").font(.headline) }
                .accessibilityLabel(String(localized: "Назад"))
            Spacer()
            Text(title).font(.headline)
            Spacer()
            Button { withAnimation { offset += 1 } } label: { Image(systemName: "chevron.right").font(.headline) }
                .disabled(offset >= 0)
                .accessibilityLabel(String(localized: "Вперёд"))
        }
        .foregroundStyle(Palette.ink)
        .padding(.horizontal, DS.s6)
    }

    private func pastPeriod(_ d: AppData) -> some View {
        let span = d.budgetSpan(containing: viewDate)
        let spent = d.spent(in: span)
        let b = d.settings.monthlyBudget
        return VStack(spacing: DS.s12) {
            ZStack {
                ProgressRing(progress: b.map { min(spent / max($0, 0.01), 1) } ?? 0, lineWidth: 18, tint: (b ?? .infinity) < spent ? Palette.coral : Palette.accent, tint2: (b ?? .infinity) < spent ? nil : Palette.accent3)
                VStack(spacing: DS.s4) {
                    Text(String(localized: "Потрачено")).font(.subheadline).foregroundStyle(Palette.muted)
                    Text(Money.format(spent, d.base)).font(.system(.title, design: .rounded, weight: .bold)).moneyPrivacy(store.hide)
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
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack {
                Text(String(localized: "Лимиты по категориям")).font(.headline)
                Spacer()
                Button { editing = LimitEdit(categoryID: nil, amount: nil) } label: {
                    Image(systemName: "plus").font(.headline).foregroundStyle(Palette.control)
                        .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: Palette.muted))
                }
            }
            if let b = d.settings.monthlyBudget, b > 0 {
                HStack {
                    Button { confirmPlan = true } label: {
                        Label(String(localized: "Авто-план"), systemImage: "sparkles").font(.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(Palette.control)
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
                Text(String(localized: "Например, «Кафе — не больше 200 в месяц». Мы предупредим, когда останется 15%."))
                    .font(.subheadline).foregroundStyle(Palette.muted)
            }
            ForEach(items) { r in
                Button { editing = LimitEdit(categoryID: r.category.id, amount: r.limit) } label: {
                    VStack(spacing: DS.s8) {
                        HStack(spacing: DS.s12) {
                            CategoryIcon(symbol: r.category.symbol, color: Color(hex: r.category.colorHex), size: DS.iconML)
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(r.category.name).foregroundStyle(Palette.ink)
                                Text(r.left >= 0 ? String(localized: "осталось \(Money.format(r.left, d.base))") : String(localized: "превышен на \(Money.format(-r.left, d.base))"))
                                    .font(.caption).foregroundStyle(r.left >= 0 ? Palette.muted : Palette.coral)
                                    .moneyPrivacy(store.hide)
                            }
                            Spacer()
                            Text("\(Money.short(r.spent, d.base)) / \(Money.short(r.limit, d.base))")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .moneyPrivacy(store.hide)
                        }
                        GeometryReader { g in
                            Capsule().fill(Palette.ink.opacity(0.07))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(r.tint).frame(width: g.size.width * min(r.spent / max(r.limit, 0.01), 1)).growIn()
                                }
                        }
                        .frame(height: 8)
                        ForEach(d.children(of: r.category.id).filter { (d.settings.subLimits[$0.id] ?? 0) > 0 }) { c in
                            let lim = d.settings.subLimits[c.id] ?? 1
                            let sp = d.items(in: month, kind: .expense).filter { $0.categoryID == c.id }.reduce(0) { $0 + d.baseAmount($1) }
                            HStack {
                                Text(c.name).font(.caption)
                                Spacer()
                                Text("\(Money.short(sp, d.base)) / \(Money.short(lim, d.base))").font(.caption.weight(.semibold))
                                    .foregroundStyle(sp > lim ? Palette.coral : Palette.muted).moneyPrivacy(store.hide)
                            }
                            .padding(.leading, DS.s48)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    // MARK: Выходные

    private func weekend(_ d: AppData) -> some View {
        let w = d.weekendInterval
        let spent = d.spent(in: w)
        return VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Image(systemName: "sun.max.fill").foregroundStyle(Palette.amber)
                Text(String(localized: "Бюджет на выходные")).font(.headline)
                Spacer()
                Button(d.settings.weekendBudget == nil ? String(localized: "Задать") : String(localized: "Изменить")) { editingWeekend = true }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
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
                        HStack {
                            if let c = d.category(categoryID) {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconS)
                                Text(c.name).foregroundStyle(Palette.ink)
                            } else {
                                Text(String(localized: "Выберите категорию")).foregroundStyle(Palette.ink)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(Palette.faint)
                        }
                    }
                    .disabled(edit.categoryID != nil)
                    AmountField(placeholder: String(localized: "Лимит в месяц"), value: $amount, currency: d.base)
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
                        Button(String(localized: "Убрать лимит"), role: .destructive) {
                            if let id = edit.categoryID { store.updateSettings { $0.categoryLimits[id] = nil } }
                            dismiss()
                        }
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
    @State var value: Double?
    var currency: String
    var allowRemove = false
    var preview: ((Double) -> String)? = nil
    var onSave: (Double?) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.s16) {
                Text(subtitle).font(.subheadline).foregroundStyle(Palette.muted)
                AmountField(placeholder: "0", value: $value, currency: currency)
                    .font(.system(size: DS.fixed(40), weight: .bold, design: .rounded))
                    .focused($focused)
                    .padding(DS.s20)
                    .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.card))
                if let preview, let v = value, v > 0 {
                    Text(preview(v)).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        .monospacedDigit().contentTransition(.numericText())
                }
                Spacer()
                PrimaryButton(title: String(localized: "Сохранить")) {
                    onSave(value.flatMap { $0 > 0 ? $0 : nil })
                    dismiss()
                }
                if allowRemove {
                    Button(String(localized: "Убрать")) { onSave(nil); dismiss() }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.coral)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(DS.s20)
            .background(Palette.bg)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } } }
            .onAppear { focused = true }
        }
    }
}

struct BudgetCategoriesView: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let d = store.data
        let ex = Set(d.settings.budgetExcluded)
        List {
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
            .listRowBackground(Palette.card)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(String(localized: "Категории в бюджете"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
