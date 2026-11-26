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
    @State private var people: [SplitShare] = []
    @State private var newName = ""
    @State private var equal = true

    private var mine: Double { max(0, total - people.reduce(0) { $0 + $1.amount }) }

    var body: some View {
        let recent = Array(store.data.debts.map(\.person).uniqued().prefix(6))
        NavigationStack {
            SpendForm {
                Section {
                    VStack(spacing: 4) {
                        Text(Money.format(total, currency)).font(.system(size: 40, weight: .bold, design: .rounded))
                        Text(String(localized: "Ваша доля: \(Money.format(mine, currency))")).font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    if total <= 0 {
                        Label(String(localized: "Введите сумму перед разделением"), systemImage: "exclamationmark.circle").foregroundStyle(Palette.coral)
                    }
                    Toggle(String(localized: "Поровну"), isOn: $equal).onChange(of: equal) { _, _ in rebalance() }
                }
                Section {
                    ForEach($people) { $p in
                        HStack {
                            Text(String(p.name.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                                .frame(width: 30, height: 30).background(Circle().fill(Palette.violet))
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
                    .onDelete { people.remove(atOffsets: $0); rebalance() }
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
                    Text(String(localized: "Доля каждого запишется в «Долги» как причитающаяся вам."))
                }
            }
            .navigationTitle(String(localized: "Разделить счёт"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { shares = people; dismiss() }.bold() }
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

struct EntrySettingsView: View {
    @Environment(SpendStore.self) private var store
    private let chips: [(String, String, String)] = [
        ("tags", "Теги", "tag"), ("repeat", "Повтор", "repeat"), ("photo", "Фото", "photo"),
        ("split", "Разделить", "person.2.wave.2"), ("exclude", "Исключить", "minus.circle"),
    ]

    var body: some View {
        let s = store.settings
        List {
            Section {
                ForEach(chips, id: \.0) { c in
                    Toggle(isOn: Binding(get: { !s.entryHidden.contains(c.0) }, set: { on in
                        store.updateSettings { st in st.entryHidden.removeAll { $0 == c.0 }; if !on { st.entryHidden.append(c.0) } }
                    })) { Label(String(localized: String.LocalizationValue(c.1)), systemImage: c.2) }
                }
            } header: { Text(String(localized: "Чипы над клавиатурой")) } footer: {
                Text(String(localized: "Тип, валюта, заметка и дата видны всегда."))
            }
            .listRowBackground(Palette.card)
            Section {
                Toggle(String(localized: "Быстрое добавление"), isOn: Binding(get: { s.quickAdd }, set: { v in store.updateSettings { $0.quickAdd = v } }))
                Toggle(String(localized: "Квадратные клавиши"), isOn: Binding(get: { s.squareKeys }, set: { v in store.updateSettings { $0.squareKeys = v } }))
            } footer: {
                Text(String(localized: "Быстрое добавление записывает кнопкой, без смахивания."))
            }
            .listRowBackground(Palette.card)
        }
        .scrollContentBackground(.hidden)
        .navigationTitle(String(localized: "Ввод операции"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
