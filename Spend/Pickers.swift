import SwiftUI

// MARK: - Выбор категории (два уровня)

struct CategoryPickerSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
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
                        ForEach(d.topCategories(kind)) { top in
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
        .sheet(item: $editing) { c in
            CategoryEditor(category: c, isNew: true) { saved in pick(saved.id) }
                .environment(store)
        }
    }

    private func pick(_ id: String?) {
        selection = id
        dismiss()
    }

    private func cell(_ c: SpendCategory, title: String, selected: Bool, more: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: DS.s8) {
                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconXL)
                    .overlay(Circle().strokeBorder(selected ? Color(hex: c.colorHex) : .clear, lineWidth: 2.5))
                    .overlay(alignment: .topTrailing) {
                        if more {
                            Image(systemName: "ellipsis.circle.fill").font(.system(.subheadline)).foregroundStyle(Palette.muted)
                                .background(Circle().fill(Palette.bg))
                        }
                    }
                Text(title).font(.caption.weight(.medium)).lineLimit(2).multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.9))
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
                    .background(Circle().strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5])).foregroundStyle(Palette.faint))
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
    @Binding var date: Date

    var body: some View {
        NavigationStack {
            VStack(spacing: DS.s16) {
                HStack(spacing: DS.s10) {
                    quick(String(localized: "Сегодня"), 0)
                    quick(String(localized: "Вчера"), -1)
                    quick(String(localized: "Позавчера"), -2)
                }
                DatePicker(String(localized: "Дата"), selection: $date, in: ...Date().addingTimeInterval(365 * 86_400), displayedComponents: [.date])
                    .datePickerStyle(.graphical)
                    .tint(Palette.accent)
                DatePicker(String(localized: "Время"), selection: $date, displayedComponents: [.hourAndMinute])
                    .padding(.horizontal, DS.s4)
                Spacer()
            }
            .padding(DS.s20)
            .navigationTitle(String(localized: "Дата"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() }.bold() } }
        }
    }

    private func quick(_ title: String, _ offset: Int) -> some View {
        let cal = Cal.current
        let target = cal.date(byAdding: .day, value: offset, to: Date()) ?? Date()
        let active = cal.isDate(date, inSameDayAs: target)
        return Button {
            let time = cal.dateComponents([.hour, .minute], from: date)
            date = cal.date(bySettingHour: time.hour ?? 12, minute: time.minute ?? 0, second: 0, of: target) ?? target
        } label: {
            Chip(title: title, active: active)
        }
        .buttonStyle(.plain)
    }
}
