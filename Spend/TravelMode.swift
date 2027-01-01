import SwiftUI
import MapKit
import ActivityKit

// MARK: - Поиск места: «Куда?»

/// Подсказки городов и стран от Apple Maps, прямо на телефоне.
@Observable final class TravelSearch: NSObject, MKLocalSearchCompleterDelegate {
    var query = "" { didSet { completer.queryFragment = query } }
    var results: [MKLocalSearchCompletion] = []
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = .address
    }

    func completerDidUpdateResults(_ c: MKLocalSearchCompleter) {
        // Сначала города целиком («Лиссабон — Португалия»), потом тёзки с уточнением штата или округа («Lisbon, ME»).
        let ranked = c.results.enumerated().sorted { a, b in
            let ka = a.element.title.contains(","), kb = b.element.title.contains(",")
            return ka == kb ? a.offset < b.offset : !ka
        }.map(\.element)
        results = Array(ranked.prefix(8))
    }
    func completer(_ c: MKLocalSearchCompleter, didFailWithError error: Error) { results = [] }

    /// Выбранная подсказка → город, страна, точка на карте.
    static func resolve(_ c: MKLocalSearchCompletion) async -> TravelPick? {
        guard let item = try? await MKLocalSearch(request: MKLocalSearch.Request(completion: c)).start().mapItems.first else { return nil }
        let pm = item.placemark
        return TravelPick(name: pm.locality ?? item.name ?? c.title, country: pm.isoCountryCode, coordinate: pm.coordinate)
    }
}

struct TravelPick: Equatable {
    var name: String
    var country: String?
    var coordinate: CLLocationCoordinate2D

    static func == (a: TravelPick, b: TravelPick) -> Bool { a.name == b.name && a.country == b.country }

    /// Валюта страны: Венгрия → HUF, Бразилия → BRL.
    var currency: String? { country.flatMap { Locale(identifier: "und_\($0)").currency?.identifier } }
}

extension Trip {
    var flag: String { country.map(Countries.flag) ?? emoji }
    var coordinate: CLLocationCoordinate2D? {
        guard let la = latitude, let lo = longitude else { return nil }
        return .init(latitude: la, longitude: lo)
    }
    var dayCount: Int { max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: start), to: Cal.current.startOfDay(for: end)).day ?? 0) + 1) }
    var dayNumber: Int { min(dayCount, max(1, (Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: start), to: Cal.current.startOfDay(for: Date())).day ?? 0) + 1)) }
}

// MARK: - Режим путешествия

/// Карта на весь экран и панель снизу: куда едем, сколько потрачено, пауза и завершение.
struct TravelModeView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var panel = true
    @State private var detent: PresentationDetent = .fraction(0.62)
    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        let d = store.data
        let trip = d.activeTrip
        Map(position: $position) {
            if let trip {
                if let c = trip.coordinate {
                    Annotation(trip.name, coordinate: c) {
                        Text(trip.flag).font(.title).padding(6).background(Circle().fill(.ultraThinMaterial))
                    }
                }
                ForEach(d.txns(of: trip).filter { $0.latitude != nil }) { t in
                    Annotation(d.title(of: t), coordinate: .init(latitude: t.latitude ?? 0, longitude: t.longitude ?? 0)) {
                        Text(Money.short(d.convert(t.amount, from: t.currency, to: trip.currency), trip.currency))
                            .font(.caption.weight(.bold)).monospacedDigit().foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Capsule().fill(Color(hex: d.category(t.categoryID)?.colorHex ?? 0xFF6B5E).mix(with: .black, by: 0.2)))
                            .moneyPrivacy(store.hide)
                    }
                    .annotationTitles(.hidden)
                }
            } else {
                // Где уже были: флаги прошлых поездок.
                ForEach(d.trips.filter { $0.coordinate != nil }) { t in
                    Annotation(t.name, coordinate: t.coordinate!) {
                        Text(t.flag).font(.title2).padding(4).background(Circle().fill(.ultraThinMaterial))
                    }
                }
            }
            if store.data.settings.saveLocation { UserAnnotation() }
        }
        .mapStyle(.imagery(elevation: .realistic))
        .ignoresSafeArea()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            panel = true
            if let c = trip?.coordinate { position = .region(MKCoordinateRegion(center: c, latitudinalMeters: 60_000, longitudinalMeters: 60_000)) }
        }
        .onDisappear { panel = false }
        .sheet(isPresented: $panel) {
            TravelPanel(detent: $detent, focus: { c, span in
                withAnimation(.smooth(duration: 1.2)) { position = .region(MKCoordinateRegion(center: c, latitudinalMeters: span, longitudinalMeters: span)) }
            }, close: { panel = false; dismiss() })
            .environment(store)
            .presentationDetents([.height(250), .fraction(0.62), .large], selection: $detent)
            .presentationBackgroundInteraction(.enabled(upThrough: .fraction(0.62)))
            .presentationBackground(.regularMaterial)
            .interactiveDismissDisabled()
        }
    }
}

private struct TravelPanel: View {
    @Environment(SpendStore.self) private var store
    @Binding var detent: PresentationDetent
    var focus: (CLLocationCoordinate2D, Double) -> Void
    var close: () -> Void
    @State private var search = TravelSearch()
    @State private var picked: TravelPick?
    @State private var history = false
    @State private var editing: Trip?
    @State private var details: Trip?

    var body: some View {
        let d = store.data
        let trip = d.activeTrip
        VStack(spacing: DS.s16) {
            HStack(spacing: DS.s12) {
                GlassButton(symbol: "chevron.left", action: close)
                    .accessibilityLabel(Text(String(localized: "Назад")))
                Text(trip?.name ?? picked?.name ?? String(localized: "Режим путешествия"))
                    .font(.headline).lineLimit(1).frame(maxWidth: .infinity)
                HStack(spacing: 0) {
                    Button { history = true } label: { Image(systemName: "suitcase.fill").spokenSymbol("suitcase.fill").frame(width: 44, height: 44) }
                        .accessibilityLabel(Text(String(localized: "Все поездки")))
                    Button { editing = trip ?? d.trips.sorted { $0.start > $1.start }.first } label: { Image(systemName: "gearshape").spokenSymbol("gearshape").frame(width: 44, height: 44) }
                        .accessibilityLabel(Text(String(localized: "Настройки поездки")))
                        .disabled(d.trips.isEmpty)
                }
                .font(.headline).foregroundStyle(Palette.ink)
                .padding(.horizontal, DS.s4)
                .glass(Capsule())
            }
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    if let trip {
                        ActiveTripCard(trip: trip, more: { details = trip })
                    } else if let picked {
                        PlanTripCard(pick: picked) { self.picked = nil }
                    } else {
                        whereTo(d)
                    }
                }
                .padding(.bottom, DS.s24)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .padding(.horizontal, DS.s20).padding(.top, DS.s16)
        .sheet(isPresented: $history) { NavigationStack { TripsView(showClose: true) }.environment(store) }
        .sheet(item: $editing) { t in TripEditor(trip: t).environment(store) }
        .sheet(item: $details) { t in
            NavigationStack {
                TripDetailView(tripID: t.id)
                    // Лист открыт поверх карты: без своей кнопки закрыть его можно было только жестом.
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button { details = nil } label: { Image(systemName: "xmark") }
                                .accessibilityLabel(String(localized: "Закрыть"))
                        }
                    }
            }
            .environment(store)
        }
        .onChange(of: picked) { _, p in if let p { focus(p.coordinate, 80_000); detent = .fraction(0.62) } }
        .task {
            #if DEBUG
            if let q = DebugFlags.value("-travel-search") { search.query = q; detent = .large }
            if let p = DebugFlags.value("-travel-pick") {
                picked = TravelPick(name: p, country: "PT", coordinate: .init(latitude: 41.1496, longitude: -8.6109))
            }
            #endif
        }
    }

    @ViewBuilder private func whereTo(_ d: AppData) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(String(localized: "Куда?")).font(.system(.title, design: .rounded).weight(.bold))
            Text(String(localized: "Город или страна — остальное Embera подставит сам")).font(.subheadline).foregroundStyle(Palette.muted)
        }
        HStack(spacing: DS.s10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Palette.muted)
            TextField(String(localized: "Город или страна"), text: $search.query)
                .textInputAutocapitalization(.words).autocorrectionDisabled()
                .onTapGesture { detent = .large }
            if !search.query.isEmpty {
                Button { search.query = "" } label: { Image(systemName: "xmark.circle.fill").accessibilityLabel(String(localized: "Очистить")).foregroundStyle(Palette.faint) }
                    .accessibilityLabel(Text(String(localized: "Очистить")))
            }
        }
        .padding(.horizontal, DS.s14).frame(height: 50)
        .glass(Capsule())

        if !search.query.isEmpty {
            ForEach(search.results, id: \.self) { r in
                Button {
                    Task { if let p = await TravelSearch.resolve(r) { withAnimation(.snappy) { picked = p; search.query = "" } } }
                } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: "mappin.circle.fill").font(.title2).foregroundStyle(Palette.sky)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.title).foregroundStyle(Palette.ink).lineLimit(1)
                            if !r.subtitle.isEmpty { Text(r.subtitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1) }
                        }
                        Spacer()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        } else {
            let future = d.trips.filter { $0.start > Date() }.sorted { $0.start < $1.start }
            // Повторять одно и то же место дважды незачем: берём последнюю поездку в каждый город.
            var seen = Set<String>()
            let past = d.trips.filter { $0.end < Date() }.sorted { $0.end > $1.end }
                .filter { seen.insert($0.name.lowercased()).inserted }
            if let next = future.first {
                section(String(localized: "Скоро"))
                upcomingCard(next, d)
                ForEach(future.dropFirst()) { t in
                    tripRow(t, d, subtitle: String(localized: "через \(max(1, Cal.current.dateComponents([.day], from: Date(), to: t.start).day ?? 0)) дн."), trailing: "chevron.right") { editing = t }
                }
            }
            if !past.isEmpty {
                section(String(localized: "Запланировать снова"))
                VStack(spacing: 0) {
                    ForEach(Array(past.prefix(5).enumerated()), id: \.element.id) { i, t in
                        tripRow(t, d, subtitle: "\(t.start.formatted(.dateTime.month(.wide).year().locale(AppLocale.locale))) · \(t.dayCount) дн. · \(Money.format(d.spent(on: t), t.currency))", trailing: "arrow.clockwise") {
                            store.planAgain(t)
                        }
                        .padding(.horizontal, DS.s12).padding(.vertical, DS.s10)
                        if i < min(past.count, 5) - 1 { Divider().padding(.leading, 60).opacity(0.4) }
                    }
                }
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
            }
            if future.isEmpty && past.isEmpty {
                VStack(spacing: DS.s10) {
                    Image(systemName: "globe.europe.africa.fill").font(.system(size: 40)).foregroundStyle(Palette.sky).symbolRenderingMode(.hierarchical)
                    Text(String(localized: "Найдите город — Embera сам подставит страну, флаг и валюту, а траты в поездке соберутся отдельно."))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, DS.s16)
            }
        }
    }

    /// Ближайшая поездка: флаг, обратный отсчёт крупно и даты — как корешок билета.
    private func upcomingCard(_ t: Trip, _ d: AppData) -> some View {
        let days = max(1, Cal.current.dateComponents([.day], from: Cal.current.startOfDay(for: Date()), to: Cal.current.startOfDay(for: t.start)).day ?? 0)
        return Button { editing = t } label: {
            HStack(spacing: DS.s14) {
                Text(t.flag).font(.system(size: 40))
                    .frame(width: 60, height: 60)
                    .background(Circle().fill(Palette.sky.opacity(0.14)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(t.name).font(.headline).foregroundStyle(Palette.ink).lineLimit(1)
                    Text(String(localized: "\(DayFormat.dayMonth(t.start)) – \(DayFormat.dayMonth(t.end)) · \(t.dayCount) дн."))
                        .font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                    if let b = t.budget, b > 0 {
                        Text(String(localized: "Бюджет \(Money.short(b, t.currency))")).font(.caption.weight(.semibold)).foregroundStyle(Palette.sky).moneyPrivacy(store.hide)
                    }
                }
                Spacer(minLength: 0)
                VStack(spacing: 0) {
                    Text(verbatim: "\(days)").font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(Palette.ink)
                    Text(String(localized: "дн. до")).font(.caption2.weight(.medium)).foregroundStyle(Palette.muted)
                }
                .padding(.leading, DS.s12)
                .overlay(alignment: .leading) {
                    Rectangle().fill(Palette.ink.opacity(0.15)).frame(width: 1).padding(.vertical, 4)
                        .mask(VStack(spacing: 3) { ForEach(0..<8, id: \.self) { _ in Rectangle().frame(height: 4) } })
                }
            }
            .padding(DS.s14)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
            .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.sky.opacity(0.25)))
        }
        .buttonStyle(PressStyle())
    }

    private func section(_ t: String) -> some View {
        Text(t).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).padding(.top, DS.s4)
    }

    private func tripRow(_ t: Trip, _ d: AppData, subtitle: String, trailing: String = "chevron.right", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.s12) {
                Text(t.flag).font(.title).frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(t.name).font(.body.weight(.medium)).foregroundStyle(Palette.ink).lineLimit(1)
                    Text(subtitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).moneyPrivacy(store.hide)
                }
                Spacer()
                Image(systemName: trailing).font(.subheadline.weight(.semibold))
                    .foregroundStyle(trailing == "chevron.right" ? Palette.faint : Palette.sky)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(trailing == "chevron.right" ? .clear : Palette.sky.opacity(0.12)))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Новая поездка после выбора места

private struct PlanTripCard: View {
    @Environment(SpendStore.self) private var store
    var pick: TravelPick
    var cancel: () -> Void
    @State private var start = Date()
    @State private var days = 5
    @State private var budget: Double = 0
    @State private var currency = "EUR"
    @State private var pad = false

    var body: some View {
        let d = store.data
        let end = Cal.current.date(byAdding: .day, value: days - 1, to: start) ?? start
        let startsNow = Cal.current.isDateInToday(start)
        VStack(alignment: .leading, spacing: DS.s16) {
            HStack(spacing: DS.s12) {
                Text(pick.country.map(Countries.flag) ?? "🗺️").font(.system(size: 44))
                VStack(alignment: .leading, spacing: 2) {
                    Text(pick.name).font(.title2.weight(.bold))
                    if let c = pick.country { Text(Countries.name(c)).foregroundStyle(Palette.muted) }
                }
                Spacer()
                Button(String(localized: "Другое место"), action: cancel).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
            }
            VStack(alignment: .leading, spacing: DS.s10) {
                Text(String(localized: "Когда")).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                HStack {
                    DatePicker(String(localized: "С"), selection: $start, in: Cal.current.startOfDay(for: Date())..., displayedComponents: .date).labelsHidden()
                    Spacer()
                    Text("→ \(DayFormat.dayMonth(end))").foregroundStyle(Palette.muted)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s8) {
                        ForEach([2, 3, 5, 7, 10, 14], id: \.self) { n in
                            Button { withAnimation(.snappy) { days = n } } label: {
                                Text(String(localized: "\(n) дн.")).font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, DS.s12).frame(minHeight: 36)
                                    .foregroundStyle(days == n ? Palette.onControl : Palette.ink)
                                    .background(Capsule().fill(days == n ? Palette.control : Palette.ink.opacity(0.08)))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
            Button { pad = true } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Бюджет поездки")).font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted)
                        Text(budget > 0 ? Money.format(budget, currency) : String(localized: "Без бюджета"))
                            .font(.system(.title2, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(Palette.ink)
                        if budget > 0 {
                            Text(String(localized: "≈ \(Money.format(budget / Double(days), currency)) в день")).font(.caption).foregroundStyle(Palette.muted)
                        }
                    }
                    Spacer()
                    Text(currency).font(.headline).foregroundStyle(Palette.ink)
                        .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
                        .background(Capsule().fill(Palette.ink.opacity(0.08)))
                }
                .padding(DS.s14)
                .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.06)))
            }
            .buttonStyle(.plain)
            PrimaryButton(title: startsNow ? String(localized: "Начать поездку") : String(localized: "Запланировать")) { create(end: end) }
            if !d.settings.saveLocation {
                Label(String(localized: "Траты появятся на карте: место будет сохраняться, пока идёт поездка."), systemImage: "map")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
        }
        .onAppear { currency = pick.currency ?? d.base }
        .sheet(isPresented: $pad) {
            SubAmountPad(amount: $budget, currency: $currency, rate: 0)
                .environment(store)
                .presentationDetents([.height(600), .large])
        }
    }

    private func create(end: Date) {
        var t = Trip(name: pick.name, emoji: "✈️", start: Cal.current.startOfDay(for: start), end: end,
                     budget: budget > 0 ? budget : nil, currency: currency, autoAssign: true, country: pick.country)
        t.latitude = pick.coordinate.latitude
        t.longitude = pick.coordinate.longitude
        store.change { $0.trips.append(t) }
        // Разрешение на место спрашиваем здесь, в ответ на «Начать поездку», а не при запуске приложения.
        if t.isActive { LiveTrip.start(t, store.data); LocationOnce.shared.start() }
        Haptic.success()
        store.show(t.isActive ? String(localized: "Поездка началась") : String(localized: "Поездка запланирована"), symbol: "airplane", tint: 0x60A5FA)
        cancel()
    }
}

// MARK: - Поездка идёт

private struct ActiveTripCard: View {
    @Environment(SpendStore.self) private var store
    var trip: Trip
    var more: () -> Void
    @State private var confirmEnd = false
    @State private var finished: Trip?

    var body: some View {
        let d = store.data
        let spent = d.spent(on: trip)
        let paused = trip.paused == true
        let today = d.txns(of: trip).filter { Cal.current.isDateInToday($0.date) && $0.kind == .expense }
            .reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: trip.currency) }
        let daysLeft = max(1, trip.dayCount - trip.dayNumber + 1)
        VStack(alignment: .leading, spacing: DS.s16) {
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack {
                    StatusPill(text: paused ? String(localized: "НА ПАУЗЕ") : String(localized: "ИДЁТ"), tint: paused ? Palette.amber : Palette.income, live: !paused)
                    Spacer()
                    Button(action: more) { Image(systemName: "list.bullet").frame(width: 40, height: 40).background(Circle().fill(Palette.ink.opacity(0.08))) }
                        .foregroundStyle(Palette.ink)
                        .accessibilityLabel(Text(String(localized: "Все траты поездки")))
                }
                HStack(spacing: DS.s10) {
                    Text(trip.flag).font(.title)
                    VStack(alignment: .leading, spacing: 2) {
                        Text([trip.name, trip.country.map(Countries.name)].compactMap { $0 }.joined(separator: ", "))
                            .font(.title3.weight(.semibold)).lineLimit(2)
                        Text(String(localized: "День \(trip.dayNumber) из \(trip.dayCount) · до \(DayFormat.dayMonth(trip.end))"))
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }
                }
                Text(Money.format(spent, trip.currency))
                    .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit()
                    .contentTransition(.numericText())
                    .moneyPrivacy(store.hide)
                if let b = trip.budget, b > 0 {
                    Text(String(localized: "из бюджета \(Money.format(b, trip.currency))")).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    RulerBar(fraction: (min(spent, b)) / max(b, 0.0001)).tint(spent > b ? Palette.coral : Palette.income)
                    // Чего нет у других: сколько можно тратить в оставшиеся дни.
                    let perDay = (b - spent) / Double(daysLeft)
                    HStack {
                        fact(String(localized: "Сегодня"), Money.format(today, trip.currency))
                        fact(perDay >= 0 ? String(localized: "Можно в день") : String(localized: "Перерасход"),
                             Money.format(abs(perDay), trip.currency), tint: perDay >= 0 ? Palette.income : Palette.coral)
                    }
                } else {
                    fact(String(localized: "Сегодня"), Money.format(today, trip.currency))
                }
                if trip.currency != d.base {
                    Divider().opacity(0.3)
                    HStack {
                        Text(String(localized: "Дома это")).foregroundStyle(Palette.muted)
                        Spacer()
                        Text("≈ " + Money.format(d.convert(spent, from: trip.currency, to: d.base), d.base)).monospacedDigit().moneyPrivacy(store.hide)
                    }
                    .font(.subheadline)
                }
            }
            .padding(DS.s16)
            .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(Palette.ink.opacity(0.07)))

            if paused {
                Label(String(localized: "На паузе новые траты не попадают в поездку — например, пока вы дома между городами."), systemImage: "pause.circle")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            HStack(spacing: DS.s12) {
                Button { togglePause() } label: {
                    Label(paused ? String(localized: "Продолжить") : String(localized: "Пауза"), systemImage: paused ? "play.fill" : "pause.fill")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: DS.controlL)
                        .foregroundStyle(Palette.onControl)
                        .background(Capsule().fill(Palette.control))
                }
                .buttonStyle(PressStyle())
                Button { confirmEnd = true } label: {
                    Label(String(localized: "Завершить"), systemImage: "flag.checkered")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: DS.controlL)
                        .foregroundStyle(Palette.coral)
                        .background(Capsule().fill(Palette.coral.opacity(0.16)))
                }
                .buttonStyle(PressStyle())
                // Диалог привязан к самой кнопке: всплывает над ней, а не у шапки листа.
                .confirmationDialog(String(localized: "Завершить поездку сегодня?"), isPresented: $confirmEnd, titleVisibility: .visible) {
                    Button(String(localized: "Завершить"), role: .destructive) { end() }
                } message: { Text(String(localized: "Новые траты больше не будут попадать в поездку. Итоги останутся в истории.")) }
            }
            if !d.settings.saveLocation {
                Button {
                    store.updateSettings { $0.saveLocation = true }
                    LocationOnce.shared.start()
                } label: {
                    Label(String(localized: "Показывать траты на карте"), systemImage: "map").font(.subheadline.weight(.semibold))
                }
                .foregroundStyle(Palette.ink)
            }
        }
        .sheet(item: $finished) { t in
            NavigationStack {
                ScrollView { TripSummaryCard(trip: t).padding(.horizontal, DS.s16).padding(.bottom, DS.s24) }
                    .backdrop(Palette.cyan)
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .confirmationAction) { GlassButton(symbol: "checkmark", label: String(localized: "Готово")) { finished = nil } } }
            }
                .environment(store)
                .presentationDetents([.large])
        }
        .sensoryFeedback(.selection, trigger: paused)
    }

    private func fact(_ title: String, _ value: String, tint: Color = Palette.ink) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(Palette.muted)
            Text(value).font(.headline).monospacedDigit().foregroundStyle(tint).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func togglePause() {
        let id = trip.id
        store.change { d in
            if let i = d.trips.firstIndex(where: { $0.id == id }) { d.trips[i].paused = d.trips[i].paused == true ? nil : true }
        }
    }

    private func end() {
        let id = trip.id
        var done = trip
        store.change { d in
            if let i = d.trips.firstIndex(where: { $0.id == id }) {
                // Конец — вчера, если сегодня ещё ничего не потрачено; иначе сегодня.
                d.trips[i].end = max(d.trips[i].start, Date())
                d.trips[i].finishedAt = Date()
                d.trips[i].paused = nil
                done = d.trips[i]
            }
        }
        LiveTrip.stop()
        Haptic.success()
        finished = done
    }
}


// MARK: - Живая активность поездки

enum LiveTrip {
    static func state(_ t: Trip, _ d: AppData) -> TripActivityAttributes.ContentState {
        let today = d.txns(of: t).filter { Cal.current.isDateInToday($0.date) && $0.kind == .expense }
            .reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: t.currency) }
        return .init(spent: d.spent(on: t), today: today, day: t.dayNumber, days: t.dayCount, paused: t.paused == true)
    }

    static func start(_ t: Trip, _ d: AppData) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        Task {
            for a in Activity<TripActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            _ = try? Activity.request(attributes: TripActivityAttributes(tripID: t.id, name: t.name, flag: t.flag, currency: t.currency, budget: t.budget),
                                      content: ActivityContent(state: state(t, d), staleDate: nil))
        }
    }

    static func stop() {
        Task { for a in Activity<TripActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }

    /// Обновляется после каждой записи; поездка кончилась — активность уходит сама.
    static func update(_ d: AppData) {
        let acts = Activity<TripActivityAttributes>.activities
        guard let a = acts.first else { return }
        guard let t = d.trip(a.attributes.tripID), t.isActive else { stop(); return }
        let s = state(t, d)
        if a.content.state != s { Task { await a.update(ActivityContent(state: s, staleDate: nil)) } }
    }
}
