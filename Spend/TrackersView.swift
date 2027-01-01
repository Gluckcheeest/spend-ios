import SwiftUI

// MARK: - Отказ от привычки: дни свободы и сэкономленные деньги

struct TrackersView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: TrackerEdit?
    @State private var drag: TrackerDrag?
    @State private var rowHeight: CGFloat = 200

    struct TrackerDrag: Equatable { var id: UUID; var from: Int; var target: Int; var dy: CGFloat }

    /// Смещение карточки: поднятая идёт за пальцем, карточки между старым и новым местом сдвигаются на шаг.
    private func offsetFor(_ i: Int, _ id: UUID) -> CGFloat {
        guard let g = drag else { return 0 }
        if g.id == id { return g.dy }
        let step = rowHeight + DS.s16
        if g.from < g.target, i > g.from, i <= g.target { return -step }
        if g.from > g.target, i < g.from, i >= g.target { return step }
        return 0
    }

    struct TrackerEdit: Identifiable {
        var tracker: AbstainTracker
        var isNew: Bool
        var id: UUID { tracker.id }
    }

    var body: some View {
        let d = store.data
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if d.trackers.isEmpty {
                    EmptyState(symbol: "leaf.fill", title: String(localized: "Откажитесь от лишнего"),
                               subtitle: String(localized: "Сигареты, доставка, кофе навынос. Считаем дни без привычки и деньги, которые остались у вас."),
                               tint: Palette.lime, button: String(localized: "Начать отсчёт")) { editing = newTracker(d) }
                    presets(d)
                } else {
                    let total = d.trackers.reduce(0) { $0 + d.convert($1.saved(), from: $1.currency, to: d.base) }
                    VStack(alignment: .leading, spacing: DS.s4) {
                        Text(String(localized: "Сэкономлено без привычек")).font(.subheadline).foregroundStyle(Palette.muted)
                            .explained(String(localized: "Цена привычки в день, умноженная на число дней без неё. Это деньги, которые остались у вас."))
                        BigAmount(value: total, currency: d.base, size: 38, color: Palette.lime).moneyPrivacy(store.hide)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(tint: Palette.lime)
                    if d.trackers.count > 1 {
                        Label(String(localized: "Удерживайте карточку и перетащите, чтобы поменять порядок. Первая — на главной."), systemImage: "hand.draw")
                            .font(.caption).foregroundStyle(Palette.muted)
                    }
                    ForEach(Array(d.trackers.enumerated()), id: \.element.id) { i, t in
                        let isDragged = drag?.id == t.id
                        NavigationLink(value: TrackerRoute(id: t.id)) { card(t) }.buttonStyle(PressStyle())
                            .background(GeometryReader { g in Color.clear.onAppear { rowHeight = g.size.height } })
                            .scaleEffect(isDragged ? 1.04 : 1)
                            .shadow(color: .black.opacity(isDragged ? 0.22 : 0), radius: isDragged ? 24 : 0, y: isDragged ? 14 : 0)
                            .offset(y: offsetFor(i, t.id))
                            .zIndex(isDragged ? 1 : 0)
                            .animation(isDragged ? nil : .snappy(duration: 0.28), value: drag?.target)
                            // Порядок: долгое нажатие поднимает карточку, она едет за пальцем, остальные расступаются.
                            // Одновременный жест: обычное касание по-прежнему открывает трекер.
                            .simultaneousGesture(
                                LongPressGesture(minimumDuration: 0.3)
                                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
                                    .onChanged { v in
                                        switch v {
                                        case .second(true, let dv):
                                            if drag == nil { withAnimation(.spring(duration: 0.25)) { drag = TrackerDrag(id: t.id, from: i, target: i, dy: 0) } }
                                            let dy = dv?.translation.height ?? 0
                                            let step = rowHeight + DS.s16
                                            let target = max(0, min(d.trackers.count - 1, i + Int((dy / max(step, 1)).rounded())))
                                            drag?.dy = dy
                                            if drag?.target != target { drag?.target = target }
                                        default: break
                                        }
                                    }
                                    .onEnded { _ in
                                        guard let g = drag else { return }
                                        withAnimation(.spring(duration: 0.3, bounce: 0.2)) {
                                            if g.target != g.from { move(g.id, to: g.target) }
                                            drag = nil
                                        }
                                    }
                            )
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .scrollDisabled(drag != nil)
        .sensoryFeedback(.impact(weight: .medium), trigger: drag?.id) { old, new in old == nil && new != nil }
        .sensoryFeedback(.selection, trigger: drag?.target)
        .backdrop(Palette.magenta)
        .navigationTitle(String(localized: "Отказ от привычки"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: TrackerRoute.self) { r in TrackerDetailView(id: r.id) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { editing = newTracker(d) } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } }
        }
        .sheet(item: $editing) { e in LimitGate(kind: .trackers, count: store.data.trackers.count, isNew: e.isNew) { TrackerEditor(tracker: e.tracker, isNew: e.isNew).environment(store) } }
    }

    private func move(_ id: UUID, to index: Int) {
        withAnimation(.snappy) {
            store.change { dd in
                guard let i = dd.trackers.firstIndex(where: { $0.id == id }) else { return }
                let item = dd.trackers.remove(at: i)
                dd.trackers.insert(item, at: min(index, dd.trackers.count))
            }
        }
    }

    private func newTracker(_ d: AppData, name: String = "", symbol: String = "leaf.fill", cost: Double = 0) -> TrackerEdit {
        TrackerEdit(tracker: AbstainTracker(name: name, symbol: symbol, dailyCost: cost, currency: d.base), isNew: true)
    }

    private func presets(_ d: AppData) -> some View {
        let list: [(String, String)] = [
            (String(localized: "Курение"), "smoke.fill"), (String(localized: "Алкоголь"), "wineglass.fill"), (String(localized: "Доставка еды"), "takeoutbag.and.cup.and.straw.fill"),
            (String(localized: "Кофе навынос"), "cup.and.saucer.fill"), (String(localized: "Импульсные покупки"), "bag.fill"), (String(localized: "Такси"), "car.fill"),
        ]
        return VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Популярное")).font(.headline)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: DS.s10) {
                ForEach(list.indices, id: \.self) { i in
                    Button { editing = newTracker(d, name: list[i].0, symbol: list[i].1) } label: {
                        HStack(spacing: DS.s10) {
                            Image(systemName: list[i].1).foregroundStyle(Palette.lime)
                            Text(list[i].0).font(.subheadline).foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.8)
                            Spacer(minLength: 0)
                        }
                        .padding(DS.s12)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.06)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .card()
    }

    private func card(_ t: AbstainTracker) -> some View {
        let tint = Color(hex: t.colorHex)
        let days = t.days()
        let next = t.nextMilestone()
        let prev = AbstainTracker.milestones.last { $0 <= days } ?? 0
        let progress = next.map { Double(days - prev) / Double($0 - prev) } ?? 1
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack(spacing: DS.s12) {
                CategoryIcon(symbol: t.symbol, color: tint, size: DS.iconL)
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(t.name).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                    Text(t.pausedAt != nil ? String(localized: "На паузе") : String(localized: "с \(DayFormat.dayMonth(t.startDate))")).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(days)").font(.system(.largeTitle, design: .rounded, weight: .bold)).foregroundStyle(tint)
                    Text(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))).font(.caption).foregroundStyle(Palette.muted)
                }
            }
            HStack {
                Label(Money.format(t.saved(), t.currency), systemImage: "banknote").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .moneyPrivacy(store.hide)
                Spacer()
                if let n = next {
                    Text(String(localized: "до «\(AbstainTracker.title(for: n))» \(n - days) \(plural(n - days, String(localized: "день"), String(localized: "дня"), String(localized: "дней")))")).font(.caption).foregroundStyle(Palette.muted)
                }
            }
            RulerBar(fraction: progress).tint(tint)
            MedalStrip(days: days, tint: tint, size: 30)
        }
        .padding(DS.s20)
        .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(tint.opacity(0.08)))
        .overlay(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).strokeBorder(tint.opacity(0.18)))
    }
}

struct TrackerRoute: Hashable { var id: UUID }

/// Ряд медалей: полученные — цветные, будущие — серые.
struct MedalStrip: View {
    var days: Int
    var tint: Color
    var size: CGFloat = 36
    var body: some View {
        HStack(spacing: 0) {
            ForEach(AbstainTracker.milestones, id: \.self) { m in
                Medal(milestone: m, earned: days >= m, tint: tint, size: size)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

struct Medal: View {
    var milestone: Int
    var earned: Bool
    var tint: Color
    var size: CGFloat = 36
    var body: some View {
        VStack(spacing: DS.s4) {
            ZStack {
                Circle()
                    .fill(earned ? AnyShapeStyle(LinearGradient(colors: [tint, tint.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)) : AnyShapeStyle(Palette.ink.opacity(0.06)))
                Circle().strokeBorder(earned ? Palette.ink.opacity(0.35) : Palette.ink.opacity(0.08), lineWidth: 1.5)
                Image(systemName: earned ? "star.fill" : "lock.fill")
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(earned ? Color.black.opacity(0.7) : Palette.faint)
            }
            .frame(width: size, height: size)
            .shadow(color: earned ? tint.opacity(0.5) : .clear, radius: 6)
            Text(AbstainTracker.short(for: milestone)).font(.system(size: DS.fixed(9), weight: .medium)).foregroundStyle(earned ? Palette.ink : Palette.faint)
        }
    }
}

// MARK: - Трекер подробно

struct TrackerDetailView: View {
    @Environment(SpendStore.self) private var store
    let id: UUID
    @State private var editing = false
    @State private var confirmReset = false
    @State private var reward: Int?

    var body: some View {
        let d = store.data
        Group {
            if let t = d.trackers.first(where: { $0.id == id }) {
                content(d, t)
            } else {
                EmptyState(symbol: "leaf", title: String(localized: "Трекер удалён"), subtitle: "")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func content(_ d: AppData, _ t: AbstainTracker) -> some View {
        let tint = Color(hex: t.colorHex)
        let days = t.days()
        let image = shareImage(t)
        return ScrollView {
            VStack(spacing: DS.s20) {
                VStack(spacing: DS.s6) {
                    CategoryIcon(symbol: t.symbol, color: tint, size: DS.iconXXL)
                    Text(String(localized: "Без «\(t.name.lowercased())»")).font(.body).foregroundStyle(Palette.muted)
                    Text("\(days)").font(.system(size: DS.fixed(96), weight: .bold, design: .rounded)).foregroundStyle(tint)
                        .contentTransition(.numericText())
                    Text(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))).font(.title3.weight(.semibold))
                }
                .padding(.top, DS.s10)

                HStack(spacing: DS.s10) {
                    tile(String(localized: "Сэкономлено"), Money.format(t.saved(), t.currency), tint)
                    tile(String(localized: "Лучшая серия"), String(localized: "\(max(t.bestStreak, days)) дн."), Palette.ink)
                    tile(String(localized: "За год будет"), Money.short(t.dailyCost * 365, t.currency), Palette.ink)
                }
                TrackerGoalLine(tracker: t)
                TrackerExtras(tracker: t)

                VStack(alignment: .leading, spacing: DS.s14) {
                    Text(String(localized: "Награды")).font(.headline)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: DS.s16) {
                        ForEach(AbstainTracker.milestones, id: \.self) { m in
                            Button { if days >= m { reward = m } } label: {
                                VStack(spacing: DS.s4) {
                                    Medal(milestone: m, earned: days >= m, tint: tint, size: 54)
                                    Text(AbstainTracker.title(for: m)).font(.caption2).foregroundStyle(Palette.muted)
                                }
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                .card()

                if let n = t.nextMilestone() {
                    Text(String(localized: "Следующая награда — «\(AbstainTracker.title(for: n))» через \(n - days) \(plural(n - days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))). Это ещё \(Money.format(Double(n - days) * t.dailyCost, t.currency)) в копилку."))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                        .moneyPrivacy(store.hide)
                }

                VStack(spacing: DS.s10) {
                    ShareLink(item: image, preview: SharePreview(String(localized: "\(days) \(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) без «\(t.name)»"), image: image)) {
                        Label(String(localized: "Поделиться успехом"), systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity).frame(height: DS.controlM)
                            .background(Capsule().fill(tint)).foregroundStyle(.black)
                    }
                    HStack(spacing: DS.s10) {
                        Button { togglePause(t) } label: {
                            Label(t.pausedAt == nil ? String(localized: "Пауза") : String(localized: "Продолжить"), systemImage: t.pausedAt == nil ? "pause.fill" : "play.fill")
                                .frame(maxWidth: .infinity).frame(height: DS.controlM)
                                .background(Capsule().fill(Palette.ink.opacity(0.08)))
                        }
                        Button { confirmReset = true } label: {
                            Label(String(localized: "Сорвался"), systemImage: "arrow.counterclockwise")
                                .frame(maxWidth: .infinity).frame(height: DS.controlM)
                                .background(Capsule().fill(Palette.coral.opacity(0.15)))
                                .foregroundStyle(Palette.coral)
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(tint)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { editing = true } label: { Image(systemName: "pencil").accessibilityLabel(Text("Изменить")) } } }
        .sheet(isPresented: $editing) { TrackerEditor(tracker: t, isNew: false).environment(store) }
        .confirmationDialog(String(localized: "Начать заново?"), isPresented: $confirmReset, titleVisibility: .visible) {
            Button(String(localized: "Начать отсчёт с сегодняшнего дня"), role: .destructive) { reset(t) }
        } message: {
            Text(String(localized: "Ничего страшного — лучшая серия (\(max(t.bestStreak, days)) дн.) сохранится."))
        }
        .fullScreenCover(item: Binding(get: { reward.map { RewardItem(days: $0) } }, set: { reward = $0?.days })) { r in
            CelebrationView(symbol: "star.fill", tint: tint, title: AbstainTracker.title(for: r.days),
                            subtitle: String(localized: "\(r.days) \(plural(r.days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) без «\(t.name.lowercased())». Сэкономлено \(Money.format(Double(r.days) * t.dailyCost, t.currency))."),
                            shareText: String(localized: "\(r.days) \(plural(r.days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) без «\(t.name.lowercased())» 💪 #Embera"))
        }
        .onAppear { checkNewMedal(t) }
    }

    private func tile(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(spacing: DS.s4) {
            Text(value).font(.system(.headline, design: .rounded)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
        }
        .frame(maxWidth: .infinity).padding(.vertical, DS.s14)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(.surface))
    }

    /// Новая медаль празднуется один раз.
    private func checkNewMedal(_ t: AbstainTracker) {
        let days = t.days()
        guard let m = AbstainTracker.milestones.last(where: { $0 <= days }), !t.celebrated.contains(m) else { return }
        store.change { d in
            if let i = d.trackers.firstIndex(where: { $0.id == t.id }) {
                d.trackers[i].celebrated = AbstainTracker.milestones.filter { $0 <= days }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { reward = m }
    }

    private func togglePause(_ t: AbstainTracker) {
        store.change { d in
            guard let i = d.trackers.firstIndex(where: { $0.id == t.id }) else { return }
            if let p = d.trackers[i].pausedAt {
                // Сдвигаем старт на длину паузы — дни не теряются.
                d.trackers[i].startDate = d.trackers[i].startDate.addingTimeInterval(Date().timeIntervalSince(p))
                d.trackers[i].pausedAt = nil
            } else {
                d.trackers[i].pausedAt = Date()
            }
        }
    }

    private func reset(_ t: AbstainTracker) {
        let days = t.days()
        store.change { d in
            guard let i = d.trackers.firstIndex(where: { $0.id == t.id }) else { return }
            d.trackers[i].bestStreak = max(d.trackers[i].bestStreak, days)
            d.trackers[i].startDate = Date()
            d.trackers[i].pausedAt = nil
            d.trackers[i].celebrated = []
        }
        store.show(String(localized: "Новый отсчёт. Вы справитесь!"), symbol: "arrow.counterclockwise", tint: 0x4ADE80)
    }

    @MainActor
    private func shareImage(_ t: AbstainTracker) -> Image {
        let card = ShareCard(tracker: t).frame(width: 360, height: 450)
        let r = ImageRenderer(content: card)
        r.scale = 3
        if let ui = r.uiImage { return Image(uiImage: ui) }
        return Image(systemName: "leaf.fill")
    }
}

struct RewardItem: Identifiable {
    var days: Int
    var id: Int { days }
}

/// Карточка для соцсетей — без сумм, если включено скрытие.
struct ShareCard: View {
    var tracker: AbstainTracker
    var body: some View {
        let tint = Color(hex: tracker.colorHex)
        let days = tracker.days()
        ZStack {
            Palette.bg
            RadialGradient(colors: [tint.opacity(0.45), .clear], center: .top, startRadius: 0, endRadius: 360)
            VStack(spacing: DS.s14) {
                Image(systemName: tracker.symbol).font(.system(.largeTitle, weight: .bold)).foregroundStyle(tint)
                Text("\(days)").font(.system(size: DS.fixed(110), weight: .bold, design: .rounded)).foregroundStyle(Palette.ink)
                Text(String(localized: "\(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней"))) без «\(tracker.name.lowercased())»"))
                    .font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(.white.opacity(0.85))
                MedalStrip(days: days, tint: tint, size: 28).padding(.horizontal, DS.s20)
                Spacer().frame(height: 10)
                Text("Embera").font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(tint)
            }
            .padding(DS.s24)
        }
    }
}

// MARK: - Экран праздника

struct CelebrationView: View {
    @Environment(\.dismiss) private var dismiss
    var symbol: String
    var tint: Color
    var title: String
    var subtitle: String
    var shareText: String
    @State private var appear = false

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            RadialGradient(colors: [tint.opacity(0.5), .clear], center: .center, startRadius: 0, endRadius: 420).ignoresSafeArea()
                .opacity(appear ? 1 : 0)
            Confetti(colors: [tint, Palette.coral, Palette.amber, Palette.blue, .white]).ignoresSafeArea().allowsHitTesting(false)
            VStack(spacing: DS.s24) {
                Spacer()
                ZStack {
                    Circle().fill(LinearGradient(colors: [tint, tint.opacity(0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().strokeBorder(Palette.ink.opacity(0.4), lineWidth: 3)
                    Image(systemName: symbol).font(.system(size: DS.fixed(64), weight: .bold)).foregroundStyle(.black.opacity(0.75))
                }
                .frame(width: 170, height: 170)
                .shadow(color: tint.opacity(0.7), radius: 30)
                .scaleEffect(appear ? 1 : 0.3)
                .rotationEffect(.degrees(appear ? 0 : -30))
                Text(title).font(.system(.largeTitle, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
                Text(subtitle).font(.body).foregroundStyle(.white.opacity(0.75)).multilineTextAlignment(.center).padding(.horizontal, DS.s32)
                Spacer()
                ShareLink(item: shareText) {
                    Label(String(localized: "Поделиться"), systemImage: "square.and.arrow.up")
                        .font(.headline).frame(maxWidth: .infinity).frame(height: DS.controlL)
                        .background(Capsule().fill(Palette.ink.opacity(0.1))).foregroundStyle(Palette.ink)
                }
                PrimaryButton(title: String(localized: "Спасибо!")) { dismiss() }
            }
            .padding(DS.s24)
            .opacity(appear ? 1 : 0)
        }
        .onAppear { withAnimation(.spring(duration: 0.8, bounce: 0.4)) { appear = true } }
        .haptic(.success, trigger: appear)
    }
}

/// Простое конфетти на Canvas + TimelineView.
struct Confetti: View {
    var colors: [Color]
    @State private var start = Date()
    @State private var pieces: [Piece] = (0..<90).map { _ in Piece() }

    struct Piece {
        var x = Double.random(in: 0...1)
        var delay = Double.random(in: 0...0.8)
        var speed = Double.random(in: 0.25...0.55)
        var drift = Double.random(in: -0.15...0.15)
        var spin = Double.random(in: 2...9)
        var size = Double.random(in: 6...12)
        var color = Int.random(in: 0..<5)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { tl in
            Canvas { ctx, size in
                let t = tl.date.timeIntervalSince(start)
                if reduceMotion { return }
                for p in pieces {
                    let life = t - p.delay
                    guard life > 0 else { continue }
                    let y = -0.05 + life * p.speed
                    guard y < 1.1 else { continue }
                    let x = p.x + sin(life * 2 + p.x * 10) * 0.04 + p.drift * life
                    var c = ctx
                    c.translateBy(x: x * size.width, y: y * size.height)
                    c.rotate(by: .radians(life * p.spin))
                    let rect = CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)
                    c.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(colors[p.color % max(colors.count, 1)]))
                }
            }
        }
    }
}

// MARK: - Редактор трекера

struct TrackerEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var tracker: AbstainTracker
    var isNew: Bool
    @State private var confirmDelete = false

    init(tracker: AbstainTracker, isNew: Bool) {
        _tracker = State(initialValue: tracker)
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: tracker.symbol, color: Color(hex: tracker.colorHex), title: tracker.name)
                Section {
                    IconField(symbol: "leaf.fill") { TextField(String(localized: "От чего отказываетесь"), text: $tracker.name) }
                    DatePicker(String(localized: "Без привычки с"), selection: $tracker.startDate, in: ...Date(), displayedComponents: .date)
                }
                Section {
                    AmountField(placeholder: String(localized: "Сколько уходило в день"), value: $tracker.dailyCost.optional, currency: tracker.currency)
                    IconField(symbol: "dollarsign.arrow.circlepath") { CurrencyMenu(code: $tracker.currency) }
                    TrackerCostHint(tracker: $tracker)
                    AmountField(placeholder: String(localized: "Цель: сколько сберечь (необязательно)"), value: $tracker.goal, currency: tracker.currency)
                } footer: {
                    Text(String(localized: "Например, пачка сигарет в день или средний чек доставки, делённый на 7, если заказывали раз в неделю."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $tracker.colorHex) }
                Section(String(localized: "Иконка")) { SymbolGrid(symbol: $tracker.symbol, color: Color(hex: tracker.colorHex)) }
                if !isNew {
                    Section { Button(String(localized: "Удалить трекер"), role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новый трекер") : String(localized: "Трекер"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.disabled(tracker.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .confirmationDialog(String(localized: "Удалить «\(tracker.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    let t = tracker
                    store.change { d in
                        d.trackers.removeAll { $0.id == t.id }
                        d.log(.deleted, type: String(localized: "Трекер"), title: t.name, symbol: t.symbol, color: t.colorHex)
                    }
                    dismiss()
                }
            }
        }
    }

    private func save() {
        var t = tracker
        t.name = t.name.trimmingCharacters(in: .whitespaces)
        // Уже пройденные награды при старте «задним числом» не празднуем по одной — только последнюю.
        store.change { d in
            if let i = d.trackers.firstIndex(where: { $0.id == t.id }) {
                d.trackers[i] = t
                d.log(.edited, type: String(localized: "Трекер"), title: t.name, symbol: t.symbol, color: t.colorHex)
            } else {
                d.trackers.append(t)
                d.log(.added, type: String(localized: "Трекер"), title: t.name, symbol: t.symbol, color: t.colorHex)
            }
        }
        store.show(isNew ? String(localized: "Отсчёт начат") : String(localized: "Сохранено"), symbol: "leaf.fill", tint: 0x4ADE80)
        dismiss()
    }
}
