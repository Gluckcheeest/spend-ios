import SwiftUI

// MARK: - Выбор категории (два уровня)

struct CategoryPickerSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.squareIcons) private var squareIcons
    var kind: TxKind
    @Binding var selection: String?
    @State private var parent: SpendCategory?
    @State private var editing: SpendCategory?
    @State private var query = ""
    @State private var expanded = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: DS.s12), count: 4)

    var body: some View {
        let d = store.data
        NavigationStack {
            ScrollView {
                if !query.isEmpty {
                    let found = d.categories.filter { $0.kind == kind && $0.name.localizedCaseInsensitiveContains(query) }
                    LazyVGrid(columns: columns, spacing: DS.s20) {
                        ForEach(found) { c in
                            cell(c, title: c.name, selected: selection == c.id) { pick(c.id) }
                        }
                    }
                    .padding(DS.s20)
                    if found.isEmpty {
                        Text(String(localized: "Ничего не найдено")).foregroundStyle(Palette.muted).padding(.top, DS.s40)
                    }
                } else if expanded && parent == nil {
                    VStack(alignment: .leading, spacing: DS.s20) {
                        // Категории без подкатегорий — одной сеткой, а не по одной в ряд под своим же названием.
                        let leaves = d.topCategories(kind).filter { d.children(of: $0.id).isEmpty }
                        if !leaves.isEmpty {
                            LazyVGrid(columns: columns, spacing: DS.s14) {
                                ForEach(leaves) { c in cell(c, title: c.name, selected: selection == c.id) { pick(c.id) } }
                            }
                        }
                        ForEach(d.topCategories(kind).filter { !d.children(of: $0.id).isEmpty }) { top in
                            VStack(alignment: .leading, spacing: DS.s10) {
                                Text(top.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                                LazyVGrid(columns: columns, spacing: DS.s14) {
                                    cell(top, title: top.name, selected: selection == top.id) { pick(top.id) }
                                    ForEach(d.children(of: top.id)) { c in cell(c, title: c.name, selected: selection == c.id) { pick(c.id) } }
                                }
                            }
                        }
                    }
                    .padding(DS.s20)
                } else if let p = parent {
                    LazyVGrid(columns: columns, spacing: DS.s20) {
                        cell(p, title: String(localized: "Вся «\(p.name)»"), selected: selection == p.id) { pick(p.id) }
                        ForEach(d.children(of: p.id)) { c in
                            cell(c, title: c.name, selected: selection == c.id) { pick(c.id) }
                        }
                        addCell { editing = SpendCategory(id: UUID().uuidString, name: "", symbol: p.symbol, colorHex: p.colorHex, parentID: p.id, kind: kind, order: d.children(of: p.id).count) }
                    }
                    .padding(DS.s20)
                } else {
                    LazyVGrid(columns: columns, spacing: DS.s20) {
                        ForEach(d.topCategories(kind)) { c in
                            let hasKids = !d.children(of: c.id).isEmpty
                            let selected = selection == c.id || d.category(selection)?.parentID == c.id
                            cell(c, title: c.name, selected: selected, more: hasKids) {
                                if hasKids { withAnimation(.snappy) { parent = c } } else { pick(c.id) }
                            }
                        }
                        addCell { editing = SpendCategory(id: UUID().uuidString, name: "", symbol: "star.fill", colorHex: Palette.swatches.randomElement() ?? 0x34D399, kind: kind, order: d.topCategories(kind).count) }
                    }
                    .padding(DS.s20)
                    if selection != nil {
                        Button(String(localized: "Без категории")) { pick(nil) }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Palette.muted)
                            .padding(.bottom, DS.s20)
                    }
                }
            }
            .backdrop(tint)
            .navigationTitle(parent?.name ?? String(localized: "Категория"))
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: String(localized: "Поиск категории"))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    if parent == nil {
                        Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                            Image(systemName: expanded ? "square.grid.2x2" : "list.bullet.indent")
                        }
                        .accessibilityLabel(expanded ? String(localized: "Только группы") : String(localized: "Все подкатегории"))
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    if parent != nil {
                        Button { withAnimation(.snappy) { parent = nil } } label: { Image(systemName: "chevron.left").accessibilityLabel(Text("Назад")) }
                    } else {
                        Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) }
                    }
                }
            }
        }
        // Сразу видно всю сетку и «Без категории»; во весь экран — тот же цветной фон, без тёмного провала.
        .presentationDetents([.fraction(0.78), .large])
        .presentationBackground { ZStack { Palette.bg; SheetGlow(tint: tint) } }
        .sheet(item: $editing) { c in
            CategoryEditor(category: c, isNew: true) { saved in pick(saved.id) }
                .environment(store)
        }
    }

    private var tint: Color { kind == .income ? Palette.income : Palette.indigo }

    /// Форма плитки значка — круг или скруглённый квадрат, как выбрано в настройках.
    private var plateShape: AnyShape {
        squareIcons ? AnyShape(RoundedRectangle(cornerRadius: DS.iconXL * 0.3, style: .continuous)) : AnyShape(Circle())
    }

    private func pick(_ id: String?) {
        selection = id
        dismiss()
    }

    private func cell(_ c: SpendCategory, title: String, selected: Bool, more: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s8) {
                // Выбор — та же рамка, что в ленте категорий: по форме плитки, с отступом и свечением.
                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconXL)
                    .overlay(plateShape.stroke(selected ? Palette.ink : .clear, lineWidth: 2).padding(-4))
                    .shadow(color: Color(hex: c.colorHex).opacity(selected ? 0.45 : 0), radius: DS.s10)
                    .scaleEffect(selected ? 1.05 : 1)
                    .overlay(alignment: .topTrailing) {
                        if more {
                            Image(systemName: "ellipsis.circle.fill").font(.system(.subheadline)).foregroundStyle(Palette.muted)
                                .background(Circle().fill(Palette.bg))
                        }
                    }
                Text(title).font(.caption.weight(selected ? .semibold : .medium)).lineLimit(2).multilineTextAlignment(.center)
                    .foregroundStyle(selected ? Palette.ink : Palette.ink.opacity(0.85))
                    .frame(height: 32, alignment: .top)
            }
        }
        .buttonStyle(PressStyle())
    }

    private func addCell(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s8) {
                Image(systemName: "plus").font(.system(.title2, weight: .semibold)).foregroundStyle(Palette.muted)
                    .frame(width: DS.iconXL, height: DS.iconXL)
                    .background(plateShape.stroke(Palette.faint, style: StrokeStyle(lineWidth: 1.5, dash: [5])))
                Text(String(localized: "Новая")).font(.caption.weight(.medium)).foregroundStyle(Palette.muted).frame(height: 32, alignment: .top)
            }
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Выбор счёта

struct AccountPickerSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var exclude: UUID?
    @Binding var selection: UUID?

    var body: some View {
        let d = store.data
        NavigationStack {
            List {
                ForEach(d.visibleAccounts.filter { $0.id != exclude }) { a in
                    Button {
                        selection = a.id
                        dismiss()
                    } label: {
                        HStack(spacing: DS.s14) {
                            CategoryIcon(symbol: a.kind.symbol, color: Color(hex: a.colorHex), size: DS.iconML)
                            VStack(alignment: .leading) {
                                Text(a.name).foregroundStyle(Palette.ink)
                                Text(Money.format(d.balance(of: a), a.currency)).font(.footnote).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            if selection == a.id { Image(systemName: "checkmark").foregroundStyle(Palette.control) }
                        }
                    }
                }
            }
            .themedList(Palette.indigo)
            .navigationTitle(String(localized: "Куда"))
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Заметка и продавец (с недавними)

struct NoteSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var note: String
    @Binding var merchant: String
    @FocusState private var focus: Bool
    @StateObject private var finder = PlaceFinder()

    var body: some View {
        let sorted = store.data.txns.sorted { $0.date > $1.date }
        let recentNotes = Array(sorted.map(\.note).filter { !$0.isEmpty }.uniqued().prefix(8))
        let recentPlaces = Array(sorted.map(\.merchant).filter { !$0.isEmpty }.uniqued().prefix(8))
        NavigationStack {
            Form {
                Section {
                    TextField(String(localized: "Заметка"), text: $note, axis: .vertical).focused($focus)
                    if !recentNotes.isEmpty { chips(recentNotes) { note = $0 } }
                } header: { Text(String(localized: "Заметка")) }
                Section {
                    TextField(String(localized: "Магазин, кафе, сайт…"), text: $merchant)
                    Button { finder.find { merchant = $0 } } label: {
                        HStack {
                            Label(String(localized: "Текущее местоположение"), systemImage: "location.fill")
                            if finder.busy { Spacer(); ProgressView() }
                        }
                    }
                    if !recentPlaces.isEmpty { chips(recentPlaces) { merchant = $0 } }
                } header: { Text(String(localized: "Где")) } footer: {
                    Text(String(localized: "По названию продавца Embera запомнит категорию и подставит её в следующий раз."))
                }
            }
            .themedList(Palette.indigo)
            .navigationTitle(String(localized: "Заметка"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() }.bold() } }
            .onAppear { focus = true }
        }
    }

    private func chips(_ items: [String], pick: @escaping (String) -> Void) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: DS.s8) {
                ForEach(items, id: \.self) { s in
                    Button { pick(s) } label: { Chip(title: s, symbol: "clock.arrow.circlepath") }.buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
    }
}

// MARK: - Теги

struct TagsSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Binding var tags: [String]
    var categoryID: String? = nil
    @State private var text = ""

    /// Теги, которые чаще всего ставили с этой категорией.
    private var frequent: [String] {
        guard let categoryID else { return [] }
        var count: [String: Int] = [:]
        for t in store.data.txns where t.categoryID == categoryID { for tag in t.tags { count[tag, default: 0] += 1 } }
        return count.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }.prefix(4).map(\.key)
    }

    @FocusState private var typing: Bool

    private func tint(_ tag: String) -> Color {
        Color(hex: Palette.swatches[tag.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Palette.swatches.count])
    }

    private func toggle(_ t: String) {
        withAnimation(.snappy) { if tags.contains(t) { tags.removeAll { $0 == t } } else { tags.append(t) } }
    }

    var body: some View {
        let q = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "").lowercased()
        let all = Array(Set(store.data.txns.flatMap(\.tags))).sorted()
        let rest = all.filter { !tags.contains($0) && (q.isEmpty || $0.contains(q)) }
        let often = frequent.filter { !tags.contains($0) && (q.isEmpty || $0.contains(q)) }
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    // Поле-плашки: пробел или запятая превращают слово в тег, касание плашки её снимает.
                    FlowLayout(spacing: DS.s8) {
                        ForEach(tags, id: \.self) { t in
                            Button { toggle(t) } label: {
                                HStack(spacing: DS.s4) {
                                    Text("#\(t)").font(.system(.subheadline, design: .rounded).weight(.semibold))
                                    Image(systemName: "xmark").font(.caption2.weight(.bold)).opacity(0.6)
                                }
                                .foregroundStyle(Palette.ink)
                                .padding(.horizontal, DS.s10).frame(minHeight: 34)
                                .background(Capsule().fill(tint(t).opacity(0.22)))
                                .overlay(Capsule().strokeBorder(tint(t).opacity(0.45), lineWidth: 1))
                            }
                            .buttonStyle(PressStyle())
                            .transition(.scale(scale: 0.6).combined(with: .opacity))
                            .accessibilityLabel(Text(String(localized: "Убрать #\(t)")))
                        }
                        TextField(tags.isEmpty ? String(localized: "Новый тег") : String(localized: "ещё тег"), text: $text)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .focused($typing).submitLabel(.done)
                            .frame(minWidth: 110, minHeight: 34)
                            .fixedSize(horizontal: true, vertical: false)
                            .onSubmit { add(); typing = true }
                            .onChange(of: text) { _, new in
                                if new.last == " " || new.last == "," { text = String(new.dropLast()); add() }
                            }
                    }
                    .padding(DS.s12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.card))
                    .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.ink.opacity(typing ? 0.28 : 0.08), lineWidth: 1))
                    .contentShape(Rectangle()).onTapGesture { typing = true }
                    .animation(.snappy, value: typing)

                    if !q.isEmpty, !all.contains(q), !tags.contains(q) {
                        Button(action: add) {
                            Label(String(localized: "Создать #\(q)"), systemImage: "plus")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .padding(.horizontal, DS.s14).frame(minHeight: 40)
                                .background(Capsule().fill(Palette.ink.opacity(0.08)))
                        }
                        .buttonStyle(PressStyle())
                    }
                    if !often.isEmpty { cloud(String(localized: "Часто с этой категорией"), often) }
                    if !rest.filter({ !often.contains($0) }).isEmpty { cloud(String(localized: "Теги"), rest.filter { !often.contains($0) }) }
                }
                .padding(.horizontal, DS.s16).padding(.top, DS.s8).padding(.bottom, DS.s32)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.bg.ignoresSafeArea())
            .navigationTitle(String(localized: "Теги"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { add(); dismiss() }.bold() } }
            .haptic(.selection, trigger: tags.count)
        }
    }

    private func cloud(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Eyebrow(title)
            FlowLayout(spacing: DS.s8) {
                ForEach(items, id: \.self) { t in
                    Button { toggle(t); text = "" } label: {
                        HStack(spacing: DS.s6) {
                            Circle().fill(tint(t)).frame(width: 7, height: 7)
                            Text(t).font(.system(.subheadline, design: .rounded).weight(.medium))
                        }
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, DS.s12).frame(minHeight: 36)
                        .background(Capsule().fill(Palette.ink.opacity(0.07)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private func add() {
        let t = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "#", with: "").lowercased()
        guard !t.isEmpty else { return }
        withAnimation(.snappy) { if !tags.contains(t) { tags.append(t) } }
        text = ""
    }
}

// MARK: - Дата

struct DateSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SpendStore.self) private var store
    @Binding var date: Date

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s16) {
                    HStack(spacing: DS.s10) {
                        quick(String(localized: "Сегодня"), 0)
                        quick(String(localized: "Вчера"), -1)
                        quick(String(localized: "Позавчера"), -2)
                    }
                    MonthCalendar(date: $date, marked: markedDays)
                        .padding(DS.s16)
                        .card(padding: 0, radius: DS.rCard)
                    HStack {
                        Label(String(localized: "Время"), systemImage: "clock").font(.body.weight(.semibold))
                        Spacer()
                        DatePicker(String(localized: "Время"), selection: $date, displayedComponents: [.hourAndMinute])
                            .labelsHidden()
                    }
                    .padding(.horizontal, DS.s16).frame(minHeight: 56)
                    .card(padding: 0, radius: DS.rXL)
                }
                .padding(DS.s20)
            }
            .backdrop(Palette.amber)
            .navigationTitle(String(localized: "Дата"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() }.bold() } }
        }
        .presentationBackground { ZStack { Palette.bg; SheetGlow(tint: Palette.amber) } }
    }

    /// Дни, в которые уже есть операции: под числом точка.
    private var markedDays: Set<Date> {
        let cal = Cal.current
        return Set(store.data.txns.suffix(2000).map { cal.startOfDay(for: $0.date) })
    }

    private func quick(_ title: String, _ offset: Int) -> some View {
        let cal = Cal.current
        let target = cal.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let active = cal.isDate(date, inSameDayAs: target)
        return Button {
            let time = cal.dateComponents([.hour, .minute], from: date)
            withAnimation(.snappy) { date = cal.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: target) ?? target }
        } label: {
            Chip(title: title, active: active)
        }
        .buttonStyle(.plain)
    }
}

/// Свой календарь месяца: листается свайпом и стрелками, выбранный день — чернильный круг со свечением,
/// сегодня — кольцо, дни с операциями отмечены точкой. Время выбранного дня сохраняется.
struct MonthCalendar: View {
    @Binding var date: Date
    var marked: Set<Date> = []
    var maxDate: Date = Date().addingTimeInterval(365 * 86_400)
    @State private var month: Date = Date()
    @State private var forward = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var cal: Calendar { Cal.current }
    private let cols = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    var body: some View {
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
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 24).onEnded { v in
            if v.translation.width < -40 { shift(1) } else if v.translation.width > 40 { shift(-1) }
        })
        .onAppear { month = startOfMonth(date) }
        .onChange(of: date) { _, d in
            let m = startOfMonth(d)
            if m != month { forward = m > month; withAnimation(.snappy(duration: 0.3)) { month = m } }
        }
        .sensoryFeedback(.selection, trigger: cal.startOfDay(for: date))
    }

    private func arrow(_ symbol: String, _ step: Int) -> some View {
        Button { shift(step) } label: {
            Image(systemName: symbol).font(.system(.subheadline, weight: .bold)).foregroundStyle(Palette.ink)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Palette.ink.opacity(0.08)))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(step < 0 ? String(localized: "Назад") : String(localized: "Дальше")))
    }

    private func day(_ d: Date) -> some View {
        let selected = cal.isDate(d, inSameDayAs: date)
        let today = cal.isDateInToday(d)
        let disabled = d > maxDate
        let weekend = cal.isDateInWeekend(d)
        return Button {
            let t = cal.dateComponents([.hour, .minute], from: date)
            withAnimation(.spring(duration: 0.32, bounce: 0.35)) {
                date = cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: 0, of: d) ?? d
            }
        } label: {
            ZStack {
                if selected {
                    Circle().fill(Palette.ink)
                        .shadow(color: Palette.amber.opacity(0.45), radius: 10)
                        .transition(.scale(scale: 0.4).combined(with: .opacity))
                } else if today {
                    Circle().strokeBorder(Palette.amber, lineWidth: 2)
                }
                VStack(spacing: 2) {
                    Text(verbatim: "\(cal.component(.day, from: d))")
                        .font(.system(.body, design: .rounded).weight(selected || today ? .bold : .medium)).monospacedDigit()
                        .foregroundStyle(selected ? Palette.onInk : disabled ? Palette.faint : weekend ? Palette.muted : Palette.ink)
                    Circle().fill(selected ? Palette.onInk : Palette.amber)
                        .frame(width: 4, height: 4)
                        .opacity(marked.contains(cal.startOfDay(for: d)) ? 1 : 0)
                }
            }
            .frame(width: 44, height: 44)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(KeyStyle())
        .disabled(disabled)
        .accessibilityLabel(Text(DayFormat.dayMonth(d)))
        .accessibilityAddTraits(selected ? .isSelected : [])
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
