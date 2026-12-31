import SwiftUI
import MapKit

// MARK: - Карта года путешествий: места поездок и точки трат

/// Где были: город поездки ищется по названию (и стране), к нему добавляются траты с координатами.
struct TripsMap: View {
    @Environment(SpendStore.self) private var store
    var trips: [Trip]
    var pins: [Txn]
    @State private var places: [UUID: CLLocationCoordinate2D] = [:]
    @State private var camera: MapCameraPosition = .automatic

    var body: some View {
        let d = store.data
        Map(position: $camera) {
            ForEach(trips) { t in
                if let c = places[t.id] {
                    Annotation(t.name, coordinate: c) {
                        Text(t.country.map(Countries.flag) ?? t.emoji)
                            .font(.title2)
                            .padding(6)
                            .background(Circle().fill(.ultraThinMaterial))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 1))
                    }
                }
            }
            ForEach(pins) { t in
                Marker(d.title(of: t), systemImage: d.category(t.categoryID)?.symbol ?? "bag.fill",
                       coordinate: CLLocationCoordinate2D(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0))
                    .tint(Color(hex: d.category(t.categoryID)?.colorHex ?? 0xFF6B5E))
            }
        }
        .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
        .overlay {
            if places.isEmpty && pins.isEmpty {
                Label(String(localized: "Ищем места поездок на карте…"), systemImage: "map")
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                    .background(Capsule().fill(.ultraThinMaterial))
            }
        }
        .task(id: trips.map(\.id)) { await locate() }
    }

    private func locate() async {
        for t in trips where places[t.id] == nil {
            if let c = t.coordinate { places[t.id] = c; continue }
            if let c = TripsMap.cache[key(t)] { places[t.id] = c; continue }
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = [t.name, t.country.map { Locale.current.localizedString(forRegionCode: $0) ?? $0 }].compactMap { $0 }.joined(separator: ", ")
            req.resultTypes = [.address, .pointOfInterest]
            if let item = try? await MKLocalSearch(request: req).start().mapItems.first {
                let c = item.placemark.coordinate
                TripsMap.cache[key(t)] = c
                places[t.id] = c
            }
        }
    }

    private func key(_ t: Trip) -> String { t.name.lowercased() + "|" + (t.country ?? "") }
    @MainActor static var cache: [String: CLLocationCoordinate2D] = [:]
}

// MARK: - Долги: шапка «два кольца»

/// Внешнее кольцо — деньги, которые вернутся ко мне, внутреннее — мои долги.
/// Заливка кольца — какая доля уже возвращена. В центре — чистый баланс.
struct DebtHero: View {
    @Environment(SpendStore.self) private var store
    let debts: [Debt]
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Side { var left = 0.0, total = 0.0, open = 0, late = 0 }

    var body: some View {
        let d = store.data
        let open = debts.filter { !$0.closed }
        func side(_ iOwe: Bool) -> Side {
            open.filter { $0.iOwe == iOwe }.reduce(into: Side()) { s, x in
                s.left += d.convert(x.left, from: x.currency, to: d.base)
                s.total += d.convert(x.amount, from: x.currency, to: d.base)
                s.open += 1
                if let due = x.due, due < Cal.current.startOfDay(for: Date()) { s.late += 1 }
            }
        }
        let mine = side(false), owe = side(true)
        let net = mine.left - owe.left
        let next = open.filter { $0.due != nil }.min { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let late = mine.late + owe.late
        return VStack(alignment: .leading, spacing: DS.s16) {
            HStack(spacing: DS.s8) {
                StatusPill(text: String(localized: "Открыто: \(open.count)"), tint: Palette.muted)
                if late > 0 { StatusPill(text: String(localized: "Просрочено: \(late)"), tint: Palette.coral, live: true) }
                Spacer()
            }
            HStack(spacing: DS.s20) {
                ZStack {
                    ring(mine, Palette.income, width: 14).frame(width: 150, height: 150)
                    ring(owe, Palette.coral, width: 14).frame(width: 112, height: 112)
                    VStack(spacing: 2) {
                        Text(String(localized: "Баланс")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                        Text((net > 0 ? "+" : net < 0 ? "−" : "") + Money.short(abs(net), d.base))
                            .font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                            .foregroundStyle(net > 0 ? Palette.income : net < 0 ? Palette.coral : Palette.ink)
                            .lineLimit(1).minimumScaleFactor(0.6).frame(maxWidth: 80)
                            .moneyPrivacy(store.hide)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(String(localized: "Баланс"))
                .accessibilityValue(Money.format(net, d.base))
                VStack(alignment: .leading, spacing: DS.s14) {
                    sideText(String(localized: "Вернут мне"), mine, Palette.income, "arrow.down.left")
                    sideText(String(localized: "Верну я"), owe, Palette.coral, "arrow.up.right")
                }
                Spacer(minLength: 0)
            }
            if let next, let due = next.due {
                let days = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: due)).day ?? 0
                HStack(spacing: DS.s10) {
                    Image(systemName: days < 0 ? "exclamationmark.circle.fill" : "calendar.badge.clock")
                        .foregroundStyle(days < 0 ? Palette.coral : Palette.amber)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(days < 0 ? String(localized: "Срок прошёл \(-days) дн. назад") : days == 0 ? String(localized: "Срок сегодня") : String(localized: "Ближайший срок через \(days) дн."))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        Text("\(next.person) · \(Money.format(next.left, next.currency))").font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    Spacer()
                }
                .padding(DS.s12)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
            }
        }
        .card(tint: net < 0 ? Palette.coral : Palette.income)
        .onAppear { shown = true }
    }

    private func ring(_ s: Side, _ c: Color, width: CGFloat) -> some View {
        let p = s.total > 0 ? (s.total - s.left) / s.total : 0
        return ZStack {
            Circle().stroke(c.opacity(s.open == 0 ? 0.08 : 0.22), style: StrokeStyle(lineWidth: width))
            if s.open > 0 {
                Circle().trim(from: 0, to: shown || reduceMotion ? max(0.004, p) : 0)
                    .stroke(c, style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(reduceMotion ? nil : .spring(duration: 0.9, bounce: 0.2), value: shown)
            }
        }
    }

    static func pct(_ p: Double) -> String { (p).formatted(.percent.precision(.fractionLength(0))) }

    private func sideText(_ title: String, _ s: Side, _ c: Color, _ symbol: String) -> some View {
        let p = s.total > 0 ? (s.total - s.left) / s.total : 0
        return VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: symbol).font(.caption.weight(.semibold)).foregroundStyle(c)
            Text(Money.format(s.left, store.data.base)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                .foregroundStyle(s.open == 0 ? Palette.faint : Palette.ink).lineLimit(1).minimumScaleFactor(0.6)
                .moneyPrivacy(store.hide)
            Text(s.open == 0 ? String(localized: "никого") : String(localized: "вернули \(Self.pct(p))"))
                .font(.caption2).foregroundStyle(Palette.muted)
        }
    }
}
