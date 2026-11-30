import SwiftUI
import UIKit
import MapKit
import VisionKit
import CloudKit

// MARK: - Потоки денег (Sankey)

struct SankeyView: View {
    let flow: MoneyFlow
    let currency: String
    var hidden = false

    private struct Band { let y0: CGFloat; let h: CGFloat }

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let gap: CGFloat = 6, nodeW: CGFloat = 10
            let total = max(flow.totalIn, flow.totalOut + max(0, flow.saved), 1)
            let right: [FlowNode] = flow.expenses + (flow.saved > 0 ? [FlowNode(id: "saved", title: String(localized: "Сбережено"), value: flow.saved, colorHex: 0x34D399)] : [])
            let left: [FlowNode] = flow.incomes + (flow.saved < 0 ? [FlowNode(id: "deficit", title: String(localized: "Из накоплений"), value: -flow.saved, colorHex: 0x64748B)] : [])
            let lb = bands(left, total: total, height: h, gap: gap)
            let rb = bands(right, total: total, height: h, gap: gap)
            let midX = w * 0.5, midH = h * 0.86, midY = (h - midH) / 2
            ZStack(alignment: .topLeading) {
                Canvas { ctx, _ in
                    // Левые потоки → центр
                    var cursor = midY
                    for (n, b) in zip(left, lb) {
                        let th = midH * CGFloat(n.value / total)
                        ctx.fill(ribbon(x0: nodeW, a0: b.y0, a1: b.y0 + b.h, x1: midX - nodeW / 2, b0: cursor, b1: cursor + th), with: .color(Color(hex: n.colorHex).opacity(0.38)))
                        cursor += th
                    }
                    cursor = midY
                    for (n, b) in zip(right, rb) {
                        let th = midH * CGFloat(n.value / total)
                        ctx.fill(ribbon(x0: midX + nodeW / 2, a0: cursor, a1: cursor + th, x1: w - nodeW, b0: b.y0, b1: b.y0 + b.h), with: .color(Color(hex: n.colorHex).opacity(0.38)))
                        cursor += th
                    }
                    for (n, b) in zip(left, lb) { ctx.fill(Path(roundedRect: CGRect(x: 0, y: b.y0, width: nodeW, height: max(2, b.h)), cornerRadius: DS.rXS), with: .color(Color(hex: n.colorHex))) }
                    for (n, b) in zip(right, rb) { ctx.fill(Path(roundedRect: CGRect(x: w - nodeW, y: b.y0, width: nodeW, height: max(2, b.h)), cornerRadius: DS.rXS), with: .color(Color(hex: n.colorHex))) }
                    ctx.fill(Path(roundedRect: CGRect(x: midX - nodeW / 2, y: midY, width: nodeW, height: midH), cornerRadius: DS.rXS), with: .color(.white.opacity(0.85)))
                }
                ForEach(Array(zip(left, lb).enumerated()), id: \.offset) { _, p in
                    label(p.0, alignment: .leading).frame(width: midX - 24, alignment: .leading)
                        .position(x: nodeW + 8 + (midX - 24) / 2, y: p.1.y0 + p.1.h / 2)
                }
                ForEach(Array(zip(right, rb).enumerated()), id: \.offset) { _, p in
                    label(p.0, alignment: .trailing).frame(width: midX - 24, alignment: .trailing)
                        .position(x: w - nodeW - 8 - (midX - 24) / 2, y: p.1.y0 + p.1.h / 2)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(String(localized: "Потоки денег"))
    }

    private func label(_ n: FlowNode, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(n.title).font(.caption2.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
            Text(hidden ? "•••" : Money.short(n.value, currency)).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
        }
        .shadow(color: .black.opacity(0.8), radius: 3)
    }

    private func bands(_ nodes: [FlowNode], total: Double, height: CGFloat, gap: CGFloat) -> [Band] {
        let usable = height - gap * CGFloat(max(0, nodes.count - 1))
        var y: CGFloat = 0
        return nodes.map { n in
            let h = max(3, usable * CGFloat(n.value / total))
            defer { y += h + gap }
            return Band(y0: y, h: h)
        }
    }

    private func ribbon(x0: CGFloat, a0: CGFloat, a1: CGFloat, x1: CGFloat, b0: CGFloat, b1: CGFloat) -> Path {
        var p = Path()
        let c = (x1 - x0) / 2
        p.move(to: CGPoint(x: x0, y: a0))
        p.addCurve(to: CGPoint(x: x1, y: b0), control1: CGPoint(x: x0 + c, y: a0), control2: CGPoint(x: x1 - c, y: b0))
        p.addLine(to: CGPoint(x: x1, y: b1))
        p.addCurve(to: CGPoint(x: x0, y: a1), control1: CGPoint(x: x1 - c, y: b1), control2: CGPoint(x: x0 + c, y: a1))
        p.closeSubpath()
        return p
    }
}

// MARK: - Мерчанты

struct MerchantsView: View {
    @Environment(SpendStore.self) private var store
    @State private var query = ""
    @State private var pinFor: PinTarget?

    var body: some View {
        let d = store.data
        let all = d.merchants()
        let list = query.isEmpty ? all : all.filter { $0.name.localizedCaseInsensitiveContains(query) }
        ScrollView {
            VStack(spacing: DS.s12) {
                let placed: [(String, Double, Double, UInt32)] = Dictionary(grouping: d.txns.filter { !$0.merchant.isEmpty && $0.latitude != nil && $0.longitude != nil }, by: \.merchant)
                    .compactMap { k, v in v.last.map { (k, $0.latitude ?? 0, $0.longitude ?? 0, d.category($0.categoryID)?.colorHex ?? 0x60A5FA) } }
                if !placed.isEmpty && query.isEmpty {
                    Map {
                        ForEach(placed, id: \.0) { p in
                            Marker(p.0, systemImage: "storefront.fill", coordinate: CLLocationCoordinate2D(latitude: p.1, longitude: p.2)).tint(Color(hex: p.3))
                        }
                    }
                    .mapStyle(.standard(pointsOfInterest: .excludingAll))
                    .frame(height: DS.chart)
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                }
                let placedNames = Set(placed.map(\.0))
                let unplaced = all.filter { !placedNames.contains($0.name) }.prefix(8)
                if !unplaced.isEmpty && query.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(String(localized: "Ещё не на карте")).font(.headline)
                        ForEach(Array(unplaced)) { m in
                            HStack {
                                Text(m.name).font(.subheadline).lineLimit(1)
                                Spacer()
                                Button(String(localized: "Отметить")) { pinFor = PinTarget(title: m.name) }
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                            }
                        }
                    }
                    .card()
                }
                if all.isEmpty {
                    emptyState("storefront.fill", String(localized: "Пока нет магазинов"), String(localized: "Магазины появятся, когда у трат будет указан продавец: из Apple Pay, скана чека или вручную."))
                }
                ForEach(list) { m in
                    NavigationLink { MerchantDetailView(name: m.name) } label: {
                        HStack(spacing: DS.s12) {
                            if let c = d.category(m.categoryID) {
                                CategoryIcon(symbol: c.symbol, color: Color(hex: c.colorHex), size: DS.iconML)
                            } else {
                                CategoryIcon(symbol: "storefront.fill", color: Palette.blue, size: DS.iconML)
                            }
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(m.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                Text(String(localized: "\(m.count) раз · в среднем \(Money.short(m.average, d.base))")).font(.caption).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: DS.s2) {
                                Text(Money.format(m.total, d.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                                Text(DayFormat.chip(m.last)).font(.caption2).foregroundStyle(Palette.faint)
                            }
                        }
                        .card(padding: 14, radius: 22)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .searchable(text: $query, prompt: String(localized: "Найти магазин"))
        .sheet(item: $pinFor) { p in
            MapPinSheet(title: p.title, initial: nil) { c in
                store.change { d in
                    for i in d.txns.indices where d.txns[i].merchant.caseInsensitiveCompare(p.title) == .orderedSame && d.txns[i].latitude == nil {
                        d.txns[i].latitude = c.latitude; d.txns[i].longitude = c.longitude
                    }
                }
            }
        }
        .navigationTitle(String(localized: "Магазины"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MerchantDetailView: View {
    @Environment(SpendStore.self) private var store
    let name: String

    var body: some View {
        let d = store.data
        let list = d.txns(atMerchant: name)
        let exp = list.filter { $0.kind == .expense }
        let total = exp.reduce(0) { $0 + d.baseAmount($1) }
        let monthAgo = Cal.current.date(byAdding: .month, value: -1, to: Date()) ?? Date()
        let month = exp.filter { $0.date >= monthAgo }.reduce(0) { $0 + d.baseAmount($1) }
        let pins = list.filter { $0.latitude != nil }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                HStack(spacing: DS.s10) {
                    stat(String(localized: "Всего"), Money.short(total, d.base))
                    stat(String(localized: "За 30 дней"), Money.short(month, d.base))
                    stat(String(localized: "Средний чек"), Money.short(exp.isEmpty ? 0 : total / Double(exp.count), d.base))
                }
                if !pins.isEmpty {
                    Map {
                        ForEach(pins) { t in
                            Marker(Money.short(t.amount, t.currency), systemImage: "bag.fill", coordinate: CLLocationCoordinate2D(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0))
                                .tint(Palette.coral)
                        }
                    }
                    .mapStyle(.standard(pointsOfInterest: .excludingAll))
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                }
                ForEach(DayGroup.make(list)) { g in
                    VStack(alignment: .leading, spacing: DS.s12) {
                        Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                        ForEach(g.items) { t in NavigationLink(value: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func stat(_ t: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(t).font(.caption).foregroundStyle(Palette.muted)
            Text(v).font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 12, radius: 18)
    }
}

// MARK: - Поездки

struct TripsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: Trip?
    @State private var adding = false
    @State private var debugOpen = false

    var body: some View {
        let d = store.data
        let sorted = d.trips.sorted { $0.start > $1.start }
        ScrollView {
            VStack(spacing: DS.s12) {
                if !d.trips.isEmpty { travelYear(d) }
                if d.trips.isEmpty {
                    emptyState("airplane", String(localized: "Поездки"), String(localized: "Создайте поездку с датами и бюджетом — пока она идёт, все траты попадут в неё сами, а на карте будет видно, где вы платили."))
                }
                ForEach(sorted) { trip in
                    NavigationLink { TripDetailView(tripID: trip.id) } label: { tripCard(trip, d) }.buttonStyle(.plain)
                        .contextMenu {
                            if !trip.isActive, trip.end < Date() {
                                Button { store.planAgain(trip) } label: { Label(String(localized: "Запланировать снова"), systemImage: "arrow.clockwise") }
                            }
                        }
                }
                Button { adding = true } label: { Label(String(localized: "Новая поездка"), systemImage: "plus") }
                    .buttonStyle(.bordered).tint(Palette.control).padding(.top, DS.s6)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Поездки"))
        .task {
            // Второй переход сразу вместе с первым SwiftUI иногда теряет — открываем после анимации.
            guard DebugFlags.value("-open") != nil, !debugOpen else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation { debugOpen = true }
        }
        .navigationDestination(isPresented: $debugOpen) {
            if let t = store.data.trips.first(where: { $0.end < Date() }) { TripDetailView(tripID: t.id) }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { TripEditor(trip: nil).environment(store) }
    }

    /// Год путешествий: сколько поездок, дней и денег, и все места на одной карте.
    private func travelYear(_ d: AppData) -> some View {
        let cal = Cal.current
        let year = cal.component(.year, from: Date())
        let trips = d.trips.filter { cal.component(.year, from: $0.start) == year }
        let ids = Set(trips.map(\.id))
        let txns = d.txns.filter { $0.tripID.map(ids.contains) ?? false }
        let spent = txns.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        let days = trips.reduce(0) { $0 + max(1, (cal.dateComponents([.day], from: cal.startOfDay(for: $1.start), to: cal.startOfDay(for: $1.end)).day ?? 0) + 1) }
        let pins = d.txns.filter { $0.tripID != nil && $0.latitude != nil && $0.longitude != nil }
        return VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Год путешествий · \(String(year))")).font(.headline)
            let countries = Set(d.trips.compactMap(\.country))
            if !countries.isEmpty {
                HStack(spacing: DS.s6) {
                    Text(countries.sorted().map(Countries.flag).joined(separator: " ")).lineLimit(1)
                    Spacer()
                    Text(String(localized: "\(countries.count) стран · \("\(max(1, Int((Double(countries.count) / 195 * 100).rounded())))%") мира"))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                }
            }
            HStack(spacing: DS.s10) {
                yearCell("\(trips.count)", String(localized: "поездок"))
                yearCell("\(days)", String(localized: "дней в пути"))
                yearCell(Money.short(spent, d.base), String(localized: "потрачено"))
            }
            if !pins.isEmpty {
                Map {
                    ForEach(pins) { t in
                        Marker(d.title(of: t), systemImage: "mappin", coordinate: CLLocationCoordinate2D(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0))
                            .tint(Palette.coral)
                    }
                }
                .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
                .frame(height: DS.chart)
                .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
            }
        }
        .card()
    }

    private func yearCell(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: DS.s2) {
            Text(value).font(.system(.title3, design: .rounded).weight(.bold)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }

    private func tripCard(_ trip: Trip, _ d: AppData) -> some View {
        let spent = d.spent(on: trip)
        return VStack(alignment: .leading, spacing: DS.s10) {
            HStack(spacing: DS.s12) {
                Text(trip.country.map(Countries.flag) ?? trip.emoji).font(.system(.largeTitle))
                VStack(alignment: .leading, spacing: DS.s2) {
                    HStack(spacing: DS.s6) {
                        Text(trip.name).font(.headline).foregroundStyle(Palette.ink)
                        if trip.isActive {
                            Text(String(localized: "идёт")).font(.caption2.weight(.bold)).foregroundStyle(Palette.onControl)
                                .padding(.horizontal, DS.s8).padding(.vertical, DS.s2).background(Capsule().fill(Palette.control))
                        }
                    }
                    Text("\(DayFormat.dayMonth(trip.start)) – \(DayFormat.dayMonth(trip.end))").font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                Text(Money.format(spent, trip.currency)).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
            }
            if let b = trip.budget, b > 0 {
                ProgressView(value: min(spent, b), total: b).tint(spent > b ? Palette.coral : Palette.accent)
                Text(spent > b ? String(localized: "Перерасход \(Money.short(spent - b, trip.currency))") : String(localized: "Осталось \(Money.short(b - spent, trip.currency)) из \(Money.short(b, trip.currency))"))
                    .font(.caption).foregroundStyle(spent > b ? Palette.coral : Palette.muted).moneyPrivacy(store.hide)
            }
        }
        .card()
    }
}

struct TripDetailView: View {
    @Environment(SpendStore.self) private var store
    let tripID: UUID
    @State private var editing = false

    var body: some View {
        let d = store.data
        if let trip = d.trip(tripID) {
            let list = d.txns(of: trip)
            let pins = list.filter { $0.latitude != nil }
            let byCat = Dictionary(grouping: list.filter { $0.kind == .expense }) { d.topCategory($0.categoryID)?.id ?? "" }
                .map { (d.category($0.key), $0.value.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: trip.currency) }) }
                .sorted { $0.1 > $1.1 }
            let spent = d.spent(on: trip)
            let days = max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: trip.start), to: Cal.current.startOfDay(for: min(Date(), trip.end))).day ?? 0) + 1)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s14) {
                    VStack(alignment: .leading, spacing: DS.s6) {
                        Text(trip.emoji + " " + trip.name).font(.title2.weight(.bold))
                        Text("\(DayFormat.dayMonth(trip.start)) – \(DayFormat.dayMonth(trip.end))").foregroundStyle(Palette.muted)
                        Text(Money.format(spent, trip.currency)).font(.system(size: DS.fixed(40), weight: .bold, design: .rounded)).moneyPrivacy(store.hide)
                        Text(String(localized: "≈ \(Money.short(spent / Double(days), trip.currency)) в день")).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        if let b = trip.budget, b > 0 { ProgressView(value: min(spent, b), total: b).tint(spent > b ? Palette.coral : Palette.accent) }
                    }
                    .card()
                    if trip.end < Cal.current.startOfDay(for: Date()) { TripSummaryCard(trip: trip) }
                    if !pins.isEmpty {
                        Map {
                            ForEach(pins) { t in
                                Marker(d.title(of: t), systemImage: d.category(t.categoryID)?.symbol ?? "bag.fill",
                                       coordinate: CLLocationCoordinate2D(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0))
                                    .tint(Color(hex: d.category(t.categoryID)?.colorHex ?? 0xFF6B5E))
                            }
                        }
                        .mapStyle(.standard(pointsOfInterest: .excludingAll))
                        .frame(height: 240)
                        .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                    } else {
                        Label(String(localized: "Включите «Сохранять место трат» в настройках поездки, и траты появятся на карте."), systemImage: "map")
                            .font(.caption).foregroundStyle(Palette.muted).card(padding: 14, radius: 20)
                    }
                    if !byCat.isEmpty {
                        VStack(spacing: DS.s10) {
                            ForEach(Array(byCat.enumerated()), id: \.offset) { _, row in
                                HStack(spacing: DS.s12) {
                                    CategoryIcon(symbol: row.0?.symbol ?? "questionmark", color: Color(hex: row.0?.colorHex ?? 0x94A3B8), size: DS.iconM)
                                    Text(row.0?.name ?? String(localized: "Без категории"))
                                    Spacer()
                                    Text(Money.format(row.1, trip.currency)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                                }
                            }
                        }
                        .card()
                    }
                    ForEach(DayGroup.make(list)) { g in
                        VStack(alignment: .leading, spacing: DS.s12) {
                            Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                            ForEach(g.items) { t in NavigationLink(value: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
                        }
                        .card()
                    }
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .navigationTitle(trip.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .primaryAction) { Button(String(localized: "Изменить")) { editing = true } } }
            .sheet(isPresented: $editing) { TripEditor(trip: trip).environment(store) }
        } else {
            Text(String(localized: "Поездка удалена")).foregroundStyle(Palette.muted)
        }
    }
}

struct TripEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let trip: Trip?
    @State private var name = ""
    @State private var emoji = "✈️"
    @State private var start = Date()
    @State private var end = Date().addingTimeInterval(6 * 86_400)
    @State private var budget: Double?
    @State private var currency = "EUR"
    @State private var autoAssign = true
    @State private var saveLocation = false
    @State private var country: String?

    @State private var pastSpent: Double?

    private let emojis = ["✈️", "🏖️", "🏔️", "🚗", "🚆", "🏙️", "🎿", "⛺️", "🗺️", "🎡"]

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: "airplane", color: Palette.sky, title: name, amount: budget, currency: currency)
                Section {
                    ScrollView(.horizontal) {
                        HStack(spacing: DS.s8) {
                            ForEach(emojis, id: \.self) { e in
                                Button { emoji = e } label: {
                                    Text(e).font(.title2).frame(width: DS.iconL, height: DS.iconL)
                                        .background(Circle().fill(emoji == e ? Palette.accent.opacity(0.3) : Palette.ink.opacity(0.06)))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    TextField(String(localized: "Куда"), text: $name)
                    Picker(String(localized: "Страна"), selection: $country) {
                        Text(String(localized: "Не выбрана")).tag(String?.none)
                        ForEach(Countries.all, id: \.self) { c in Text("\(Countries.flag(c)) \(Countries.name(c))").tag(Optional(c)) }
                    }
                    DatePicker(String(localized: "С"), selection: $start, displayedComponents: .date)
                    DatePicker(String(localized: "По"), selection: $end, in: start..., displayedComponents: .date)
                }
                Section {
                    HStack {
                        AmountField(placeholder: String(localized: "Бюджет (необязательно)"), value: $budget, currency: currency)
                        if store.data.goals.contains(where: { $0.saved > 0 }) {
                            Menu {
                                ForEach(store.data.goals.filter { $0.saved > 0 }) { g in
                                    Button { budget = (store.data.convert(g.saved, from: g.currency, to: currency) * 100).rounded() / 100 } label: {
                                        Label(g.name + " · " + Money.format(g.saved, g.currency), systemImage: g.symbol)
                                    }
                                }
                            } label: { Label(String(localized: "Взять из цели"), systemImage: "target").font(.subheadline) }
                        }
                        Picker("", selection: $currency) {
                            ForEach(Array(Set([d.base, currency, "EUR", "USD", "RON", "GBP"] + d.accounts.map(\.currency))).sorted(), id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden().fixedSize()
                    }
                    Toggle(String(localized: "Новые траты — в эту поездку, пока она идёт"), isOn: $autoAssign)
                    Toggle(String(localized: "Сохранять место трат для карты"), isOn: $saveLocation)
                } footer: {
                    Text(String(localized: "Место сохраняется только на этом iPhone."))
                }
                if trip == nil && end < Cal.current.startOfDay(for: Date()) {
                    Section {
                        AmountField(placeholder: String(localized: "Потрачено за поездку"), value: $pastSpent, currency: currency)
                    } header: { Text(String(localized: "Прошлая поездка")) } footer: {
                        Text(String(localized: "Если траты не записаны по отдельности, укажите общую сумму — она войдёт в историю без списания со счёта."))
                    }
                }
                if let trip {
                    Section {
                        Button(String(localized: "Удалить поездку"), role: .destructive) {
                            store.change { dd in
                                dd.trips.removeAll { $0.id == trip.id }
                                for i in dd.txns.indices where dd.txns[i].tripID == trip.id { dd.txns[i].tripID = nil }
                            }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(trip == nil ? String(localized: "Новая поездка") : String(localized: "Поездка"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                currency = trip?.currency ?? d.base
                guard let trip else { saveLocation = d.settings.saveLocation; return }
                name = trip.name; emoji = trip.emoji; start = trip.start; end = trip.end; country = trip.country
                budget = trip.budget; autoAssign = trip.autoAssign; saveLocation = d.settings.saveLocation
            }
        }
    }

    private func save() {
        let t = Trip(id: trip?.id ?? UUID(), name: name.trimmingCharacters(in: .whitespaces), emoji: emoji, start: start, end: end,
                     budget: budget, currency: currency, autoAssign: autoAssign, country: country)
        store.change { d in
            if let i = d.trips.firstIndex(where: { $0.id == t.id }) { d.trips[i] = t } else { d.trips.append(t) }
            // Уже записанные траты в датах поездки тоже относим к ней.
            if trip == nil {
                let range = Cal.current.startOfDay(for: t.start)...(Cal.current.startOfDay(for: t.end).addingTimeInterval(86_399))
                for i in d.txns.indices where d.txns[i].tripID == nil && d.txns[i].kind == .expense && range.contains(d.txns[i].date) { d.txns[i].tripID = t.id }
            }
            if trip == nil, let sum = pastSpent, sum > 0 {
                var x = Txn(kind: .expense, amount: sum, currency: t.currency, accountID: nil, note: "\(t.emoji) \(t.name)", source: .manual)
                x.categoryID = d.category("travel") == nil ? nil : "travel"
                x.date = t.start
                x.tripID = t.id
                d.add(x)
            }
            d.settings.saveLocation = saveLocation
        }
        if saveLocation { LocationOnce.shared.start() }
        dismiss()
    }
}

// MARK: - Долги

struct DebtsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: Debt?
    @State private var adding = DebugFlags.value("-form") == "debt"
    @State private var showClosed = false

    var body: some View {
        let d = store.data
        let t = d.debtTotals
        let open = d.debts.filter { !$0.closed }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let closed = d.debts.filter(\.closed)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                HStack(spacing: DS.s10) {
                    total(String(localized: "Мне должны"), t.owedToMe, Palette.income)
                    total(String(localized: "Я должен"), t.iOwe, Palette.coral)
                }
                DebtScale(owedToMe: t.owedToMe, iOwe: t.iOwe)
                if !d.debtNets.isEmpty { DebtNetCard(nets: d.debtNets) }
                if d.debts.isEmpty {
                    emptyState("person.2.fill", String(localized: "Долги"), String(localized: "Записывайте, кто кому должен: сумма, срок и частичные возвраты. Spend напомнит в срок."))
                }
                ForEach(open) { debt in
                    Button { editing = debt } label: { row(debt, d) }.buttonStyle(.plain)
                        .contextMenu {
                            Button { store.settleAll(person: debt.person) } label: { Label(String(localized: "Закрыть все долги: \(debt.person)"), systemImage: "checkmark.circle") }
                        }
                }
                if !closed.isEmpty {
                    Button(showClosed ? String(localized: "Скрыть закрытые") : String(localized: "Закрытые · \(closed.count)")) { withAnimation { showClosed.toggle() } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted).padding(.top, DS.s6)
                    if showClosed { ForEach(closed) { debt in Button { editing = debt } label: { row(debt, d).opacity(0.5) }.buttonStyle(.plain) } }
                }
                Button { adding = true } label: { Label(String(localized: "Новый долг"), systemImage: "plus") }
                    .buttonStyle(.bordered).tint(Palette.control).frame(maxWidth: .infinity).padding(.top, DS.s6)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Долги"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $adding) { DebtEditor(debt: nil).environment(store) }
        .sheet(item: $editing) { debt in DebtEditor(debt: debt).environment(store) }
    }

    private func total(_ title: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(c)
            Text(Money.format(v, store.data.base)).font(.system(.title3, design: .rounded).weight(.bold)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 22)
    }

    private func row(_ debt: Debt, _ d: AppData) -> some View {
        HStack(spacing: DS.s12) {
            Text(String(debt.person.prefix(1)).uppercased())
                .font(.headline).foregroundStyle(.black).frame(width: 42, height: 42)
                .background(Circle().fill(debt.iOwe ? Palette.coral : Palette.income))
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(debt.person).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                Text([debt.iOwe ? String(localized: "я должен") : String(localized: "должен мне"),
                      debt.note.isEmpty ? nil : debt.note,
                      debt.due.map { due in
                          let late = Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: due), to: Cal.current.startOfDay(for: Date())).day ?? 0
                          return late > 0 && !debt.closed ? String(localized: "просрочено: \(late) дн.") : String(localized: "до \(DayFormat.chip(due))")
                      }].compactMap { $0 }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(debt.due.map { $0 < Date() && !debt.closed } == true ? Palette.coral : Palette.muted).lineLimit(2)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text(Money.format(debt.left, debt.currency)).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(debt.iOwe ? Palette.coral : Palette.income).moneyPrivacy(store.hide)
                if debt.repaid > 0 && !debt.closed {
                    Text(String(localized: "из \(Money.short(debt.amount, debt.currency))")).font(.caption2).foregroundStyle(Palette.faint)
                }
            }
        }
        .card(padding: 14, radius: 22)
    }
}

struct DebtEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let debt: Debt?
    var presetAmount: Double? = nil
    var presetCurrency: String? = nil
    var presetNote: String = ""
    @State private var person = ""
    @State private var phrase = ""
    @State private var iOwe = false
    @State private var amount: Double?
    @State private var currency = "EUR"
    @State private var note = ""
    @State private var hasDue = false
    @State private var due = Date().addingTimeInterval(7 * 86_400)
    @State private var repay: Double?
    @State private var adjust: Double?
    @State private var viaAccount: UUID?

    /// Движение денег по счёту из-за долга: вне статистики, но баланс меняется.
    static func moveMoney(_ d: inout AppData, debt: Debt, amount: Double, giving: Bool) {
        guard let acc = debt.accountID, amount > 0 else { return }
        // giving: деньги уходят со счёта (я дал в долг или возвращаю свой долг).
        var t = Txn(kind: giving ? .expense : .income, amount: amount, currency: debt.currency, accountID: acc,
                    note: String(localized: "Долг · \(debt.person)"), source: .manual)
        t.excluded = d.settings.debtAsFlow ? nil : true
        d.add(t)
    }

    private func applyAdjust(_ debt: Debt, _ sign: Double) {
        guard let a = adjust, a > 0 else { return }
        store.change { dd in
            if let i = dd.debts.firstIndex(where: { $0.id == debt.id }) { dd.debts[i].amount = max(dd.debts[i].repaid, dd.debts[i].amount + sign * a) }
        }
        store.show(sign > 0 ? String(localized: "Долг увеличен") : String(localized: "Долг уменьшен"))
        adjust = nil
    }

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: iOwe ? "arrow.up.right" : "arrow.down.left", color: iOwe ? Palette.coral : Palette.income, title: person, amount: amount, currency: currency)
                Section {
                    Picker("", selection: $iOwe) {
                        Text(String(localized: "Мне должны")).tag(false)
                        Text(String(localized: "Я должен")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    if debt == nil {
                        TextField(String(localized: "Одной фразой: «Андрей должен мне 50»"), text: $phrase)
                            .onChange(of: phrase) { _, text in
                                guard let p = DebtPhrase.parse(text) else { return }
                                iOwe = p.iOwe
                                if !p.person.isEmpty { person = p.person }
                                if let a = p.amount { amount = a }
                            }
                    }
                    TextField(String(localized: "Кто"), text: $person)
                    HStack {
                        AmountField(placeholder: String(localized: "Сумма"), value: $amount, currency: currency)
                        Picker("", selection: $currency) {
                            ForEach(Array(Set([d.base, currency] + d.accounts.map(\.currency))).sorted(), id: \.self) { Text($0).tag($0) }
                        }
                        .labelsHidden().fixedSize()
                    }
                    TextField(String(localized: "За что (необязательно)"), text: $note)
                    Toggle(String(localized: "Срок"), isOn: $hasDue)
                    if hasDue { DatePicker(String(localized: "Вернуть до"), selection: $due, displayedComponents: .date) }
                    if debt == nil {
                        Picker(String(localized: "Провести через счёт"), selection: $viaAccount) {
                            Text(String(localized: "Не проводить")).tag(UUID?.none)
                            ForEach(store.data.accounts) { a in Text(a.name).tag(Optional(a.id)) }
                        }
                    }
                }
                if let debt, !debt.closed {
                    Section {
                        HStack {
                            AmountField(placeholder: String(localized: "Вернули часть"), value: $repay, currency: debt.currency)
                            Button(String(localized: "Записать")) {
                                guard let r = repay, r > 0 else { return }
                                store.change { dd in
                                    if let i = dd.debts.firstIndex(where: { $0.id == debt.id }) {
                                        // Возврат: мне вернули — деньги пришли; я вернул — ушли.
                                        DebtEditor.moveMoney(&dd, debt: debt, amount: r, giving: debt.iOwe)
                                        dd.debts[i].repaid += r
                                        if dd.debts[i].left <= 0.009 { dd.debts[i].closed = true }
                                    }
                                }
                                dismiss()
                            }
                        }
                        HStack {
                            AmountField(placeholder: String(localized: "Изменить сумму долга"), value: $adjust, currency: debt.currency)
                            Button { applyAdjust(debt, +1) } label: { Image(systemName: "plus.circle.fill").accessibilityLabel(Text("Увеличить")).font(.title3) }.buttonStyle(.plain).foregroundStyle(Palette.coral)
                            Button { applyAdjust(debt, -1) } label: { Image(systemName: "minus.circle.fill").accessibilityLabel(Text("Уменьшить")).font(.title3) }.buttonStyle(.plain).foregroundStyle(Palette.income)
                        }
                        Button(String(localized: "Закрыть долг — вернули всё")) {
                            store.change { dd in
                                if let i = dd.debts.firstIndex(where: { $0.id == debt.id }) {
                                    DebtEditor.moveMoney(&dd, debt: debt, amount: dd.debts[i].left, giving: debt.iOwe)
                                    dd.debts[i].repaid = dd.debts[i].amount; dd.debts[i].closed = true
                                }
                            }
                            store.show(String(localized: "Долг закрыт"))
                            dismiss()
                        }
                    } footer: {
                        VStack(alignment: .leading, spacing: DS.s4) {
                            Text(String(localized: "Уже вернули \(Money.format(debt.repaid, debt.currency)) из \(Money.format(debt.amount, debt.currency))."))
                            if let r = repay, r > 0 {
                                Text(String(localized: "Станет: осталось \(Money.format(max(0, debt.left - r), debt.currency))"))
                                    .fontWeight(.semibold).foregroundStyle(Palette.control)
                            }
                        }
                    }
                    if !debt.iOwe {
                        Section {
                            ShareLink(item: String(localized: "Привет! Напоминаю про долг — \(Money.format(debt.left, debt.currency)). Спасибо!")) {
                                Label(String(localized: "Напомнить о долге"), systemImage: "square.and.arrow.up")
                            }
                        } footer: {
                            Text(String(localized: "Откроется «Поделиться» с готовым текстом — отправьте его в любом мессенджере."))
                        }
                    }
                }
                if let debt {
                    Section {
                        Button(String(localized: "Удалить"), role: .destructive) {
                            store.change { $0.debts.removeAll { $0.id == debt.id } }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(debt == nil ? String(localized: "Новый долг") : debt!.person)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }
                        .disabled(person.trimmingCharacters(in: .whitespaces).isEmpty || (amount ?? 0) <= 0)
                }
            }
            .onAppear {
                currency = debt?.currency ?? presetCurrency ?? d.base
                if debt == nil { amount = presetAmount; note = presetNote }
                guard let debt else { return }
                person = debt.person; iOwe = debt.iOwe; amount = debt.amount; note = debt.note
                if let x = debt.due { hasDue = true; due = x }
            }
        }
    }

    private func save() {
        guard let a = amount else { return }
        var x = debt ?? Debt(person: "", iOwe: iOwe, amount: a, currency: currency)
        x.person = person.trimmingCharacters(in: .whitespaces); x.iOwe = iOwe; x.amount = a; x.currency = currency
        x.note = note; x.due = hasDue ? due : nil
        x.closed = x.left <= 0.009 && x.repaid > 0
        if debt == nil { x.accountID = viaAccount }
        let isNew = debt == nil
        store.change { d in
            if let i = d.debts.firstIndex(where: { $0.id == x.id }) { d.debts[i] = x } else { d.debts.append(x) }
            // Я дал в долг — деньги ушли со счёта; я занял — пришли.
            if isNew { DebtEditor.moveMoney(&d, debt: x, amount: a, giving: !x.iOwe) }
        }
        if let due = x.due, !x.closed { Reminder.scheduleDebt(x, at: due) }
        dismiss()
    }
}

// MARK: - Импорт уведомлений банка

struct BankImportView: View {
    @Environment(SpendStore.self) private var store
    @State private var sample = ""

    var body: some View {
        let d = store.data
        let parsed = BankParser.parse(sample)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                VStack(alignment: .leading, spacing: DS.s8) {
                    Text(String(localized: "Траты из SMS банка")).font(.title3.weight(.bold))
                    Text(String(localized: "iOS не даёт приложениям читать чужие уведомления. Но «Команды» умеют передавать текст SMS от банка в Spend — он сам найдёт сумму, валюту и магазин."))
                        .font(.subheadline).foregroundStyle(Palette.muted)
                }
                VStack(alignment: .leading, spacing: DS.s14) {
                    step(1, String(localized: "Откройте «Команды» → «Автоматизация» → «+» → «Сообщение»."))
                    step(2, String(localized: "В «Отправитель» выберите номер или имя банка, в «Сообщение содержит» — например «EUR» или «покупка». Выберите «Запускать сразу»."))
                    step(3, String(localized: "Добавьте действие «Записать SMS банка» из Spend и передайте в него «Сообщение»."))
                    step(4, String(localized: "Готово: каждая SMS о покупке станет тратой, о зачислении — доходом."))
                }
                .card()
                if let url = URL(string: "shortcuts://create-automation") {
                    Link(destination: url) {
                        Label(String(localized: "Открыть «Команды»"), systemImage: "square.2.layers.3d.fill")
                            .font(.headline).foregroundStyle(Palette.onControl).frame(maxWidth: .infinity).frame(height: DS.controlL)
                            .background(Capsule().fill(Palette.control))
                    }
                }
                VStack(alignment: .leading, spacing: DS.s10) {
                    Text(String(localized: "Проверить на своём сообщении")).font(.headline)
                    TextField(String(localized: "Вставьте текст SMS банка"), text: $sample, axis: .vertical)
                        .lineLimit(2...5)
                        .padding(DS.s12)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.06)))
                    if !sample.isEmpty {
                        if let p = parsed {
                            HStack(spacing: DS.s12) {
                                Image(systemName: p.kind == .income ? "arrow.down.circle.fill" : "arrow.up.circle.fill")
                                    .font(.title2).foregroundStyle(p.kind == .income ? Palette.income : Palette.coral)
                                VStack(alignment: .leading, spacing: DS.s2) {
                                    Text(p.merchant.isEmpty ? String(localized: "Без продавца") : p.merchant).font(.subheadline.weight(.semibold))
                                    Text([p.kind == .income ? String(localized: "Доход") : String(localized: "Расход"), p.card.map { "•• \($0)" }].compactMap { $0 }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(Money.format(p.amount, p.currency ?? d.base)).font(.system(.headline, design: .rounded))
                            }
                            Button(String(localized: "Записать")) {
                                var t = Txn(kind: p.kind, amount: p.amount, currency: p.currency ?? d.base, accountID: d.defaultAccount?.id, merchant: p.merchant, source: .bank)
                                t.categoryID = d.rule(for: p.merchant)?.categoryID ?? d.matchCategory(p.merchant, kind: p.kind)?.id
                                store.save(t, isNew: true)
                                store.show(String(localized: "Записано"))
                                sample = ""
                            }
                            .buttonStyle(.borderedProminent).tint(Palette.control).foregroundStyle(Palette.onControl)
                        } else {
                            Text(String(localized: "Сумму не нашёл. Проверьте, что в тексте есть сумма и валюта, например «12,50 EUR».")).font(.caption).foregroundStyle(Palette.amber)
                        }
                    }
                }
                .card()
                Text(String(localized: "Коды подтверждения и сообщения о балансе Spend пропускает. Текст никуда не отправляется."))
                    .font(.caption).foregroundStyle(Palette.faint)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "SMS банка"))
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .onAppear { if DebugFlags.args.contains("-bank-sample") { sample = "Plata card *4417 12,50 EUR LIDL ROMANIA 26.11.2026 14:05. Sold disponibil 1 240,00 EUR" } }
        #endif
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: DS.s12) {
            Text("\(n)").font(.subheadline.weight(.bold)).foregroundStyle(Palette.onControl).frame(width: 26, height: 26).background(Circle().fill(Palette.control))
            Text(text).font(.subheadline)
        }
    }
}

// MARK: - Итоги года

struct YearRecapView: View {
    @Environment(SpendStore.self) private var store
    @State private var year = Cal.current.component(.year, from: Date())
    @State private var page = 0

    var body: some View {
        let d = store.data
        let r = d.yearRecap(year)
        let years = Array(Set(d.txns.map { Cal.current.component(.year, from: $0.date) } + [year])).sorted()
        VStack(spacing: DS.s14) {
            if years.count > 1 {
                Picker("", selection: $year) { ForEach(years, id: \.self) { Text(String($0)).tag($0) } }
                    .pickerStyle(.segmented).padding(.horizontal, DS.s16)
            }
            TabView(selection: $page) {
                ForEach(Array(cards(r, d).enumerated()), id: \.offset) { i, c in
                    c.padding(.horizontal, DS.s16).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            ShareLink(item: snapshot(r, d), preview: SharePreview(String(localized: "Мой \(String(year)) в Spend"), image: snapshot(r, d))) {
                Label(String(localized: "Поделиться итогами"), systemImage: "square.and.arrow.up")
                    .font(.headline).foregroundStyle(Palette.onControl).frame(maxWidth: .infinity).frame(height: DS.controlL)
                    .background(Capsule().fill(Palette.control))
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s12)
        }
        .navigationTitle(String(localized: "Итоги года"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cards(_ r: YearRecap, _ d: AppData) -> [AnyView] {
        var out: [AnyView] = []
        out.append(AnyView(card(colors: [0x8B5CF6, 0x3B82F6], top: String(localized: "Ваш \(String(r.year))"),
                                big: Money.short(r.spent, d.base), sub: String(localized: "потрачено за \(r.days) дн. · \(r.count) операций"),
                                foot: r.previousSpent > 0 ? (r.spent > r.previousSpent ? String(localized: "На \(Int(((r.spent / r.previousSpent) - 1) * 100))% больше, чем в прошлом году") : String(localized: "На \(Int((1 - r.spent / r.previousSpent) * 100))% меньше, чем в прошлом году")) : nil)))
        if let c = r.topCategory {
            out.append(AnyView(card(colors: [c.0.colorHex, 0x111827], top: String(localized: "Больше всего ушло на"), big: c.0.name,
                                    sub: Money.short(c.1, d.base), foot: r.spent > 0 ? String(localized: "\(Int(c.1 / r.spent * 100))% всех трат") : nil, symbol: c.0.symbol)))
        }
        if let m = r.topMerchant {
            out.append(AnyView(card(colors: [0xF59E0B, 0xEF4444], top: String(localized: "Любимое место"), big: m.name,
                                    sub: String(localized: "\(m.count) визитов · \(Money.short(m.total, d.base))"), foot: nil, symbol: "storefront.fill")))
        }
        if let b = r.biggest {
            out.append(AnyView(card(colors: [0xFF6B5E, 0x7C3AED], top: String(localized: "Самая большая трата"), big: Money.short(d.baseAmount(b), d.base),
                                    sub: d.title(of: b), foot: DayFormat.label(b.date), symbol: "flame.fill")))
        }
        if let busy = r.busiestMonth, let calm = r.calmestMonth {
            out.append(AnyView(card(colors: [0x0EA5E9, 0x22C55E], top: String(localized: "Самый дорогой месяц"), big: monthName(busy.0),
                                    sub: Money.short(busy.1, d.base), foot: String(localized: "Самый спокойный — \(monthName(calm.0)), \(Money.short(calm.1, d.base))"), symbol: "calendar")))
        }
        out.append(AnyView(card(colors: [0x34D399, 0x0F766E], top: r.saved >= 0 ? String(localized: "Сбережено") : String(localized: "Ушло в минус"),
                                big: Money.short(abs(r.saved), d.base),
                                sub: String(localized: "\(r.noSpendDays) дней без трат · \(r.coffeeCount) × кофе"), foot: String(localized: "Spend · \(String(r.year))"), symbol: "leaf.fill")))
        return out
    }

    private func monthName(_ d: Date) -> String {
        let s = d.formatted(.dateTime.month(.wide).locale(AppLocale.locale))
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func card(colors: [UInt32], top: String, big: String, sub: String, foot: String?, symbol: String? = nil) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous)
                .fill(LinearGradient(colors: colors.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing))
            if let symbol {
                Image(systemName: symbol).font(.system(size: DS.fixed(160))).foregroundStyle(.white.opacity(0.12))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing).padding(DS.s20)
            }
            VStack(alignment: .leading, spacing: DS.s10) {
                Text(top).font(.title3.weight(.semibold)).opacity(0.85)
                Spacer()
                Text(big).font(.system(size: DS.fixed(52), weight: .heavy, design: .rounded)).lineLimit(2).minimumScaleFactor(0.4).moneyPrivacy(store.hide)
                Text(sub).font(.title3.weight(.semibold)).moneyPrivacy(store.hide)
                if let foot { Text(foot).font(.subheadline).opacity(0.85) }
            }
            .foregroundStyle(Palette.ink)
            .padding(DS.s32)
        }
        .frame(maxHeight: 520)
    }

    /// Картинка-итог для «Поделиться»: суммы не скрываются только если пользователь сам их не прячет.
    @MainActor
    private func snapshot(_ r: YearRecap, _ d: AppData) -> Image {
        let v = VStack(alignment: .leading, spacing: DS.s14) {
            Text("Spend · \(String(r.year))").font(.title2.weight(.heavy))
            Text(Money.short(r.spent, d.base)).font(.system(size: DS.fixed(64), weight: .heavy, design: .rounded))
            Text(String(localized: "потрачено за \(r.days) дн. · \(r.count) операций")).font(.title3.weight(.semibold))
            if let c = r.topCategory { Text(String(localized: "Больше всего ушло на") + ": " + c.0.name).font(.title3) }
            if let m = r.topMerchant { Text(String(localized: "Любимое место") + ": " + m.name).font(.title3) }
            Text(String(localized: "\(r.noSpendDays) дней без трат · \(r.coffeeCount) × кофе")).font(.title3)
        }
        .foregroundStyle(Palette.ink)
        .padding(DS.s40)
        .frame(width: 500, alignment: .leading)
        .background(LinearGradient(colors: [Color(hex: 0x8B5CF6), Color(hex: 0x3B82F6)], startPoint: .topLeading, endPoint: .bottomTrailing))
        let renderer = ImageRenderer(content: v)
        renderer.scale = 3
        if store.hide { return Image(systemName: "eye.slash") }
        return renderer.uiImage.map { Image(uiImage: $0) } ?? Image(systemName: "chart.bar")
    }
}

// MARK: - Поход в магазин

/// Прошлые походы в магазин — для «Повторить покупки».
struct ShopTrip: Codable, Identifiable, Hashable {
    var id = UUID()
    var date: Date
    var merchant: String
    var items: [CartItem]
    var total: Double { items.reduce(0) { $0 + $1.price * Double($1.qty) } }

    static let key = "shopTrips"
    static func all() -> [ShopTrip] {
        guard let data = UserDefaults(suiteName: SharedStore.appGroup)?.data(forKey: key) else { return [] }
        return (try? JSONDecoder().decode([ShopTrip].self, from: data)) ?? []
    }
    static func add(_ t: ShopTrip) {
        let list = Array(([t] + all()).prefix(20))
        if let data = try? JSONEncoder().encode(list) { UserDefaults(suiteName: SharedStore.appGroup)?.set(data, forKey: key) }
    }
}

struct CartItem: Identifiable, Hashable, Codable {
    var id = UUID()
    var name: String
    var price: Double
    var qty: Int = 1
}

struct ShoppingView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dismiss) private var dismiss
    @State private var items: [CartItem] = []
    @State private var limit: Double?
    @State private var scanning = false
    @State private var manualPrice: Double?
    @State private var manualName = ""
    @State private var merchant = ""
    @State private var past: [ShopTrip] = ShopTrip.all()
    /// Товары, добавленные без цены: цену можно вписать прямо в строке.
    @State private var noPrice: Set<UUID> = []
    @State private var doubtful: CartItem?

    private var total: Double { items.reduce(0) { $0 + $1.price * Double($1.qty) } }

    var body: some View {
        let d = store.data
        let left = limit.map { $0 - total }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                VStack(alignment: .leading, spacing: DS.s6) {
                    Text(String(localized: "В корзине")).font(.subheadline).foregroundStyle(Palette.muted)
                    Text(Money.format(total, d.base)).font(.system(size: DS.fixed(46), weight: .bold, design: .rounded)).contentTransition(.numericText())
                    if let left {
                        ProgressView(value: min(total, limit ?? 0), total: max(limit ?? 1, 0.01)).tint(left < 0 ? Palette.coral : Palette.accent)
                        Text(left < 0 ? String(localized: "Больше лимита на \(Money.format(-left, d.base))") : String(localized: "До лимита \(Money.format(left, d.base))"))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(left < 0 ? Palette.coral : Palette.accent)
                    }
                    if let typical = PriceBook.typical(past) {
                        Text(String(localized: "Обычный поход — \(Money.format(typical, d.base))")).font(.caption).foregroundStyle(Palette.muted)
                            .explained(String(localized: "Медиана ваших прошлых походов: один необычно дорогой или дешёвый поход её не сдвигает."))
                    }
                    if let infl = PriceBook.inflation(past) {
                        Text(infl.pct >= 0 ? String(localized: "Ваша корзина подорожала на \(infl.pct)% (товаров: \(infl.count))")
                             : String(localized: "Ваша корзина подешевела на \(-infl.pct)% (товаров: \(infl.count))"))
                            .font(.caption).foregroundStyle(infl.pct > 0 ? Palette.coral : Palette.income)
                            .explained(String(localized: "Сравниваются первая и последняя цена товаров, которые вы покупали хотя бы дважды. Это ваша личная инфляция, а не официальная."))
                    }
                    let est = PriceBook.estimate(d.settings.shoppingList, in: past)
                    if est.known > 0 && items.isEmpty {
                        Text(String(localized: "Список по прошлым ценам — около \(Money.format(est.sum, d.base)) (известны \(est.known) из \(d.settings.shoppingList.count))"))
                            .font(.caption).foregroundStyle(Palette.muted)
                    }
                    HStack {
                        AmountField(placeholder: String(localized: "Лимит на поход"), value: $limit, currency: d.base)
                        TextField(String(localized: "Магазин"), text: $merchant).multilineTextAlignment(.trailing)
                    }
                    .font(.subheadline)
                }
                .card()

                if DataScannerViewController.isSupported {
                    Button { scanning = true } label: {
                        Label(String(localized: "Сканировать ценник"), systemImage: "barcode.viewfinder")
                            .font(.headline).foregroundStyle(Palette.onControl).frame(maxWidth: .infinity).frame(height: DS.controlL)
                            .background(Capsule().fill(Palette.control))
                    }
                }
                HStack(spacing: DS.s8) {
                    TextField(String(localized: "Товар"), text: $manualName)
                    AmountField(placeholder: String(localized: "Цена"), value: $manualPrice, currency: d.base).frame(width: 110)
                    Button {
                        let p = manualPrice ?? 0
                        guard p > 0 || !manualName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                        let item = CartItem(name: manualName.isEmpty ? String(localized: "Товар") : manualName, price: p)
                        manualName = ""; manualPrice = nil
                        if p == 0 { noPrice.insert(item.id) }
                        if let last = PriceBook.last(item.name, in: past), p > last * 5 { doubtful = item }
                        else { withAnimation(.snappy) { items.insert(item, at: 0) } }
                    } label: { Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Palette.control) }
                    .accessibilityLabel(String(localized: "Добавить"))
                }
                .card(padding: 14, radius: 20)
                if manualName.isEmpty {
                    let counts = Dictionary(grouping: past.flatMap(\.items), by: \.name).mapValues(\.count)
                    let frequent = counts.filter { $0.value >= 2 && !items.map(\.name).contains($0.key) }.sorted { $0.value > $1.value }.prefix(6).map(\.key)
                    if !frequent.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: DS.s8) {
                                ForEach(frequent, id: \.self) { n in
                                    Button {
                                        let item = CartItem(name: n, price: PriceBook.last(n, in: past) ?? 0)
                                        if item.price == 0 { noPrice.insert(item.id) }
                                        withAnimation(.snappy) { items.insert(item, at: 0) }
                                    } label: { Chip(title: n, symbol: "plus") }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .scrollIndicators(.hidden)
                    }
                }
                if manualPrice == nil, let last = PriceBook.last(manualName, in: past) {
                    Button { manualPrice = last } label: {
                        Label(String(localized: "В прошлый раз — \(Money.format(last, d.base))"), systemImage: "clock.arrow.circlepath")
                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                    }
                    .buttonStyle(.plain).padding(.horizontal, DS.s6)
                }

                if !items.isEmpty {
                    VStack(spacing: DS.s12) {
                        ForEach($items) { $it in
                            // На крупном шрифте название уходит на свою строку: иначе его обрезает, а цена переносится.
                            let big = typeSize.isAccessibilitySize
                            let row = big ? AnyLayout(VStackLayout(alignment: .leading, spacing: DS.s6)) : AnyLayout(HStackLayout(spacing: DS.s10))
                            row {
                                VStack(alignment: .leading, spacing: DS.s2) {
                                    TextField(String(localized: "Товар"), text: $it.name).font(.subheadline)
                                    if let last = PriceBook.last(it.name, in: past), abs(it.price - last) >= 0.01 {
                                        Text((it.price > last ? "▲ " : "▼ ") + Money.format(abs(it.price - last), d.base))
                                            .font(.caption2).monospacedDigit().lineLimit(1)
                                            .foregroundStyle(it.price > last ? Palette.coral : Palette.income)
                                            .accessibilityLabel(it.price > last ? String(localized: "+\(Money.format(it.price - last, d.base)) с прошлого раза")
                                                                : String(localized: "−\(Money.format(last - it.price, d.base)) с прошлого раза"))
                                    }
                                }
                                HStack(spacing: DS.s10) {
                                Stepper("× \(it.qty)", value: $it.qty, in: 1...99).fixedSize().font(.caption)
                                if big { Spacer(minLength: 4) }
                                if noPrice.contains(it.id) {
                                    AmountField(placeholder: String(localized: "Цена"), value: Binding(get: { it.price == 0 ? nil : it.price }, set: { it.price = $0 ?? 0 }), currency: d.base).frame(width: 96)
                                } else {
                                Text(Money.format(it.price * Double(it.qty), d.base)).font(.system(.subheadline, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7).frame(minWidth: 70, alignment: .trailing)
                                }
                                Button { withAnimation { items.removeAll { $0.id == it.id } } } label: { Image(systemName: "minus.circle.fill").foregroundStyle(Palette.coral) }
                                    .accessibilityLabel(String(localized: "Удалить"))
                                }
                            }
                        }
                    }
                    .card()
                    if items.contains(where: { $0.price == 0 }) {
                        Label(String(localized: "Без цены: \(items.filter { $0.price == 0 }.count)"), systemImage: "questionmark.circle")
                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber).padding(.horizontal, DS.s6)
                    }
                    PrimaryButton(title: String(localized: "Записать покупку · \(Money.format(total, d.base))")) { finish() }
                } else {
                    Text(String(localized: "Наведите камеру на ценник и нажмите на цену — товар попадёт в корзину. Сумма видна до кассы."))
                        .font(.subheadline).foregroundStyle(Palette.muted).padding(.horizontal, DS.s4)
                }
                ShoppingListCard()
                if !past.isEmpty {
                    Text(String(localized: "Прошлые походы")).font(.headline).padding(.top, DS.s6)
                    ForEach(past.prefix(6)) { p in
                        HStack(spacing: DS.s12) {
                            Image(systemName: "cart.fill").foregroundStyle(Palette.control)
                                .frame(width: DS.iconML, height: DS.iconML).background(IconPlate(tint: Palette.muted))
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(p.merchant.isEmpty ? DayFormat.chip(p.date) : "\(p.merchant) · \(DayFormat.chip(p.date))").font(.subheadline.weight(.semibold))
                                Text(p.items.map(\.name).joined(separator: ", ")).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: DS.s4) {
                                Text(Money.format(p.total, d.base)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                                Button(String(localized: "Повторить")) {
                                    withAnimation { items = p.items.map { CartItem(name: $0.name, price: $0.price, qty: $0.qty) }; merchant = p.merchant }
                                }
                                .font(.caption.weight(.bold)).foregroundStyle(Palette.control)
                            }
                        }
                        .card(padding: 12, radius: 18)
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .onChange(of: items) { _, list in
            LiveShopping.update(total: total, count: list.reduce(0) { $0 + $1.qty }, limit: limit, merchant: merchant, currency: store.data.base)
        }
        .navigationTitle(String(localized: "Поход в магазин"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(String(localized: "Цена намного выше прошлой"), isPresented: Binding(get: { doubtful != nil }, set: { if !$0 { doubtful = nil } })) {
            Button(String(localized: "Добавить как есть")) {
                if let it = doubtful { withAnimation(.snappy) { items.insert(it, at: 0) } }
                doubtful = nil
            }
            Button(String(localized: "Отмена"), role: .cancel) { doubtful = nil }
        } message: {
            if let it = doubtful, let last = PriceBook.last(it.name, in: past) {
                Text(String(localized: "«\(it.name)» в прошлый раз стоил \(Money.format(last, store.data.base)), сейчас \(Money.format(it.price, store.data.base)). Проверьте, нет ли опечатки."))
            }
        }
        .fullScreenCover(isPresented: $scanning) {
            PriceScanner { name, price in
                withAnimation(.snappy) { items.insert(CartItem(name: name, price: price), at: 0) }
            }
            .ignoresSafeArea()
            .overlay(alignment: .topTrailing) {
                GlassButton(symbol: "xmark", size: 48) { scanning = false }.padding(DS.s20)
            }
            .overlay(alignment: .topLeading) { TorchButton().padding(DS.s20) }
            .overlay(alignment: .bottom) {
                Text(String(localized: "В корзине \(items.count) · \(Money.format(total, store.data.base))"))
                    .font(.headline).padding(.horizontal, DS.s20).padding(.vertical, DS.s12)
                    .background(Capsule().fill(.ultraThinMaterial)).padding(.bottom, DS.s40)
            }
        }
        .onAppear {
            limit = limit ?? d.settings.shoppingBudget
            #if DEBUG
            if DebugFlags.args.contains("-shop-sample"), items.isEmpty {
                items = [CartItem(name: "Lapte 1,5%", price: 6.49, qty: 2), CartItem(name: "Paine", price: 3.20), CartItem(name: "Brânză", price: 18.90), CartItem(name: "Mere", price: 8.90)]
                limit = 50; merchant = "Lidl"
                let day = 86_400.0
                past = [ShopTrip(date: Date().addingTimeInterval(-7 * day), merchant: "Lidl", items: [CartItem(name: "Lapte 1,5%", price: 6.19), CartItem(name: "Paine", price: 3.20), CartItem(name: "Mere", price: 9.40), CartItem(name: "Cafea", price: 21.50)]),
                        ShopTrip(date: Date().addingTimeInterval(-14 * day), merchant: "Lidl", items: [CartItem(name: "Brânză", price: 17.90), CartItem(name: "Paine", price: 3.10), CartItem(name: "Oua", price: 12.80)]),
                        ShopTrip(date: Date().addingTimeInterval(-21 * day), merchant: "Lidl", items: [CartItem(name: "Lapte 1,5%", price: 5.99), CartItem(name: "Mere", price: 8.50), CartItem(name: "Ulei", price: 14.20)])]
            }
            #endif
        }
    }

    private func finish() {
        let d = store.data
        var t = Txn(kind: .expense, amount: (total * 100).rounded() / 100, currency: d.base, accountID: d.defaultAccount?.id, merchant: merchant, source: .shopping)
        t.note = items.map { $0.qty > 1 ? "\($0.name) ×\($0.qty)" : $0.name }.joined(separator: ", ")
        t.categoryID = (merchant.isEmpty ? nil : d.rule(for: merchant)?.categoryID ?? d.matchCategory(merchant)?.id) ?? "food"
        store.save(t, isNew: true)
        ShopTrip.add(ShopTrip(date: Date(), merchant: merchant, items: items))
        LiveShopping.end()
        store.updateSettings { $0.shoppingBudget = limit }
        store.show(String(localized: "Покупка записана"))
        items = []
        dismiss()
    }
}

/// Живой сканер текста: нажатие на ценник добавляет цену. Только на iPhone с камерой.
struct PriceScanner: UIViewControllerRepresentable {
    var onPick: (String, Double) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.text()], qualityLevel: .balanced, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }
    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onPick: (String, Double) -> Void
        private var all: [RecognizedItem] = []
        init(onPick: @escaping (String, Double) -> Void) { self.onPick = onPick }

        func dataScanner(_ scanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) { all = allItems }
        func dataScanner(_ scanner: DataScannerViewController, didUpdate updatedItems: [RecognizedItem], allItems: [RecognizedItem]) { all = allItems }
        func dataScanner(_ scanner: DataScannerViewController, didRemove removedItems: [RecognizedItem], allItems: [RecognizedItem]) { all = allItems }

        func dataScanner(_ scanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            guard case .text(let t) = item else { return }
            let text = t.transcript
            guard let price = ReceiptParser.amounts(in: text).last ?? AmountParser.parse(text), price > 0 else { return }
            var name = text.replacingOccurrences(of: #"[\d.,]+\s*(lei|ron|eur|€|\$|£)?"#, with: "", options: [.regularExpression, .caseInsensitive])
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            // Название обычно в соседнем блоке над ценой.
            if name.filter(\.isLetter).count < 2 {
                let top = item.bounds.topLeft.y
                let above = all.compactMap { r -> (String, CGFloat)? in
                    guard r.id != item.id, case .text(let o) = r, r.bounds.bottomLeft.y <= top + 4 else { return nil }
                    let s = o.transcript.trimmingCharacters(in: .whitespaces)
                    return s.filter(\.isLetter).count >= 3 ? (s, top - r.bounds.bottomLeft.y) : nil
                }
                name = above.min { $0.1 < $1.1 }?.0 ?? String(localized: "Товар")
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onPick(String(name.prefix(40)), price)
        }
    }
}

// MARK: - Семья

struct FamilyView: View {
    @Environment(SpendStore.self) private var store
    @State private var name = ""
    @State private var myName = ""
    @State private var share: CKShare?
    @State private var working = false
    @State private var error: String?

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                if !d.family.enabled {
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Image(systemName: "person.2.fill").font(.system(.largeTitle)).foregroundStyle(Palette.violet)
                        Text(String(localized: "Общие траты семьи")).font(.title3.weight(.bold))
                        Text(String(localized: "Создайте семью и пригласите близких по ссылке. Траты, отмеченные «В семью», видны всем участникам — через ваш iCloud, без серверов Spend. Остальное остаётся личным."))
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }
                    .card()
                    VStack(spacing: DS.s12) {
                        TextField(String(localized: "Название, например «Дом»"), text: $name)
                        Divider()
                        TextField(String(localized: "Как вас подписывать"), text: $myName)
                    }
                    .card()
                    PrimaryButton(title: working ? String(localized: "Создаю…") : String(localized: "Создать семью и пригласить")) { create() }
                        .disabled(working || name.trimmingCharacters(in: .whitespaces).isEmpty)
                    Text(String(localized: "Получили приглашение? Просто откройте ссылку на этом iPhone — Spend подключится сам."))
                        .font(.caption).foregroundStyle(Palette.faint)
                } else {
                    familyHome(d)
                }
                if let error { Text(error).font(.caption).foregroundStyle(Palette.coral) }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .navigationTitle(String(localized: "Семья"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refreshFamily() }
        .sheet(item: Binding(get: { share.map(ShareBox.init) }, set: { share = $0?.share })) { box in
            CloudShareSheet(share: box.share, container: FamilySync.shared.cloudContainer()).ignoresSafeArea()
        }
        .task { if d.family.enabled { await store.refreshFamily() } }
        .onAppear { myName = d.family.myName.isEmpty ? UIDevice.current.name : d.family.myName }
    }

    private struct ShareBox: Identifiable { let share: CKShare; var id: ObjectIdentifier { ObjectIdentifier(share) } }

    @ViewBuilder
    private func familyHome(_ d: AppData) -> some View {
        let monthStart = Cal.current.date(from: Cal.current.dateComponents([.year, .month], from: Date())) ?? Date()
        let mine = d.txns.filter { $0.shared == true && $0.kind == .expense && $0.date >= monthStart }
        let others = d.familyFeed.filter { $0.kind == .expense && $0.date >= monthStart }
        let me = d.family.myName.isEmpty ? String(localized: "Я") : d.family.myName
        let byPerson: [String: Double] = {
            var m: [String: Double] = [:]
            for t in mine { m[me, default: 0] += d.baseAmount(t) }
            for t in others { m[t.author.isEmpty ? "?" : t.author, default: 0] += d.convert(t.amount, from: t.currency, to: d.base) }
            return m
        }()
        let total = byPerson.values.reduce(0, +)
        VStack(alignment: .leading, spacing: DS.s10) {
            HStack {
                Text(d.family.name).font(.title3.weight(.bold))
                Spacer()
                Text(String(localized: "Мест: \(max(1, byPerson.count)) из 6")).font(.caption.weight(.semibold)).foregroundStyle(Palette.violet)
                    .padding(.horizontal, DS.s8).padding(.vertical, DS.s4).background(Capsule().fill(Palette.violet.opacity(0.15)))
            }
            Text(String(localized: "Общие траты в этом месяце")).font(.caption).foregroundStyle(Palette.muted)
            Text(Money.format(total, d.base)).font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).moneyPrivacy(store.hide)
            ForEach(byPerson.sorted { $0.value > $1.value }, id: \.key) { p in
                HStack {
                    Text(String(p.key.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                        .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.violet))
                    Text(p.key)
                    Spacer()
                    Text(Money.format(p.value, d.base)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                    Text("\(total > 0 ? Int((p.value / total * 100).rounded()) : 0)%").font(.caption).foregroundStyle(Palette.muted).frame(width: 40, alignment: .trailing)
                }
            }
        }
        .card()
        if byPerson.count > 1, total > 0 {
            let fair = total / Double(byPerson.count)
            let balances = byPerson.map { ($0.key, $0.value - fair) }
            VStack(alignment: .leading, spacing: DS.s10) {
                Label(String(localized: "Поровну"), systemImage: "equal.circle.fill").font(.headline)
                Text(String(localized: "Справедливая доля каждого — \(Money.format(fair, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                ForEach(FairShare.settle(balances), id: \.self) { s in
                    HStack {
                        Text(s.from).font(.subheadline.weight(.semibold))
                        Image(systemName: "arrow.right").font(.caption).foregroundStyle(Palette.muted)
                        Text(s.to).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(Money.format(s.amount, d.base)).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Palette.amber).moneyPrivacy(store.hide)
                    }
                }
                if FairShare.settle(balances).isEmpty {
                    Text(String(localized: "Всё ровно — никто никому не должен")).font(.subheadline).foregroundStyle(Palette.income)
                }
            }
            .card()
        }
        HStack(spacing: DS.s10) {
            if d.family.isOwner {
                Button { invite() } label: { Label(String(localized: "Пригласить"), systemImage: "person.badge.plus") }
                    .buttonStyle(.bordered).tint(Palette.control)
            }
            Button { Task { await store.refreshFamily() } } label: { Label(String(localized: "Обновить"), systemImage: "arrow.clockwise") }
                .buttonStyle(.bordered)
        }
        Toggle(String(localized: "Новые траты — сразу в семью"), isOn: Binding(get: { d.family.shareByDefault }, set: { v in store.change { $0.family.shareByDefault = v } }))
            .card(padding: 14, radius: 20)
        let feed: [(id: UUID, who: String, title: String, amount: Double, currency: String, date: Date)] =
            (mine.map { ($0.id, me, d.title(of: $0), $0.amount, $0.currency, $0.date) } + others.map { ($0.id, $0.author, $0.title, $0.amount, $0.currency, $0.date) })
            .sorted { $0.date > $1.date }
        if !feed.isEmpty {
            VStack(alignment: .leading, spacing: DS.s12) {
                Text(String(localized: "Лента семьи")).font(.headline)
                ForEach(feed.prefix(40), id: \.id) { f in
                    HStack {
                        VStack(alignment: .leading, spacing: DS.s2) {
                            Text(f.title).font(.subheadline.weight(.semibold))
                            Text("\(f.who) · \(DayFormat.chip(f.date))").font(.caption).foregroundStyle(Palette.muted)
                        }
                        Spacer()
                        Text("−" + Money.format(f.amount, f.currency)).font(.system(.subheadline, design: .rounded).weight(.semibold)).moneyPrivacy(store.hide)
                    }
                }
            }
            .card()
        } else {
            Text(String(localized: "Отметьте трату «В семью» на экране ввода — она появится здесь у всех.")).font(.caption).foregroundStyle(Palette.muted)
        }
        if let s = d.family.lastSync { Text(String(localized: "Обновлено \(DayFormat.chip(s))")).font(.caption2).foregroundStyle(Palette.faint) }
        Button(d.family.isOwner ? String(localized: "Удалить семью") : String(localized: "Выйти из семьи"), role: .destructive) {
            Task {
                await FamilySync.shared.leave()
                store.change { $0.family = FamilyState(); $0.familyFeed = [] }
            }
        }
        .padding(.top, DS.s8)
    }

    private func create() {
        working = true; error = nil
        Task {
            do {
                let s = try await FamilySync.shared.createSpace(name: name)
                store.change { d in
                    d.family = FamilyState(enabled: true, name: name, myName: myName, isOwner: true, shareByDefault: false, lastSync: Date())
                }
                share = s
            } catch {
                self.error = error.localizedDescription
            }
            working = false
        }
    }

    private func invite() {
        Task {
            do {
                if let s = try await FamilySync.shared.existingShare() { share = s }
                else { share = try await FamilySync.shared.createSpace(name: store.data.family.name) }
            }
            catch { self.error = error.localizedDescription }
        }
    }
}

// MARK: - Общее

@ViewBuilder
func emptyState(_ symbol: String, _ title: String, _ text: String) -> some View {
    VStack(spacing: DS.s10) {
        Image(systemName: symbol).font(.system(size: DS.fixed(38))).foregroundStyle(Palette.violet).bounceOnAppear()
        Text(title).font(.title3.weight(.bold))
        Text(text).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity).padding(.vertical, DS.s32)
}

/// Кто кому сколько перевести, чтобы траты разделились поровну.
enum FairShare {
    struct Move: Hashable { var from: String; var to: String; var amount: Double }
    static func settle(_ balances: [(String, Double)]) -> [Move] {
        var debt = balances.filter { $0.1 < -0.5 }.map { ($0.0, -$0.1) }.sorted { $0.1 > $1.1 }
        var cred = balances.filter { $0.1 > 0.5 }.sorted { $0.1 > $1.1 }
        var out: [Move] = []
        var i = 0, j = 0
        while i < debt.count && j < cred.count {
            let x = min(debt[i].1, cred[j].1)
            out.append(Move(from: debt[i].0, to: cred[j].0, amount: x))
            debt[i].1 -= x; cred[j].1 -= x
            if debt[i].1 < 0.5 { i += 1 }
            if cred[j].1 < 0.5 { j += 1 }
        }
        return out
    }
}
