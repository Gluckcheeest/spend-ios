import SwiftUI
import CoreLocation

// MARK: - Фото чека к операции

enum ReceiptPhotos {
    static var dir: URL? {
        guard let c = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroup) else { return nil }
        let d = c.appendingPathComponent("receipts", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func save(_ img: UIImage) -> String? {
        let name = UUID().uuidString + ".jpg"
        guard let url = dir?.appendingPathComponent(name), let data = img.normalized(maxSide: 1600).jpegData(compressionQuality: 0.75) else { return nil }
        try? data.write(to: url)
        return name
    }
    static func image(_ name: String?) -> UIImage? {
        guard let name, let url = dir?.appendingPathComponent(name) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

// MARK: - Разделить счёт

struct SplitShare: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var amount: Double
}

struct SplitSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let total: Double
    let currency: String
    @Binding var shares: [SplitShare]
    @Binding var onlyMine: Bool
    /// Кто оплатил счёт: nil — я сам.
    @Binding var payer: String?
    @State private var people: [SplitShare] = []
    @State private var newName = ""
    /// 0 — поровну, 1 — долями (1×, 2×…), 2 — своими суммами.
    @State private var mode = 0
    @State private var weights: [UUID: Int] = [:]
    @State private var myWeight = 1
    @FocusState private var naming: Bool

    private var mine: Double { max(0, total - people.reduce(0) { $0 + $1.amount }) }
    private var me: String { String(localized: "Я") }

    /// Цвет участника — по его месту в списке: два «М» не сольются в один цвет.
    private func color(_ p: SplitShare) -> Color {
        let i = people.firstIndex { $0.id == p.id } ?? 0
        return Color(hex: Palette.swatches[(i * 3 + 1) % Palette.swatches.count])
    }

    var body: some View {
        let recent = Array(store.data.debts.map(\.person).uniqued().filter { n in !people.contains { $0.name == n } }.prefix(6))
        NavigationStack {
            ScrollView {
                VStack(spacing: DS.s14) {
                    hero
                    if total <= 0 {
                        Label(String(localized: "Введите сумму перед разделением"), systemImage: "exclamationmark.circle")
                            .font(.subheadline).foregroundStyle(Palette.coral).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Segments(selection: $mode, items: [(0, String(localized: "Поровну")), (1, String(localized: "Долями")), (2, String(localized: "Суммами"))])
                        .onChange(of: mode) { _, _ in withAnimation(.snappy) { rebalance() } }

                    VStack(spacing: 0) {
                        meRow
                        ForEach($people) { $p in
                            Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 58)
                            personRow($p)
                        }
                        Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 58)
                        addRow
                    }
                    .card(padding: DS.s4, radius: DS.rCard)

                    if !recent.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: DS.s8) {
                                ForEach(recent, id: \.self) { n in
                                    Button { newName = n; add() } label: { Chip(title: n, symbol: "plus") }.buttonStyle(PressStyle())
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }

                    if !people.isEmpty { payerCard }
                    if people.contains(where: { $0.amount > 0 }) { resultCard }
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .scrollDismissesKeyboard(.interactively)
            .backdrop(Palette.cyan)
            .navigationTitle(String(localized: "Разделить счёт"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) {
                    if let p = payer, !people.contains(where: { $0.name == p }) { payer = nil }
                    shares = people; dismiss()
                }.bold() }
            }
            .onAppear { people = shares }
            .haptic(.selection, trigger: mode)
            .haptic(.selection, trigger: weights.values.reduce(myWeight, +))
        }
    }

    // MARK: Части экрана

    /// Сумма счёта и полоса: кто какую часть несёт.
    private var hero: some View {
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(String(localized: "Всего"))
                    BigAmount(value: total, currency: currency, size: 40)
                }
                Spacer(minLength: DS.s8)
                AvatarStack(names: [me] + people.map(\.name), size: 34, limit: 5, colors: [Color(hex: 0x48484A)] + people.map { color($0) })
            }
            GeometryReader { geo in
                let parts: [(Color, Double)] = [(Palette.ink, mine)] + people.map { (color($0), $0.amount) }
                let sum = max(parts.reduce(0) { $0 + $1.1 }, 0.01)
                HStack(spacing: 3) {
                    ForEach(Array(parts.enumerated()), id: \.offset) { i, part in
                        Capsule().fill(part.0)
                            .frame(width: max(4, (geo.size.width - CGFloat(parts.count - 1) * 3) * part.1 / sum))
                    }
                }
            }
            .frame(height: 10)
            .animation(.spring(duration: 0.4, bounce: 0.15), value: people)
            .accessibilityHidden(true)
            HStack {
                Text(String(localized: "Ваша доля")).font(.subheadline).foregroundStyle(Palette.muted)
                Spacer()
                Text(Money.format(mine, currency)).font(.system(.headline, design: .rounded)).monospacedDigit().contentTransition(.numericText())
            }
        }
        .card(padding: DS.s16, radius: DS.rCard, tint: Palette.violet)
    }

    private func avatar(_ name: String, tint: Color = Palette.ink, mine: Bool = false) -> some View {
        Text(String(name.trimmingCharacters(in: .whitespaces).prefix(1)).uppercased())
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(mine ? Palette.onInk : .white)
            .frame(width: 38, height: 38)
            .background(Circle().fill(tint))
            .accessibilityHidden(true)
    }

    private func stepper(_ value: Int, minus: @escaping () -> Void, plus: @escaping () -> Void) -> some View {
        HStack(spacing: 0) {
            Button(action: minus) { Image(systemName: "minus").font(.footnote.weight(.bold)).frame(width: 34, height: 34) }
                .disabled(value <= 1).accessibilityLabel(Text(String(localized: "Меньше")))
            Text("\(value)×").font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit().frame(minWidth: 28)
                .contentTransition(.numericText())
            Button(action: plus) { Image(systemName: "plus").font(.footnote.weight(.bold)).frame(width: 34, height: 34) }
                .disabled(value >= 9).accessibilityLabel(Text(String(localized: "Больше")))
        }
        .foregroundStyle(Palette.ink)
        .background(Capsule().fill(Palette.ink.opacity(0.07)))
        .buttonStyle(PressStyle())
    }

    private var meRow: some View {
        HStack(spacing: DS.s12) {
            avatar(me, mine: true)
            VStack(alignment: .leading, spacing: 1) {
                Text(String(localized: "Вы")).font(.subheadline.weight(.semibold))
                Text(Money.format(mine, currency)).font(.footnote).monospacedDigit().foregroundStyle(Palette.muted).contentTransition(.numericText())
            }
            Spacer(minLength: DS.s8)
            if mode == 1 {
                stepper(myWeight, minus: { myWeight -= 1; change() }, plus: { myWeight += 1; change() })
            }
        }
        .padding(DS.s12)
    }

    private func personRow(_ p: Binding<SplitShare>) -> some View {
        let v = p.wrappedValue
        return VStack(spacing: DS.s8) {
            HStack(spacing: DS.s12) {
                avatar(v.name, tint: color(v))
                VStack(alignment: .leading, spacing: 1) {
                    Text(v.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Text(Money.format(v.amount, currency)).font(.footnote).monospacedDigit().foregroundStyle(Palette.muted).contentTransition(.numericText())
                }
                Spacer(minLength: DS.s8)
                if mode == 1 {
                    let w = weights[v.id] ?? 1
                    stepper(w, minus: { weights[v.id] = w - 1; change() }, plus: { weights[v.id] = w + 1; change() })
                } else if mode == 2 {
                    AmountField(placeholder: "0", value: Binding(get: { v.amount }, set: { p.wrappedValue.amount = min($0 ?? 0, total) }), currency: currency)
                        .frame(width: 104)
                }
                Button { remove(v) } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                        .frame(width: 30, height: 30).background(Circle().fill(Palette.ink.opacity(0.07)))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(Text(String(localized: "Убрать \(v.name)")))
            }
            if mode == 2, total > 0 {
                // Ползунок не даёт забрать больше, чем осталось от счёта.
                let room = max(0, total - people.filter { $0.id != v.id }.reduce(0) { $0 + $1.amount })
                Slider(value: Binding(get: { min(v.amount, total) }, set: { p.wrappedValue.amount = (min($0, room) * 100).rounded() / 100 }), in: 0...total)
                    .tint(color(v))
                    .padding(.leading, 50)
                    .accessibilityLabel(Text(v.name))
            }
        }
        .padding(DS.s12)
    }

    private var addRow: some View {
        HStack(spacing: DS.s12) {
            Image(systemName: "person.fill.badge.plus").font(.subheadline).foregroundStyle(Palette.muted)
                .frame(width: 38, height: 38).background(Circle().strokeBorder(Palette.ink.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                .accessibilityHidden(true)
            TextField(String(localized: "Имя, например Миша"), text: $newName).focused($naming).submitLabel(.done).onSubmit(add)
            if !newName.trimmingCharacters(in: .whitespaces).isEmpty {
                Button(action: add) {
                    Image(systemName: "arrow.up").font(.footnote.weight(.bold)).foregroundStyle(Palette.onInk)
                        .frame(width: 30, height: 30).background(Circle().fill(Palette.ink))
                }
                .buttonStyle(PressStyle()).transition(.scale.combined(with: .opacity))
                .accessibilityLabel(Text(String(localized: "Добавить")))
            }
        }
        .padding(DS.s12)
        .animation(.snappy, value: newName.isEmpty)
    }

    private var payerCard: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Eyebrow(String(localized: "Кто платил"))
            ScrollView(.horizontal) {
                HStack(spacing: DS.s8) {
                    payerChip(nil, me)
                    ForEach(people.map(\.name).uniqued(), id: \.self) { n in payerChip(n, n) }
                }
            }
            .scrollIndicators(.hidden)
            if payer == nil {
                Segments(selection: $onlyMine, items: [(false, String(localized: "Весь счёт · \(Money.format(total, currency))")), (true, String(localized: "Твоя доля · \(Money.format(mine, currency))"))])
            }
            Text(payer != nil ? String(localized: "Запишется только ваша доля, без списания со счёта: деньги уйдут, когда вернёте долг.")
                 : String(localized: "Что записать в траты: всё, что вы заплатили, или только свою часть."))
                .font(.footnote).foregroundStyle(Palette.muted)
        }
        .card(padding: DS.s16, radius: DS.rCard)
    }

    private func payerChip(_ value: String?, _ title: String) -> some View {
        let on = payer == value
        return Button { withAnimation(.snappy) { payer = value } } label: {
            Text(title).font(.system(.subheadline, design: .rounded).weight(.semibold)).lineLimit(1)
                .foregroundStyle(on ? Palette.onInk : Palette.ink)
                .padding(.horizontal, DS.s14).frame(minHeight: 38)
                .background(Capsule().fill(on ? Palette.ink : Palette.ink.opacity(0.07)))
        }
        .buttonStyle(PressStyle())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Eyebrow(String(localized: "Что получится"))
            if let payer {
                resultLine(String(localized: "Вы будете должны: \(payer)"), mine, Palette.coral)
            }
            ForEach(payer == nil ? people.filter { $0.amount > 0 } : []) { p in
                resultLine(String(localized: "\(p.name) будет должен вам"), p.amount, Palette.income)
            }
            Divider().overlay(Palette.ink.opacity(0.06))
            HStack {
                Text(String(localized: "Ваша трата")).font(.subheadline.weight(.semibold))
                Spacer()
                Text(Money.format(mine, currency)).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
            }
            Text(payer != nil ? String(localized: "В «Долги» попадёт только ваша доля — тому, кто платил.") : String(localized: "Доля каждого попадёт в «Долги» — Embera напомнит, кто не вернул."))
                .font(.footnote).foregroundStyle(Palette.muted)
        }
        .card(padding: DS.s16, radius: DS.rCard, tint: payer == nil ? Palette.income : Palette.coral)
    }

    private func resultLine(_ title: String, _ amount: Double, _ tint: Color) -> some View {
        HStack {
            Text(title).font(.subheadline)
            Spacer(minLength: DS.s8)
            Text(Money.format(amount, currency)).font(.subheadline).monospacedDigit().foregroundStyle(tint)
        }
    }

    // MARK: Логика

    private func change() { withAnimation(.snappy) { rebalance() } }

    private func add() {
        let n = newName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        withAnimation(.snappy) {
            people.append(SplitShare(name: n, amount: 0))
            newName = ""
            rebalance()
        }
    }

    private func remove(_ p: SplitShare) {
        withAnimation(.snappy) {
            people.removeAll { $0.id == p.id }
            weights[p.id] = nil
            if let name = payer, !people.contains(where: { $0.name == name }) { payer = nil }
            rebalance()
        }
    }

    private func rebalance() {
        guard mode != 2, !people.isEmpty, total > 0 else { return }
        let units = Double(people.reduce(mode == 1 ? myWeight : 1) { $0 + (mode == 1 ? (weights[$1.id] ?? 1) : 1) })
        for i in people.indices {
            let w = Double(mode == 1 ? (weights[people[i].id] ?? 1) : 1)
            people[i].amount = (total * w / units * 100).rounded() / 100
        }
    }
}

// MARK: - Текущее место для «Где»

@MainActor
final class PlaceFinder: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    @Published var busy = false
    var onPlace: ((String) -> Void)?

    override init() { super.init(); manager.delegate = self; manager.desiredAccuracy = kCLLocationAccuracyHundredMeters }

    func find(_ done: @escaping (String) -> Void) {
        onPlace = done
        busy = true
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() } else { manager.requestLocation() }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ m: CLLocationManager) {
        Task { @MainActor in
            if [.authorizedWhenInUse, .authorizedAlways].contains(m.authorizationStatus), self.busy { m.requestLocation() }
            else if m.authorizationStatus == .denied { self.busy = false }
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            let marks = try? await CLGeocoder().reverseGeocodeLocation(loc)
            let p = marks?.first
            let name = p?.areasOfInterest?.first ?? p?.name ?? p?.thoroughfare ?? p?.locality ?? ""
            self.busy = false
            if !name.isEmpty { self.onPlace?(name) }
        }
    }
    nonisolated func locationManager(_ m: CLLocationManager, didFailWithError error: Error) { Task { @MainActor in self.busy = false } }
}

// MARK: - Настройка ввода

enum EntryChips {
    static let all = ["note", "tags", "date", "family", "trip", "repeat", "photo", "split", "exclude"]
    static func ordered(_ s: AppSettings) -> [String] {
        var list = s.entryChipOrder.filter(all.contains)
        for c in all where !list.contains(c) { list.append(c) }
        return list
    }
    static func title(_ id: String) -> String {
        switch id {
        case "note": return String(localized: "Заметка и место")
        case "tags": return String(localized: "Теги")
        case "date": return String(localized: "Дата")
        case "family": return String(localized: "В семью")
        case "trip": return String(localized: "Поездка")
        case "repeat": return String(localized: "Повтор")
        case "photo": return String(localized: "Фото")
        case "split": return String(localized: "Разделить")
        default: return String(localized: "Исключить")
        }
    }
    static func symbol(_ id: String) -> String {
        ["note": "text.alignleft", "tags": "tag", "date": "calendar", "family": "person.2", "trip": "airplane",
         "repeat": "repeat", "photo": "photo", "split": "person.2.wave.2", "exclude": "minus.circle"][id] ?? "circle"
    }
    static let hideable: Set<String> = ["tags", "repeat", "photo", "split", "exclude"]
}

struct EntrySettingsView: View {
    @Environment(SpendStore.self) private var store
    @State private var order: [String] = []

    var body: some View {
        let s = store.settings
        GlassList {
            ListIntro(symbol: "keyboard.fill", title: String(localized: "Ввод под вашу руку"), text: String(localized: "Оставьте в ленте ввода только то, чем пользуетесь, и расставьте по порядку."), tint: Palette.amber)
            Section {
                ForEach(order, id: \.self) { c in
                    HStack {
                        Label(EntryChips.title(c), systemImage: EntryChips.symbol(c))
                        Spacer()
                        if EntryChips.hideable.contains(c) {
                            Toggle("", isOn: Binding(get: { !s.entryHidden.contains(c) }, set: { on in
                                store.updateSettings { st in st.entryHidden.removeAll { $0 == c }; if !on { st.entryHidden.append(c) } }
                            })).labelsHidden().fixedSize()
                        }
                    }
                }
                .onMove { from, to in
                    order.move(fromOffsets: from, toOffset: to)
                    let o = order
                    store.updateSettings { $0.entryChipOrder = o }
                }
            } header: { Text(String(localized: "Чипы над клавиатурой")) } footer: {
                Text(String(localized: "Перетащите, чтобы поменять порядок. Тип и валюта всегда первые."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                ForEach([("scan", "Скан", "doc.viewfinder"), ("voice", "Голос", "mic.fill"), ("phrase", "Фразой", "text.bubble.fill"), ("templates", "Шаблоны", "bookmark.fill")], id: \.0) { b in
                    Toggle(isOn: Binding(get: { s.entryBottom.contains(b.0) }, set: { on in
                        store.updateSettings { st in st.entryBottom.removeAll { $0 == b.0 }; if on { st.entryBottom.append(b.0) } }
                    })) { Label(String(localized: String.LocalizationValue(b.1)), systemImage: b.2) }
                }
            } header: { Text(String(localized: "Кнопки под клавиатурой")) }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Toggle(String(localized: "Быстрое добавление"), isOn: Binding(get: { s.quickAdd }, set: { v in store.updateSettings { $0.quickAdd = v } }))
                Toggle(String(localized: "Квадратные клавиши"), isOn: Binding(get: { s.squareKeys }, set: { v in store.updateSettings { $0.squareKeys = v } }))
            } footer: {
                Text(String(localized: "Быстрое добавление записывает кнопкой, без смахивания."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Button(String(localized: "Сбросить по умолчанию")) {
                    store.updateSettings { st in st.entryChipOrder = []; st.entryHidden = []; st.entryBottom = ["scan", "voice", "phrase", "templates"]; st.quickAdd = false; st.squareKeys = false }
                    order = EntryChips.all
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .themedList(Palette.indigo)
        .navigationTitle(String(localized: "Ввод операции"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { order = EntryChips.ordered(store.settings) }
    }
}
