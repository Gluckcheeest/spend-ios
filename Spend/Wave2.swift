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
    @State private var equal = true

    private var mine: Double { max(0, total - people.reduce(0) { $0 + $1.amount }) }

    var body: some View {
        let recent = Array(store.data.debts.map(\.person).uniqued().prefix(6))
        NavigationStack {
            SpendForm {
                Section {
                    VStack(spacing: DS.s4) {
                        BigAmount(value: total, currency: currency, size: 40)
                        Text(String(localized: "Ваша доля: \(Money.format(mine, currency))")).font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    if total <= 0 {
                        Label(String(localized: "Введите сумму перед разделением"), systemImage: "exclamationmark.circle").foregroundStyle(Palette.coral)
                    }
                    Toggle(String(localized: "Поровну"), isOn: $equal).onChange(of: equal) { _, _ in rebalance() }
                    if !people.isEmpty {
                        Picker(String(localized: "Кто платил"), selection: $payer) {
                            Text(String(localized: "Я")).tag(String?.none)
                            ForEach(people.map(\.name).uniqued(), id: \.self) { n in Text(n).tag(String?.some(n)) }
                        }
                    }
                    if payer == nil {
                    Segments(selection: $onlyMine, items: [(false, String(localized: "Весь счёт · \(Money.format(total, currency))")), (true, String(localized: "Твоя доля · \(Money.format(mine, currency))"))])
                    }
                } footer: {
                    Text(payer != nil ? String(localized: "Запишется только ваша доля, без списания со счёта: деньги уйдут, когда вернёте долг.") : onlyMine ? String(localized: "В статистику попадёт только ваша доля; баланс счёта уменьшится на весь счёт.") : String(localized: "В статистику попадёт весь счёт."))
                }
                Section {
                    ForEach($people) { $p in
                        HStack {
                            Text(String(p.name.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                                .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.violet))
                            Text(p.name)
                            Spacer()
                            if equal {
                                Text(Money.format(p.amount, currency)).foregroundStyle(Palette.muted)
                            } else {
                                AmountField(placeholder: "0", value: Binding(get: { p.amount }, set: { p.amount = $0 ?? 0 }), currency: currency)
                                    .frame(width: 110)
                            }
                        }
                    }
                    .onDelete { people.remove(atOffsets: $0); if let p = payer, !people.contains(where: { $0.name == p }) { payer = nil }; rebalance() }
                    HStack {
                        TextField(String(localized: "Имя, например Миша"), text: $newName).onSubmit(add)
                        Button(action: add) { Image(systemName: "plus.circle.fill").font(.title2) }.disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if !recent.isEmpty {
                        ScrollView(.horizontal) {
                            HStack { ForEach(recent, id: \.self) { n in Button { newName = n; add() } label: { Chip(title: n, symbol: "person") }.buttonStyle(.plain) } }
                        }
                        .scrollIndicators(.hidden)
                    }
                } header: { Text(String(localized: "С кем делите")) } footer: {
                    Text(payer != nil ? String(localized: "В «Долги» попадёт только ваша доля — тому, кто платил.") : String(localized: "Доля каждого запишется в «Долги» как причитающаяся вам."))
                }
                if people.contains(where: { $0.amount > 0 }) {
                    Section(String(localized: "Что получится")) {
                        if let payer {
                            HStack {
                                Text(String(localized: "Вы будете должны: \(payer)"))
                                Spacer()
                                Text(Money.format(mine, currency)).monospacedDigit().foregroundStyle(Palette.coral)
                            }
                            .font(.subheadline)
                        }
                        ForEach(payer == nil ? people.filter { $0.amount > 0 } : []) { p in
                            HStack {
                                Text(String(localized: "\(p.name) будет должен вам"))
                                Spacer()
                                Text(Money.format(p.amount, currency)).monospacedDigit().foregroundStyle(Palette.income)
                            }
                            .font(.subheadline)
                        }
                        HStack {
                            Text(String(localized: "Ваша трата")).fontWeight(.semibold)
                            Spacer()
                            Text(Money.format(mine, currency)).monospacedDigit().fontWeight(.semibold)
                        }
                        .font(.subheadline)
                    }
                }
            }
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
        }
    }

    private func add() {
        let n = newName.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        people.append(SplitShare(name: n, amount: 0))
        newName = ""
        rebalance()
    }

    private func rebalance() {
        guard equal, !people.isEmpty, total > 0 else { return }
        let each = (total / Double(people.count + 1) * 100).rounded() / 100
        for i in people.indices { people[i].amount = each }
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
        List {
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
            .listRowBackground(Palette.card)
            Section {
                ForEach([("scan", "Скан", "doc.viewfinder"), ("voice", "Голос", "mic.fill"), ("phrase", "Фразой", "text.bubble.fill"), ("templates", "Шаблоны", "bookmark.fill")], id: \.0) { b in
                    Toggle(isOn: Binding(get: { s.entryBottom.contains(b.0) }, set: { on in
                        store.updateSettings { st in st.entryBottom.removeAll { $0 == b.0 }; if on { st.entryBottom.append(b.0) } }
                    })) { Label(String(localized: String.LocalizationValue(b.1)), systemImage: b.2) }
                }
            } header: { Text(String(localized: "Кнопки под клавиатурой")) }
            .listRowBackground(Palette.card)
            Section {
                Toggle(String(localized: "Быстрое добавление"), isOn: Binding(get: { s.quickAdd }, set: { v in store.updateSettings { $0.quickAdd = v } }))
                Toggle(String(localized: "Квадратные клавиши"), isOn: Binding(get: { s.squareKeys }, set: { v in store.updateSettings { $0.squareKeys = v } }))
            } footer: {
                Text(String(localized: "Быстрое добавление записывает кнопкой, без смахивания."))
            }
            .listRowBackground(Palette.card)
            Section {
                Button(String(localized: "Сбросить по умолчанию")) {
                    store.updateSettings { st in st.entryChipOrder = []; st.entryHidden = []; st.entryBottom = ["scan", "voice", "phrase", "templates"]; st.quickAdd = false; st.squareKeys = false }
                    order = EntryChips.all
                }
            }
            .listRowBackground(Palette.card)
        }
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .navigationTitle(String(localized: "Ввод операции"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { order = EntryChips.ordered(store.settings) }
    }
}
