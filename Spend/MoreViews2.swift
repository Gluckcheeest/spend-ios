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
        .backdrop(Palette.amber)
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
                        ForEach(g.items) { t in TxnLink(id: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.amber)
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
    @Namespace private var zoom
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    /// Открыт отдельным листом (из режима поездки) — нужен крестик, кнопки «назад» там нет.
    var showClose = false
    @State private var editing: Trip?
    @State private var adding = false

    var body: some View {
        let d = store.data
        let sorted = d.trips.sorted { $0.start > $1.start }
        ScrollView {
            VStack(spacing: DS.s12) {
                if !d.trips.isEmpty { travelYear(d) }
                if d.trips.isEmpty {
                    emptyState("airplane", String(localized: "Поездки"), String(localized: "Создайте поездку с датами и бюджетом — пока она идёт, все траты попадут в неё сами, а на карте будет видно, где вы платили."))
                }
                // Поездки по времени: что идёт сейчас, что впереди и где уже были.
                let now = Date()
                let groups: [(String, [Trip])] = [
                    (String(localized: "Сейчас"), sorted.filter(\.isActive)),
                    (String(localized: "Впереди"), Array(sorted.filter { !$0.isActive && $0.start > now }.reversed())),
                    (String(localized: "Были"), sorted.filter { !$0.isActive && $0.start <= now })
                ]
                ForEach(groups, id: \.0) { g in
                    if !g.1.isEmpty {
                        HStack {
                            Text(g.0).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(verbatim: "\(g.1.count)").font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                        }
                        .padding(.top, DS.s8).padding(.horizontal, DS.s4)
                        ForEach(g.1) { trip in
                            NavigationLink { TripDetailView(tripID: trip.id) } label: { tripCard(trip, d) }.buttonStyle(PressStyle())
                                .matchedTransitionSource(id: trip.id, in: zoom)
                                .contextMenu {
                                    if !trip.isActive, trip.end < Date() {
                                        Button { store.planAgain(trip) } label: { Label(String(localized: "Запланировать снова"), systemImage: "arrow.clockwise") }
                                    }
                                }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.cyan)
        .onAppear { removeDuplicateTrips() }
        .navigationTitle(String(localized: "Поездки"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if showClose {
                ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text(String(localized: "Закрыть"))) } }
            }
            ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text(String(localized: "Новая поездка"))) } }
        }
        .sheet(isPresented: $adding) { TripEditor(trip: nil).environment(store) }
    }

    /// Год путешествий: сколько поездок, дней и денег, и все места на одной карте.
    private func travelYear(_ d: AppData) -> some View {
        let cal = Cal.current
        let year = cal.component(.year, from: Date())
        let trips = d.trips.filter { cal.component(.year, from: $0.start) == year }
        let ids = Set(trips.map(\.id))
        // Та же сумма, что на карточках поездок: по каждой поездке в её валюте, затем в основную.
        let spent = trips.reduce(0) { $0 + d.convert(d.spent(on: $1), from: $1.currency, to: d.base) }
        let days = trips.reduce(0) { $0 + max(1, (cal.dateComponents([.day], from: cal.startOfDay(for: $1.start), to: cal.startOfDay(for: $1.end)).day ?? 0) + 1) }
        let pins = d.txns.filter { t in
            guard let id = t.tripID, ids.contains(id), t.kind == .expense, let la = t.latitude, let lo = t.longitude else { return false }
            return abs(la) > 0.0001 || abs(lo) > 0.0001
        }
        return VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Год путешествий · \(String(year))")).font(.headline)
            let countries = Set(d.trips.compactMap(\.country))
            if !countries.isEmpty {
                HStack(spacing: DS.s6) {
                    Text(countries.sorted().map(Countries.flag).joined(separator: " ")).lineLimit(1)
                    Spacer()
                    Text(verbatim: "\(countries.count) \(plural(countries.count, String(localized: "страна"), String(localized: "страны"), String(localized: "стран"))) · " + String(localized: "\((Double(countries.count) / 195).formatted(.percent.precision(.fractionLength(0...1)))) мира"))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                }
            }
            HStack(spacing: DS.s10) {
                yearCell("\(trips.count)", String(localized: "поездок"))
                yearCell("\(days)", String(localized: "дней в пути"))
                yearCell(Money.short(spent, d.base), String(localized: "потрачено"))
            }
            TripsMap(trips: trips, pins: pins)
                .frame(height: DS.chart)
                .clipShape(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
        }
        .card()
    }

    /// Одинаковые поездки (то же имя и даты) без единой траты — следы двойного сохранения. Оставляем одну.
    private func removeDuplicateTrips() {
        let d = store.data
        let cal = Cal.current
        var seen = Set<String>()
        var extra: [UUID] = []
        for t in d.trips.sorted(by: { d.txns(of: $0).count > d.txns(of: $1).count }) {
            let key = "\(t.name.lowercased())|\(cal.startOfDay(for: t.start).timeIntervalSince1970)|\(cal.startOfDay(for: t.end).timeIntervalSince1970)"
            if seen.contains(key), d.txns(of: t).isEmpty { extra.append(t.id) } else { seen.insert(key) }
        }
        guard !extra.isEmpty else { return }
        store.change { $0.trips.removeAll { extra.contains($0.id) } }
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

    /// Карточка-талон: слева корешок с флагом за пунктиром, справа место, даты, статус и бюджет.
    private func tripCard(_ trip: Trip, _ d: AppData) -> some View {
        let spent = d.spent(on: trip)
        let cal = Cal.current
        let untilStart = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: trip.start)).day ?? 0
        let status: (String, Color) = trip.isActive ? (String(localized: "Идёт"), Palette.income)
            : untilStart > 0 ? (String(localized: "через \(untilStart) дн."), Palette.sky)
            : (String(localized: "Завершена"), Palette.muted)
        return HStack(spacing: 0) {
            VStack(spacing: DS.s4) {
                Text(trip.country.map(Countries.flag) ?? trip.emoji).font(.system(size: 34))
                Text(trip.start.formatted(.dateTime.month(.abbreviated))).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted).textCase(.uppercase)
            }
            .frame(width: 72)
            .padding(.vertical, DS.s14)
            Rectangle().fill(Palette.ink.opacity(0.15)).frame(width: 1)
                .mask(VStack(spacing: 3) { ForEach(0..<14, id: \.self) { _ in Rectangle().frame(height: 4) } })
                .padding(.vertical, DS.s10)
            VStack(alignment: .leading, spacing: DS.s8) {
                HStack(alignment: .firstTextBaseline) {
                    Text(trip.name).font(.headline).foregroundStyle(Palette.ink).lineLimit(1)
                    Spacer(minLength: DS.s6)
                    StatusPill(text: status.0, tint: status.1, live: trip.isActive)
                }
                Text(String(localized: "\(DayFormat.dayMonth(trip.start)) – \(DayFormat.dayMonth(trip.end)) · \(trip.dayCount) дн."))
                    .font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                HStack(alignment: .firstTextBaseline) {
                    Text(Money.format(spent, trip.currency)).font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                        .foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                    if let b = trip.budget, b > 0 {
                        Text(String(localized: "из \(Money.short(b, trip.currency))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    Spacer()
                }
                if let b = trip.budget, b > 0 {
                    RulerBar(fraction: min(spent, b) / max(b, 0.0001)).tint(spent > b ? Palette.coral : Palette.sky)
                }
            }
            .padding(DS.s14)
        }
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(status.1.opacity(trip.isActive ? 0.4 : 0.1)))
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
            let pins = list.filter { t in
                guard let la = t.latitude, let lo = t.longitude else { return false }
                return abs(la) > 0.0001 || abs(lo) > 0.0001
            }
            let byCat = Dictionary(grouping: list.filter { $0.kind == .expense }) { d.topCategory($0.categoryID)?.id ?? "" }
                .map { (d.category($0.key), $0.value.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: trip.currency) }) }
                .sorted { $0.1 > $1.1 }
            let spent = d.spent(on: trip)
            let days = max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: trip.start), to: Cal.current.startOfDay(for: min(Date(), trip.end))).day ?? 0) + 1)
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s14) {
                    let done = trip.end < Cal.current.startOfDay(for: Date()) || trip.finishedAt != nil
                    TripTicket(name: trip.name, emoji: trip.emoji, country: trip.country, start: trip.start, end: trip.end,
                               currency: trip.currency, budget: trip.budget, spent: done ? nil : spent)
                    if !done {
                        Text(String(localized: "≈ \(Money.short(spent / Double(days), trip.currency)) в день")).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                            .padding(.horizontal, DS.s4)
                    }
                    if done { TripSummaryCard(trip: trip, showHeader: false) }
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
                            ForEach(g.items) { t in TxnLink(id: t.id) { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t) }
                        }
                        .card()
                    }
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
            }
            .backdrop(Palette.cyan)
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
    @State private var saved = false
    @State private var country: String?

    @State private var pastSpent: Double?
    @State private var askDelete = false

    private let emojis = ["✈️", "🏖️", "🏔️", "🚗", "🚆", "🏙️", "🎿", "⛺️", "🗺️", "🎡"]

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                TripTicket(name: name, emoji: emoji, country: country, start: start, end: end, currency: currency, budget: budget, shadow: false)
                    .padding(.vertical, DS.s4)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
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
                    IconField(symbol: "mappin.and.ellipse") { TextField(String(localized: "Куда"), text: $name) }
                    Picker(String(localized: "Страна"), selection: $country) {
                        Text(String(localized: "Не выбрана")).tag(String?.none)
                        ForEach(Countries.all, id: \.self) { c in Text("\(Countries.flag(c)) \(Countries.name(c))").tag(Optional(c)) }
                    }
                    DatePicker(String(localized: "С"), selection: $start, displayedComponents: .date)
                    DatePicker(String(localized: "По"), selection: $end, in: start..., displayedComponents: .date)
                }
                Section {
                    HStack {
                        AmountField(placeholder: String(localized: "Бюджет (необязательно)"), value: $budget, currency: currency, showsSymbol: false)
                        if store.data.goals.contains(where: { $0.saved > 0 }) {
                            Menu {
                                ForEach(store.data.goals.filter { $0.saved > 0 }) { g in
                                    Button { budget = (store.data.convert(g.saved, from: g.currency, to: currency) * 100).rounded() / 100 } label: {
                                        Label(g.name + " · " + Money.format(g.saved, g.currency), systemImage: g.symbol)
                                    }
                                }
                            } label: {
                                // Только значок: подпись переносилась на две строки и теснила сумму.
                                Image(systemName: "target").font(.body.weight(.semibold)).foregroundStyle(Palette.accent)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(Palette.accent.opacity(0.14)))
                            }
                            .accessibilityLabel(String(localized: "Взять из цели"))
                        }
                        Picker("", selection: $currency) {
                            CurrencyPickerItems(current: currency, data: d)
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
                        Button(String(localized: "Удалить поездку"), role: .destructive) { askDelete = true }
                            .confirmationDialog(String(localized: "Удалить «\(trip.name)»?"), isPresented: $askDelete, titleVisibility: .visible) {
                                Button(String(localized: "Удалить"), role: .destructive) {
                                    store.change { dd in
                                        dd.trips.removeAll { $0.id == trip.id }
                                        for i in dd.txns.indices where dd.txns[i].tripID == trip.id { dd.txns[i].tripID = nil }
                                        dd.log(.deleted, type: String(localized: "Поездка"), title: trip.name, symbol: "airplane", color: 0x38BDF8)
                                    }
                                    dismiss()
                                }
                            } message: {
                                Text(String(localized: "Траты останутся в истории, но без поездки."))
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
        // Двойное касание «Готово» не должно создавать вторую такую же поездку.
        guard !saved else { return }
        saved = true
        // Правим копию существующей поездки, чтобы не терять точку на карте, паузу и отметку о завершении.
        var t = trip ?? Trip(name: "", start: start, end: end, currency: currency)
        t.name = name.trimmingCharacters(in: .whitespaces); t.emoji = emoji; t.start = start; t.end = end
        t.budget = budget; t.currency = currency; t.autoAssign = autoAssign; t.country = country
        // Даты сдвинули в будущее — значит, поездку снова ждут.
        if let f = t.finishedAt, end > f { t.finishedAt = nil }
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
    @State private var padDebt: Debt?
    @State private var expanded: Set<String> = []
    @State private var viewing: Debt?
    /// Фильтр: 0 — все, 1 — мне должны, 2 — я должен.
    @State private var side = 0

    var body: some View {
        let d = store.data
        let t = d.debtTotals
        let open = d.debts.filter { !$0.closed && (side == 0 || $0.iOwe == (side == 2)) }.sorted { ($0.due ?? .distantFuture) < ($1.due ?? .distantFuture) }
        let closed = d.debts.filter(\.closed)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s12) {
                if !d.debts.isEmpty { DebtHero(debts: d.debts) }
                if !d.debtNets.isEmpty { DebtNetCard(nets: d.debtNets) }
                if d.debts.isEmpty {
                    emptyState("person.2.fill", String(localized: "Долги"), String(localized: "Записывайте, кто кому должен: сумма, срок и частичные возвраты. Embera напомнит в срок."))
                }
                // Один человек — одна строка: долги в одну сторону складываются, раскрываются касанием.
                let groups = Dictionary(grouping: open) { "\($0.person.trimmingCharacters(in: .whitespaces).lowercased())|\($0.iOwe)" }
                let keys = groups.keys.sorted {
                    let a = groups[$0]?.first, b = groups[$1]?.first
                    if a?.iOwe != b?.iOwe { return a?.iOwe == false }
                    return (a?.person ?? "") < (b?.person ?? "")
                }
                ForEach(keys, id: \.self) { key in
                    let iOwe = groups[key]?.first?.iOwe ?? false
                    if key == keys.first(where: { groups[$0]?.first?.iOwe == iOwe }) {
                        HStack {
                            Text(iOwe ? String(localized: "Я должен") : String(localized: "Мне должны")).font(.title3.weight(.semibold)).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(Money.format(iOwe ? t.iOwe : t.owedToMe, d.base)).font(.subheadline.weight(.medium)).monospacedDigit()
                                .foregroundStyle(iOwe ? Palette.coral : Palette.income).moneyPrivacy(store.hide)
                        }
                        .padding(.top, DS.s8)
                    }
                    let list = groups[key] ?? []
                    if list.count == 1, let debt = list.first {
                        Button { viewing = debt } label: { row(debt, d) }.buttonStyle(.plain)
                            .contextMenu { debtMenu(debt) }
                    } else if let first = list.first {
                        VStack(spacing: DS.s8) {
                            Button { withAnimation(.snappy) { if expanded.contains(key) { expanded.remove(key) } else { expanded.insert(key) } } } label: {
                                groupRow(first, list, d, open: expanded.contains(key))
                            }
                            .buttonStyle(.plain)
                            .contextMenu { debtMenu(first) }
                            if expanded.contains(key) {
                                ForEach(list) { debt in
                                    Button { viewing = debt } label: { row(debt, d) }.buttonStyle(.plain)
                                        .padding(.leading, DS.s16)
                                        .contextMenu { debtMenu(debt) }
                                        .transition(.opacity.combined(with: .move(edge: .top)))
                                }
                            }
                        }
                    }
                }
                if !closed.isEmpty {
                    Button(showClosed ? String(localized: "Скрыть закрытые") : String(localized: "Закрытые · \(closed.count)")) { withAnimation { showClosed.toggle() } }
                        .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).padding(.top, DS.s6)
                    if showClosed { ForEach(closed) { debt in Button { viewing = debt } label: { row(debt, d).opacity(0.5) }.buttonStyle(.plain) } }
                }
                Button { adding = true } label: {
                    Label(String(localized: "Новый долг"), systemImage: "plus")
                        .font(.headline).foregroundStyle(Palette.onInk)
                        .frame(maxWidth: .infinity).frame(minHeight: 52)
                        .background(Capsule().fill(Palette.ink))
                }
                .buttonStyle(PressStyle()).padding(.top, DS.s6)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.coral)
        .navigationTitle(String(localized: "Долги"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Menu {
                    Picker(selection: $side.animation(.snappy)) {
                        Label(String(localized: "Все долги"), systemImage: "person.2").tag(0)
                        Label(String(localized: "Мне должны"), systemImage: "arrow.down.left").tag(1)
                        Label(String(localized: "Я должен"), systemImage: "arrow.up.right").tag(2)
                    } label: { Text(String(localized: "Показать")) }
                } label: {
                    Image(systemName: side == 0 ? "line.3.horizontal.decrease" : "line.3.horizontal.decrease.circle.fill")
                        .accessibilityLabel(Text(String(localized: "Показать")))
                }
                Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) }
            }
        }
        .sheet(item: $viewing) { debt in DebtDetail(id: debt.id).environment(store) }
        .sheet(isPresented: $adding) { DebtEditor(debt: nil).environment(store) }
        .sheet(item: $editing) { debt in DebtEditor(debt: debt).environment(store) }
        .sheet(item: $padDebt) { debt in DebtPad(debt: debt).environment(store) }
        .onAppear { if DebugFlags.args.contains("-debt-pad") { padDebt = store.data.debts.first { !$0.closed } } }
    }

    @ViewBuilder private func debtMenu(_ debt: Debt) -> some View {
        Button { padDebt = debt } label: { Label(String(localized: "Вернули часть или изменить сумму"), systemImage: "plusminus.circle") }
        Button { store.settleAll(person: debt.person) } label: { Label(String(localized: "Закрыть все долги: \(debt.person)"), systemImage: "checkmark.circle") }
    }

    private func groupRow(_ first: Debt, _ list: [Debt], _ d: AppData, open: Bool) -> some View {
        let tint = first.iOwe ? Palette.coral : Palette.income
        let sameCurrency = Set(list.map(\.currency)).count == 1
        let cur = sameCurrency ? first.currency : d.base
        let left = list.reduce(0) { $0 + (sameCurrency ? $1.left : d.convert($1.left, from: $1.currency, to: d.base)) }
        return HStack(spacing: DS.s12) {
            Text(String(first.person.prefix(1)).uppercased()).font(.headline).foregroundStyle(tint)
                .frame(width: 44, height: 44).background(Circle().fill(tint.opacity(0.18)))
                .overlay(alignment: .bottomTrailing) {
                    Text(verbatim: "\(list.count)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 18, height: 18).background(Circle().fill(tint))
                        .overlay(Circle().strokeBorder(Palette.card, lineWidth: 2)).offset(x: 4, y: 4)
                }
            VStack(alignment: .leading, spacing: DS.s2) {
                Text(first.person).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                Text((first.iOwe ? String(localized: "я должен") : String(localized: "должен мне")) + " · " + String(localized: "Долгов: \(list.count)"))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(Money.format(left, cur)).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(tint).moneyPrivacy(store.hide)
            Image(systemName: "chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.faint)
                .rotationEffect(.degrees(open ? 180 : 0))
        }
        .card(padding: 14, radius: 22)
    }

    private func total(_ title: String, _ v: Double, _ c: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(c)
            Text(Money.format(v, store.data.base)).font(.system(.title3, design: .rounded).weight(.bold)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 14, radius: 22, tint: c)
    }

    private func row(_ debt: Debt, _ d: AppData) -> some View {
        HStack(spacing: DS.s12) {
            // Кольцо вокруг буквы — сколько уже вернули.
            ZStack {
                Circle().fill((debt.iOwe ? Palette.coral : Palette.income).opacity(0.18))
                ProgressRing(progress: debt.amount > 0 ? debt.repaid / debt.amount : 0, lineWidth: 3, tint: debt.iOwe ? Palette.coral : Palette.income)
                Text(String(debt.person.prefix(1)).uppercased())
                    .font(.headline).foregroundStyle(debt.iOwe ? Palette.coral : Palette.income)
                Image(systemName: debt.iOwe ? "arrow.up.right" : "arrow.down.left")
                    .font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 18, height: 18).background(Circle().fill(debt.iOwe ? Palette.coral : Palette.income))
                    .overlay(Circle().strokeBorder(Palette.card, lineWidth: 2))
                    .offset(x: 16, y: 16)
            }
            .frame(width: 44, height: 44)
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
    @State private var padOpen = false
    @State private var amountPad = false
    @State private var askDelete = false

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

    private var tint: Color { iOwe ? Palette.coral : Palette.income }

    private var knownPeople: [String] {
        var out: [String] = []
        for p in store.data.debts.sorted(by: { $0.date > $1.date }).map(\.person) where !p.isEmpty && !out.contains(p) { out.append(p) }
        return Array(out.prefix(8))
    }

    private var initials: String {
        let parts = person.split(separator: " ").prefix(2)
        return parts.map { String($0.prefix(1)).uppercased() }.joined()
    }

    /// Шапка: аватар человека в цвете направления, крупная сумма (нажатие — клавиатура) и смысл одной строкой.
    private var debtHero: some View {
        let a = amount ?? 0
        return Section {
            VStack(spacing: DS.s12) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [tint.mix(with: .white, by: 0.2), tint], startPoint: .top, endPoint: .bottom))
                    if initials.isEmpty {
                        Image(systemName: "person.fill").font(.system(size: DS.fixed(38), weight: .semibold)).foregroundStyle(.white.opacity(0.95))
                    } else {
                        Text(initials).font(.system(size: DS.fixed(36), weight: .bold, design: .rounded)).foregroundStyle(.white)
                            .contentTransition(.interpolate)
                    }
                }
                .frame(width: 96, height: 96)
                .background(Circle().fill(tint.opacity(0.35)).blur(radius: 24).scaleEffect(1.2))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: iOwe ? "arrow.up.right" : "arrow.down.left")
                        .font(.footnote.weight(.bold)).foregroundStyle(tint)
                        .frame(width: 32, height: 32).background(Circle().fill(Palette.card))
                        .overlay(Circle().strokeBorder(tint.opacity(0.35), lineWidth: 1))
                        .offset(x: 4, y: 4)
                        .contentTransition(.symbolEffect(.replace))
                }
                .padding(.top, DS.s24)
                Text(person.isEmpty ? String(localized: "Кто-то") : person)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(person.isEmpty ? Palette.faint : Palette.ink)
                    .lineLimit(1).minimumScaleFactor(0.7)
                Button { amountPad = true } label: {
                    if a > 0 {
                        Text(Money.format(a, currency))
                            .font(.system(size: DS.fixed(38), weight: .bold, design: .rounded)).monospacedDigit()
                            .foregroundStyle(tint).contentTransition(.numericText(value: a))
                            .lineLimit(1).minimumScaleFactor(0.5)
                    } else {
                        Label(String(localized: "Указать сумму"), systemImage: "plus")
                            .font(.headline).foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s16).frame(height: 40).glass(Capsule())
                    }
                }
                .buttonStyle(PressStyle())
                Text(iOwe ? String(localized: "Вы должны вернуть") : String(localized: "Вам должны вернуть"))
                    .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s12).frame(height: 30)
                    .background(Capsule().fill(Palette.ink.opacity(0.06)))
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, DS.s4)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .animation(.snappy, value: a)
            .animation(.snappy, value: iOwe)
            .sheet(isPresented: $amountPad) {
                SubAmountPad(amount: Binding(get: { amount ?? 0 }, set: { amount = $0 > 0 ? $0 : nil }), currency: $currency, rate: 0)
                    .environment(store)
                    .presentationDetents([.height(600), .large])
                    .themedSheet(tint)
            }
        }
    }

    var body: some View {
        let d = store.data
        NavigationStack {
            SpendForm {
                debtHero
                Section {
                    Segments(selection: $iOwe.animation(.snappy), items: [(false, String(localized: "Мне должны")), (true, String(localized: "Я должен"))])
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }
                if debt == nil {
                    Section {
                        IconField(symbol: "sparkles", tint: Palette.violet) {
                        TextField(String(localized: "Одной фразой: «Андрей должен мне 50»"), text: $phrase)
                            .onChange(of: phrase) { _, text in
                                guard let p = DebtPhrase.parse(text) else { return }
                                if let dir = p.iOwe { iOwe = dir }
                                if !p.person.isEmpty { person = p.person }
                                if let a = p.amount { amount = a }
                            }
                        }
                    }
                }
                Section {
                    IconField(symbol: "person.fill") { TextField(String(localized: "Кто"), text: $person) }
                    IconField(symbol: "text.alignleft") { TextField(String(localized: "За что (необязательно)"), text: $note) }
                } footer: {
                    // Люди из прошлых долгов — одним касанием, без набора имени заново.
                    let known = knownPeople
                    if debt == nil && !known.isEmpty && person.isEmpty {
                        ScrollView(.horizontal) {
                            HStack(spacing: DS.s8) {
                                ForEach(known, id: \.self) { n in
                                    Button { withAnimation(.snappy) { person = n } } label: {
                                        HStack(spacing: DS.s6) {
                                            Text(String(n.prefix(1)).uppercased()).font(.caption.weight(.bold)).foregroundStyle(.white)
                                                .frame(width: 22, height: 22).background(Circle().fill(tint))
                                            Text(n).font(.subheadline.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                                        }
                                        .padding(.leading, DS.s4).padding(.trailing, DS.s12).frame(height: 32)
                                        .background(Capsule().fill(Palette.ink.opacity(0.07)))
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                            .padding(.vertical, DS.s4)
                        }
                        .scrollIndicators(.hidden)
                        .padding(.horizontal, -DS.s4)
                    }
                }
                Section {
                    IconField(symbol: "calendar") { Toggle(String(localized: "Срок"), isOn: $hasDue.animation()) }
                    if hasDue {
                        HStack(spacing: DS.s8) {
                            ForEach([(7, String(localized: "Неделя")), (14, String(localized: "2 недели")), (30, String(localized: "Месяц"))], id: \.0) { days, title in
                                let target = Cal.current.date(byAdding: .day, value: days, to: Cal.current.startOfDay(for: Date())) ?? Date()
                                let on = Cal.current.isDate(due, inSameDayAs: target)
                                Button { withAnimation(.snappy) { due = target } } label: {
                                    Text(title).font(.subheadline.weight(.medium)).lineLimit(1).minimumScaleFactor(0.8)
                                        .foregroundStyle(on ? Palette.onInk : Palette.ink)
                                        .frame(maxWidth: .infinity).frame(height: 36)
                                        .background(Capsule().fill(on ? AnyShapeStyle(Palette.ink) : AnyShapeStyle(Palette.ink.opacity(0.07))))
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                        IconField(symbol: "flag.fill") { DatePicker(String(localized: "Вернуть до"), selection: $due, in: Date()..., displayedComponents: .date) }
                    }
                    if debt == nil {
                        IconField(symbol: "building.columns.fill") {
                            Text(String(localized: "Провести через счёт")).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: DS.s8)
                            Picker("", selection: $viaAccount) {
                                Text(String(localized: "Не проводить")).tag(UUID?.none)
                                ForEach(store.data.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(Optional(a.id)) }
                            }
                            .labelsHidden().pickerValueOnly().fixedSize()
                        }
                    }
                }
                if let debt, !debt.closed {
                    Section {
                        Button { padOpen = true } label: {
                            HStack {
                                Label(String(localized: "Вернули часть или изменить сумму"), systemImage: "plusminus.circle.fill")
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.medium)).foregroundStyle(Palette.faint)
                            }
                            .foregroundStyle(Palette.ink)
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
                        Button(String(localized: "Удалить"), role: .destructive) { askDelete = true }
                            .confirmationDialog(String(localized: "Удалить долг «\(debt.person)»?"), isPresented: $askDelete, titleVisibility: .visible) {
                                Button(String(localized: "Удалить"), role: .destructive) {
                                    store.change { d in
                                        d.debts.removeAll { $0.id == debt.id }
                                        d.log(.deleted, type: String(localized: "Долг"), title: debt.person, amount: debt.amount, currency: debt.currency,
                                              symbol: "person.2.fill", color: 0xFB7185)
                                    }
                                    dismiss()
                                }
                            }
                    }
                }
            }
            .sheet(isPresented: $padOpen) { if let debt { DebtPad(debt: debt) { dismiss() }.environment(store) } }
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
                // Путь SMS → Команды → Embera картинкой, а не абзацем.
                VStack(spacing: DS.s14) {
                    HStack(spacing: 0) {
                        flowNode("message.fill", "SMS", Palette.income)
                        flowLine
                        flowNode("square.2.layers.3d.fill", String(localized: "Команды"), Palette.violet)
                        flowLine
                        flowNode("flame.fill", "Embera", Palette.coral)
                    }
                    VStack(spacing: DS.s4) {
                        Text(String(localized: "Траты из SMS банка")).font(.system(.title3, design: .rounded).weight(.bold))
                        Text(String(localized: "iOS не даёт приложениям читать чужие уведомления. Но «Команды» умеют передавать текст SMS от банка в Embera — он сам найдёт сумму, валюту и магазин."))
                            .font(.footnote).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
                .card(tint: Palette.blue)
                VStack(alignment: .leading, spacing: DS.s14) {
                    step(1, String(localized: "Откройте «Команды» → «Автоматизация» → «+» → «Сообщение»."))
                    step(2, String(localized: "В «Отправитель» выберите номер или имя банка, в «Сообщение содержит» — например «EUR» или «покупка». Выберите «Запускать сразу»."))
                    step(3, String(localized: "Добавьте действие «Записать SMS банка» из Embera и передайте в него «Сообщение»."))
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
                Text(String(localized: "Коды подтверждения и сообщения о балансе Embera пропускает. Текст никуда не отправляется."))
                    .font(.caption).foregroundStyle(Palette.faint)
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.blue)
        .navigationTitle(String(localized: "SMS банка"))
        .navigationBarTitleDisplayMode(.inline)
        #if DEBUG
        .onAppear { if DebugFlags.args.contains("-bank-sample") { sample = "Plata card *4417 12,50 EUR LIDL ROMANIA 26.11.2026 14:05. Sold disponibil 1 240,00 EUR" } }
        #endif
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: DS.s12) {
            Text("\(n)").font(.subheadline.weight(.bold)).foregroundStyle(.white).frame(width: 28, height: 28)
                .background(Circle().fill(LinearGradient(colors: [Palette.blue, Palette.violet], startPoint: .top, endPoint: .bottom)))
            Text(text).font(.subheadline).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
        }
    }

    private func flowNode(_ symbol: String, _ title: String, _ tint: Color) -> some View {
        VStack(spacing: DS.s6) {
            Image(systemName: symbol).font(.title3.weight(.semibold)).foregroundStyle(.white)
                .frame(width: 54, height: 54)
                .background(Circle().fill(LinearGradient(colors: [tint.mix(with: .white, by: 0.15), tint.mix(with: .black, by: 0.15)], startPoint: .top, endPoint: .bottom)))
                .shadow(color: tint.opacity(0.4), radius: 10, y: 4)
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
        }
        .frame(width: 80)
    }

    private var flowLine: some View {
        Rectangle().fill(Palette.ink.opacity(0.2)).frame(height: 1.5)
            .overlay(Image(systemName: "chevron.right").font(.caption2.weight(.bold)).foregroundStyle(Palette.faint).padding(.horizontal, 2).background(Palette.card))
            .padding(.bottom, 24)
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
                Segments(selection: $year, items: years.map { ($0, String($0)) }).padding(.horizontal, DS.s16)
            }
            TabView(selection: $page) {
                ForEach(Array(cards(r, d).enumerated()), id: \.offset) { i, c in
                    c.padding(.horizontal, DS.s16).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            // Свои точки: системные белые не видны на светлой бумаге.
            HStack(spacing: DS.s6) {
                ForEach(0..<cards(r, d).count, id: \.self) { i in
                    Capsule().fill(i == page ? Palette.ink : Palette.ink.opacity(0.2))
                        .frame(width: i == page ? 20 : 7, height: 7)
                }
            }
            .animation(.spring(duration: 0.35), value: page)
            .accessibilityHidden(true)
            ShareLink(item: snapshot(r, d), preview: SharePreview(String(localized: "Мой \(String(year)) в Embera"), image: snapshot(r, d))) {
                Label(String(localized: "Поделиться итогами"), systemImage: "square.and.arrow.up")
                    .font(.headline).foregroundStyle(Palette.onControl).frame(maxWidth: .infinity).frame(height: DS.controlL)
                    .background(Capsule().fill(Palette.control))
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "Итоги года"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func cards(_ r: YearRecap, _ d: AppData) -> [AnyView] {
        var out: [AnyView] = []
        // Траты по месяцам года — живая картинка на первой карточке вместо пустоты.
        let cal = Cal.current
        let months: [Double] = (1...12).map { m in
            d.txns.filter { $0.kind == .expense && $0.excluded != true
                && cal.component(.year, from: $0.date) == r.year && cal.component(.month, from: $0.date) == m }
                .reduce(0) { $0 + d.baseAmount($1) }
        }
        out.append(AnyView(card(colors: [0x8B5CF6, 0x3B82F6], top: String(localized: "Ваш \(String(r.year))"),
                                big: Money.short(r.spent, d.base), sub: String(localized: "потрачено за \(r.days) дн. · \(r.count) операций"), bars: months,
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
                                sub: String(localized: "\(r.noSpendDays) дней без трат · \(r.coffeeCount) × кофе"), foot: String(localized: "Embera · \(String(r.year))"), symbol: "leaf.fill")))
        return out
    }

    private func monthName(_ d: Date) -> String {
        let s = d.formatted(.dateTime.month(.wide).locale(AppLocale.locale))
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    private func card(colors: [UInt32], top: String, big: String, sub: String, bars: [Double]? = nil, foot: String?, symbol: String? = nil) -> some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous)
                .fill(LinearGradient(colors: colors.map { Color(hex: $0) }, startPoint: .topLeading, endPoint: .bottomTrailing))
            // Мягкие круги света вместо пустоты.
            Circle().fill(.white.opacity(0.10)).frame(width: 260, height: 260).blur(radius: 2).offset(x: 170, y: -90)
            Circle().fill(.white.opacity(0.06)).frame(width: 200, height: 200).offset(x: -70, y: 330)
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack {
                    Text(top).font(.title3.weight(.semibold)).opacity(0.9)
                    Spacer()
                    Text(verbatim: "Embera").font(.caption.weight(.bold)).opacity(0.6)
                        .padding(.horizontal, DS.s10).frame(height: 26).background(Capsule().fill(.white.opacity(0.15)))
                }
                Spacer()
                if bars == nil, let symbol {
                    // Знак карточки — крупной медалью по центру, а не водяным знаком под текстом.
                    Image(systemName: symbol).font(.system(size: DS.fixed(56), weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 128, height: 128)
                        .background(Circle().fill(.white.opacity(0.18)))
                        .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 1))
                        .shadow(color: .black.opacity(0.18), radius: 20, y: 10)
                        .frame(maxWidth: .infinity)
                    Spacer()
                }
                if let bars, let top = bars.max(), top > 0 {
                    let now = Cal.current.component(.month, from: Date())
                    HStack(alignment: .bottom, spacing: DS.s6) {
                        ForEach(bars.indices, id: \.self) { i in
                            VStack(spacing: DS.s4) {
                                Capsule()
                                    .fill(.white.opacity(bars[i] > 0 ? (i + 1 == now ? 0.95 : 0.6) : 0.18))
                                    .frame(height: max(6, CGFloat(bars[i] / top) * 120))
                                Text(verbatim: String(monthName(Cal.current.date(from: DateComponents(year: 2026, month: i + 1)) ?? Date()).prefix(1)))
                                    .font(.caption2.weight(.semibold)).opacity(0.7)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 144, alignment: .bottom)
                    .accessibilityHidden(true)
                    Spacer()
                }
                Text(big).font(.system(size: DS.fixed(52), weight: .bold, design: .rounded)).lineLimit(2).minimumScaleFactor(0.4).moneyPrivacy(store.hide)
                Text(sub).font(.title3.weight(.semibold)).moneyPrivacy(store.hide)
                if let foot { Text(foot).font(.subheadline).opacity(0.85) }
            }
            .foregroundStyle(.white)
            .padding(DS.s32)
        }
        .clipShape(RoundedRectangle(cornerRadius: DS.rSheet, style: .continuous))
        .frame(maxHeight: 520)
    }

    /// Картинка-итог для «Поделиться»: суммы не скрываются только если пользователь сам их не прячет.
    @MainActor
    private func snapshot(_ r: YearRecap, _ d: AppData) -> Image {
        let v = VStack(alignment: .leading, spacing: DS.s14) {
            Text("Embera · \(String(r.year))").font(.title2.weight(.bold))
            Text(Money.short(r.spent, d.base)).font(.system(size: DS.fixed(64), weight: .bold, design: .rounded))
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
                    // Герой: стопка аватаров и короткое обещание, ниже — три пункта вместо сплошного абзаца.
                    VStack(spacing: DS.s12) {
                        HStack(spacing: -14) {
                            ForEach(Array([(Palette.violet, "person.fill"), (Palette.magenta, "heart.fill"), (Palette.blue, "person.fill")].enumerated()), id: \.offset) { _, a in
                                Image(systemName: a.1).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
                                    .frame(width: 66, height: 66)
                                    .background(Circle().fill(LinearGradient(colors: [a.0.mix(with: .white, by: 0.15), a.0.mix(with: .black, by: 0.2)], startPoint: .top, endPoint: .bottom)))
                                    .overlay(Circle().strokeBorder(Palette.card, lineWidth: 3))
                            }
                        }
                        .shadow(color: Palette.violet.opacity(0.4), radius: 16, y: 6)
                        .padding(.top, DS.s8)
                        VStack(spacing: DS.s4) {
                            Text(String(localized: "Общие траты семьи")).font(.system(.title2, design: .rounded).weight(.bold))
                            Text(String(localized: "Один бюджет на двоих или на всю семью — каждый видит общие траты сразу."))
                                .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                        }
                        .padding(.bottom, DS.s4)
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array([("link", Palette.violet, String(localized: "Приглашение по ссылке — без регистрации")),
                                           ("icloud.fill", Palette.blue, String(localized: "Синхронизация через ваш iCloud, без серверов Embera")),
                                           ("lock.fill", Palette.income, String(localized: "Видны только траты «В семью», остальное — личное"))].enumerated()), id: \.offset) { i, f in
                                if i > 0 { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 48) }
                                HStack(spacing: DS.s12) {
                                    CategoryIcon(symbol: f.0, color: f.1, size: 34)
                                    Text(f.2).font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, DS.s10)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .card(tint: Palette.violet)
                    VStack(spacing: DS.s12) {
                        IconField(symbol: "house.fill", tint: Palette.violet) { TextField(String(localized: "Название, например «Дом»"), text: $name) }
                        Divider()
                        IconField(symbol: "person.crop.circle.fill", tint: Palette.violet) { TextField(String(localized: "Как вас подписывать"), text: $myName) }
                    }
                    .card()
                    // Как это работает — три шага таймлайном.
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array([String(localized: "Создайте семью и дайте ей имя"),
                                       String(localized: "Отправьте ссылку близким в любом мессенджере"),
                                       String(localized: "Отмечайте общие траты «В семью» — они появятся у всех")].enumerated()), id: \.offset) { i, t in
                            HStack(alignment: .top, spacing: DS.s12) {
                                VStack(spacing: 0) {
                                    Text(verbatim: "\(i + 1)").font(.footnote.weight(.bold)).foregroundStyle(.white)
                                        .frame(width: 26, height: 26).background(Circle().fill(Palette.violet))
                                    if i < 2 { Rectangle().fill(Palette.violet.opacity(0.3)).frame(width: 2, height: 22) }
                                }
                                Text(t).font(.subheadline).foregroundStyle(Palette.ink).padding(.top, 3)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .padding(.horizontal, DS.s4)
                    PrimaryButton(title: working ? String(localized: "Создаю…") : String(localized: "Создать семью и пригласить")) { create() }
                        .disabled(working || name.trimmingCharacters(in: .whitespaces).isEmpty)
                    Label(String(localized: "Получили приглашение? Просто откройте ссылку на этом iPhone — Embera подключится сам."), systemImage: "envelope.open.fill")
                        .font(.caption).foregroundStyle(Palette.muted)
                        .frame(maxWidth: .infinity, alignment: .center).multilineTextAlignment(.center)
                } else {
                    familyHome(d)
                }
                if let error { Text(error).font(.caption).foregroundStyle(Palette.coral) }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .defaultScrollAnchor(DebugFlags.anchor)
        .backdrop(Palette.magenta)
        .navigationTitle(String(localized: "Семья"))
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refreshFamily() }
        .sheet(item: Binding(get: { share.map(ShareBox.init) }, set: { share = $0?.share })) { box in
            CloudShareSheet(share: box.share, container: FamilySync.shared.cloudContainer()).ignoresSafeArea()
        }
        .task { if d.family.enabled { await store.refreshFamily() } }
        .onAppear {
            // Имя устройства («iPhone») — не имя человека: подставляем его, только если оно личное.
            let device = UIDevice.current.name
            myName = d.family.myName.isEmpty ? (device == UIDevice.current.model ? "" : device) : d.family.myName
        }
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
                Text(d.family.name).font(.title3.weight(.semibold))
                Spacer()
                StatusPill(text: String(localized: "Мест: \(max(1, byPerson.count)) из 6"), tint: Palette.violet)
            }
            if byPerson.count > 1 { AvatarStack(names: byPerson.sorted { $0.value > $1.value }.map(\.key)) }
            Eyebrow(String(localized: "Общие траты в этом месяце"))
            BigAmount(value: total, currency: d.base, size: 40).moneyPrivacy(store.hide)
            ForEach(byPerson.sorted { $0.value > $1.value }, id: \.key) { p in
                HStack {
                    Text(String(p.key.prefix(1)).uppercased()).font(.subheadline.weight(.bold)).foregroundStyle(.black)
                        .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.violet))
                    Text(p.key)
                    Spacer()
                    Text(Money.format(p.value, d.base)).font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                    Text("\(total > 0 ? Int((p.value / total * 100).rounded()) : 0)%").font(.caption).foregroundStyle(Palette.muted).lineLimit(1).fixedSize().frame(minWidth: 40, alignment: .trailing)
                }
            }
        }
        .card()
        // Оценка семьи и честная доля: поровну, по доходу или свои доли.
        FamilyScoreCard()
        FamilyShareCard()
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
        Text(title).font(.title3.weight(.semibold))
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
