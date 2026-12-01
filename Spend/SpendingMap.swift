import SwiftUI
import MapKit

// MARK: - Данные: траты, собранные по местам

struct SpendPlace: Identifiable, Hashable {
    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
    let total: Double
    let count: Int
    let color: UInt32
    let txnIDs: [UUID]

    static func == (a: SpendPlace, b: SpendPlace) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

extension AppData {
    /// Траты с местом, сгруппированные в точки ≈ 150 м. Имя — самый частый магазин в точке.
    func spendPlaces(in interval: DateInterval) -> [SpendPlace] {
        let list = txns.filter { $0.kind == .expense && $0.latitude != nil && $0.longitude != nil && interval.contains($0.date) }
        let groups = Dictionary(grouping: list) { t in
            "\(((t.latitude ?? 0) * 700).rounded()),\(((t.longitude ?? 0) * 700).rounded())"
        }
        return groups.map { key, ts in
            let lat = ts.compactMap(\.latitude).reduce(0, +) / Double(ts.count)
            let lon = ts.compactMap(\.longitude).reduce(0, +) / Double(ts.count)
            let names = Dictionary(grouping: ts.map { $0.merchant.isEmpty ? title(of: $0) : $0.merchant }, by: { $0 })
            let name = names.max { $0.value.count < $1.value.count }?.key ?? ""
            let cats = Dictionary(grouping: ts, by: { $0.categoryID ?? "" })
            let topCat = cats.max { $0.value.count < $1.value.count }?.key
            return SpendPlace(id: key, name: name, coordinate: .init(latitude: lat, longitude: lon),
                              total: ts.reduce(0) { $0 + baseAmount($1) }, count: ts.count,
                              color: category(topCat)?.colorHex ?? 0x6B7280, txnIDs: ts.map(\.id))
        }
        .sorted { $0.total > $1.total }
    }
}

// MARK: - Экран

struct SpendingMapView: View {
    @Environment(SpendStore.self) private var store
    @State private var period = 0
    @State private var position: MapCameraPosition = .automatic
    @State private var selected: SpendPlace?
    @State private var expanded = false

    private var interval: DateInterval {
        let cal = Cal.current
        switch period {
        case 1:
            let m = Period.month.interval(containing: cal.date(byAdding: .month, value: -1, to: Date()) ?? Date())
            return m
        case 2: return DateInterval(start: cal.date(byAdding: .month, value: -3, to: Date()) ?? Date(), end: Date())
        case 3: return Period.year.interval(containing: Date())
        default: return DateInterval(start: cal.date(byAdding: .day, value: -30, to: Date()) ?? Date(), end: Date())
        }
    }

    var body: some View {
        let d = store.data
        let places = d.spendPlaces(in: interval)
        let maxTotal = places.first?.total ?? 1
        ZStack(alignment: .bottom) {
            Map(position: $position, selection: Binding(get: { selected?.id }, set: { id in selected = places.first { $0.id == id } })) {
                ForEach(places) { p in
                    Annotation(p.name, coordinate: p.coordinate, anchor: .center) {
                        bubble(p, maxTotal: maxTotal, base: d.base)
                    }
                    .tag(p.id)
                    .annotationTitles(.hidden)
                }
                UserAnnotation()
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .mapControls { MapCompass(); MapUserLocationButton() }
            .ignoresSafeArea(edges: .bottom)

            if places.isEmpty { emptyCard(d) } else { listCard(places, d) }
        }
        .safeAreaInset(edge: .top) {
            Picker(String(localized: "Период"), selection: $period.animation(.snappy)) {
                Text(String(localized: "30 дней")).tag(0)
                Text(String(localized: "Прошлый")).tag(1)
                Text(String(localized: "3 месяца")).tag(2)
                Text(String(localized: "Год")).tag(3)
            }
            .pickerStyle(.segmented)
            .padding(DS.s8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
            .padding(.horizontal, DS.s16)
        }
        .navigationTitle(String(localized: "Карта трат"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: period) { _, _ in selected = nil; withAnimation { position = .automatic } }
        .onChange(of: selected) { _, p in
            guard let p else { return }
            withAnimation(.snappy) { position = .region(MKCoordinateRegion(center: p.coordinate, latitudinalMeters: 900, longitudinalMeters: 900)) }
        }
    }

    /// Пузырь с суммой: крупнее там, где потрачено больше; цвет — главная категория места.
    private func bubble(_ p: SpendPlace, maxTotal: Double, base: String) -> some View {
        let k = 0.6 + 0.6 * sqrt(p.total / max(maxTotal, 0.01))
        let on = selected?.id == p.id
        return Text(Money.short(p.total, base))
            .font(.system(size: 13 * k, weight: .bold, design: .rounded)).monospacedDigit()
            .foregroundStyle(.white)
            .padding(.horizontal, 10 * k).padding(.vertical, 6 * k)
            .background(Capsule().fill(Color(hex: p.color).mix(with: .black, by: 0.25)))
            .overlay(Capsule().strokeBorder(.white.opacity(on ? 0.9 : 0.35), lineWidth: on ? 2.5 : 1))
            .shadow(color: .black.opacity(0.3), radius: 6, y: 3)
            .scaleEffect(on ? 1.15 : 1)
            .animation(.snappy, value: on)
            .moneyPrivacy(store.hide)
            .accessibilityLabel(Text("\(p.name), \(Money.format(p.total, base))"))
    }

    private func listCard(_ places: [SpendPlace], _ d: AppData) -> some View {
        let total = places.reduce(0) { $0 + $1.total }
        let shown = expanded ? Array(places.prefix(12)) : Array(places.prefix(3))
        return VStack(alignment: .leading, spacing: DS.s10) {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Где ушли деньги")).font(.headline).foregroundStyle(Palette.ink)
                        Text(String(localized: "Мест: \(places.count) · \(Money.format(total, d.base))")).font(.subheadline).foregroundStyle(Palette.muted)
                            .moneyPrivacy(store.hide)
                    }
                    Spacer()
                    Image(systemName: expanded ? "chevron.down" : "chevron.up").foregroundStyle(Palette.muted)
                }
            }
            .buttonStyle(.plain)
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, p in
                Button { selected = p } label: {
                    HStack(spacing: DS.s12) {
                        Text("\(i + 1)").font(.subheadline.weight(.bold)).foregroundStyle(Palette.muted).frame(width: 20)
                        Circle().fill(Color(hex: p.color)).frame(width: 10, height: 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).foregroundStyle(Palette.ink).lineLimit(1)
                            Text(String(localized: "Покупок: \(p.count) · \((p.total / max(total, 0.01)).formatted(.percent.precision(.fractionLength(0))))"))
                                .font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Text(Money.format(p.total, d.base)).font(.body.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.ink)
                            .moneyPrivacy(store.hide)
                    }
                    .padding(.vertical, DS.s4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(DS.s16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        .padding(DS.s12)
    }

    private func emptyCard(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Label(String(localized: "Пока нет трат с местом"), systemImage: "mappin.slash").font(.headline)
            Text(d.settings.saveLocation
                 ? String(localized: "Новые траты появятся на карте. Место берётся в момент записи и хранится только на iPhone.")
                 : String(localized: "Включите сохранение места — новые траты появятся на карте. Место хранится только на iPhone."))
                .font(.subheadline).foregroundStyle(Palette.muted)
            if !d.settings.saveLocation {
                PrimaryButton(title: String(localized: "Сохранять место трат")) {
                    store.updateSettings { $0.saveLocation = true }
                    LocationOnce.shared.start()
                }
            }
        }
        .padding(DS.s16)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        .padding(DS.s12)
    }
}
