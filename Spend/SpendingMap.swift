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
    var symbol: String = "mappin"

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
                              color: category(topCat)?.colorHex ?? 0x6B7280, txnIDs: ts.map(\.id),
                              symbol: category(topCat)?.symbol ?? "mappin")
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
            // Карта под навбаром целиком (без полосы фона), кнопки карты — ниже переключателя периода.
            .safeAreaPadding(.top, 56)
            .ignoresSafeArea()

            // Карточка приподнята: под ней остаётся место для подписи «Карты» и «Правовые документы».
            Group { if places.isEmpty { emptyCard(d) } else { listCard(places, d) } }
                .padding(.bottom, DS.s24)
        }
        .overlay(alignment: .top) {
            Segments(selection: $period.animation(.snappy), items: [(0, String(localized: "30 дней")), (1, String(localized: "Прошлый")), (2, String(localized: "3 месяца")), (3, String(localized: "Год"))])
            .padding(.horizontal, DS.s16).padding(.top, DS.s4)
        }
        .toolbarBackground(.hidden, for: .navigationBar)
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
        let top = places.first?.total ?? 1
        return VStack(alignment: .leading, spacing: DS.s12) {
            Button { withAnimation(.snappy) { expanded.toggle() } } label: {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Eyebrow(String(localized: "Где ушли деньги"))
                        BigAmount(value: total, currency: d.base, size: 32, roll: false).moneyPrivacy(store.hide)
                        Text(String(localized: "Мест на карте: \(places.count)")).font(.caption).foregroundStyle(Palette.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.up").font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                        .rotationEffect(.degrees(expanded ? 180 : 0))
                        .frame(width: 32, height: 32).glass(Circle())
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // Полоса долей: каждое место — свой цвет и ширина.
            GeometryReader { g in
                HStack(spacing: 2) {
                    ForEach(places.prefix(8)) { p in
                        Capsule().fill(Color(hex: p.color)).frame(width: max(4, (g.size.width - 16) * p.total / max(total, 0.01)))
                            .opacity(selected == nil || selected?.id == p.id ? 1 : 0.35)
                    }
                }
            }
            .frame(height: 6)
            ScrollView {
                VStack(spacing: DS.s6) {
                    ForEach(shown) { p in
                        let on = selected?.id == p.id
                        Button { selected = on ? nil : p } label: {
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: p.symbol, color: Color(hex: p.color), size: 36)
                                VStack(alignment: .leading, spacing: DS.s4) {
                                    HStack {
                                        Text(p.name).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                                        Spacer()
                                        Text(Money.format(p.total, d.base)).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(Palette.ink)
                                            .moneyPrivacy(store.hide)
                                    }
                                    HStack(spacing: DS.s8) {
                                        GeometryReader { g in
                                            Capsule().fill(Color(hex: p.color).opacity(0.85)).frame(width: max(4, g.size.width * p.total / max(top, 0.01)))
                                        }
                                        .frame(height: 4)
                                        Text(String(localized: "\(p.count) × · \((p.total / max(total, 0.01)).formatted(.percent.precision(.fractionLength(0))))"))
                                            .font(.caption2.weight(.medium)).foregroundStyle(Palette.muted).monospacedDigit().fixedSize()
                                    }
                                }
                            }
                            .padding(DS.s8)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(on ? Color(hex: p.color).opacity(0.16) : .clear))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: expanded ? 360 : nil)
            .fixedSize(horizontal: false, vertical: !expanded)
        }
        .padding(DS.s16)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.card.opacity(0.94)))
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Palette.stroke, lineWidth: 1))
        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
        .padding(.horizontal, DS.s12).padding(.bottom, DS.s12)
        .sensoryFeedback(.selection, trigger: selected?.id)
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
