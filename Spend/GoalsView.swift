import SwiftUI

// MARK: - Цели накоплений

struct GoalsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: GoalEdit?
    @State private var debugOpen: GoalRoute?
    /// Плитка цели раскрывается в свой экран из того места, где стояла.
    @Namespace private var zoom

    struct GoalEdit: Identifiable {
        var goal: Goal
        var isNew: Bool
        var id: UUID { goal.id }
    }

    var body: some View {
        let d = store.data
        let total = d.goals.reduce(0) { $0 + d.convert($1.saved, from: $1.currency, to: d.base) }
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if d.goals.isEmpty {
                    EmptyState(symbol: "target", title: String(localized: "Копите на мечту"),
                               subtitle: String(localized: "Отпуск, подушка безопасности, новый телефон. Embera посчитает, сколько откладывать в месяц, чтобы успеть."),
                               tint: Palette.coral, button: String(localized: "Создать цель")) { editing = newGoal(d) }
                    ideas(d)
                } else {
                    let target = d.goals.filter { $0.completedAt == nil }.reduce(0) { $0 + d.convert($1.target, from: $1.currency, to: d.base) }
                    let savedActive = d.goals.filter { $0.completedAt == nil }.reduce(0) { $0 + d.convert(min($1.saved, $1.target), from: $1.currency, to: d.base) }
                    let share = target > 0 ? savedActive / target : 0
                    HStack(alignment: .center, spacing: DS.s16) {
                        VStack(alignment: .leading, spacing: DS.s6) {
                            Text(String(localized: "Отложено на цели")).font(.subheadline).foregroundStyle(Palette.muted)
                                .explained(String(localized: "Сколько уже отложено на все цели вместе, в основной валюте. Под каждой целью — сколько откладывать в месяц, чтобы успеть к сроку."))
                            BigAmount(value: total, currency: d.base, size: 38).moneyPrivacy(store.hide)
                            if target > 0 {
                                Text(String(localized: "из \(Money.short(target, d.base))")).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                            }
                        }
                        Spacer(minLength: 0)
                        ZStack {
                            ProgressRing(progress: share, lineWidth: 8, tint: Palette.coral, tint2: Palette.amber)
                            Text(verbatim: "\(Int((share * 100).rounded()))%").font(.system(.headline, design: .rounded).weight(.bold)).monospacedDigit()
                        }
                        .frame(width: 76, height: 76)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(tint: Palette.coral)
                    let active = d.goals.filter { $0.completedAt == nil }.sorted { ($0.isReached ? 0 : 1, $0.createdAt) < ($1.isReached ? 0 : 1, $1.createdAt) }
                    let done = d.goals.filter { $0.completedAt != nil }.sorted { ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast) }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(active) { g in
                            NavigationLink(value: GoalRoute(id: g.id)) { tile(d, g) }.buttonStyle(PressStyle())
                                .matchedTransitionSource(id: g.id, in: zoom)
                        }
                    }
                    if !done.isEmpty {
                        VStack(alignment: .leading, spacing: DS.s10) {
                            Text(String(localized: "Завершённые")).font(.headline)
                            ForEach(done) { g in
                                NavigationLink(value: GoalRoute(id: g.id)) { doneRow(g) }.buttonStyle(PressStyle())
                            }
                        }
                        .card()
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.coral)
        .navigationTitle(String(localized: "Цели"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: GoalRoute.self) { r in GoalDetailView(id: r.id) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { editing = newGoal(d) } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } }
        }
        .navigationDestination(item: $debugOpen) { r in GoalDetailView(id: r.id) }
        .task {
            if DebugFlags.value("-form") == "goal", let g = store.data.goals.first { editing = GoalEdit(goal: g, isNew: false) }
            if DebugFlags.value("-form") == "goalnew" {
                editing = newGoal(store.data)
                editing?.goal.name = String(localized: "Отпуск")
                if let gg = GoalIconGuess.guess(String(localized: "Отпуск")) { editing?.goal.symbol = gg.symbol; editing?.goal.colorHex = gg.color }
            }
            // Снимки: состояние цели по флагу -goal (detail, pad, reached, celebrate, done).
            if let mode = DebugFlags.value("-goal"), let g = store.data.goals.first {
                if mode == "reached" || mode == "celebrate" || mode == "done" {
                    store.change { d in
                        guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
                        let left = d.goals[i].target - d.goals[i].saved
                        if left > 0 { d.goals[i].contributions.append(GoalContribution(amount: left)) }
                        if mode == "done" { d.goals[i].completedAt = Date() }
                    }
                }
                if mode != "done" { debugOpen = GoalRoute(id: g.id) }
            }
        }
        .sheet(item: $editing) { e in LimitGate(kind: .goals, count: store.data.goals.count, isNew: e.isNew) { GoalEditor(goal: e.goal, isNew: e.isNew).environment(store) } }
    }

    private func newGoal(_ d: AppData, name: String = "", symbol: String = "target", color: UInt32 = 0xFF6B5E) -> GoalEdit {
        GoalEdit(goal: Goal(name: name, symbol: symbol, colorHex: color, target: 0, currency: d.base), isNew: true)
    }

    private func doneRow(_ g: Goal) -> some View {
        HStack(spacing: DS.s12) {
            GoalBadge(symbol: g.symbol, letter: GoalIconGuess.letter(g.name), color: Color(hex: g.colorHex), size: 30)
                .frame(width: DS.iconML, height: DS.iconML)
            VStack(alignment: .leading, spacing: 2) {
                Text(g.name).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                Text(String(localized: "Завершена \(DayFormat.dayMonth(g.completedAt ?? Date()))")).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Text(Money.format(g.saved, g.currency)).font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.income)
                .moneyPrivacy(store.hide)
        }
        .contentShape(Rectangle())
    }

    private func ideas(_ d: AppData) -> some View {
        let list = GoalIdeas.list.map { ($0.name, $0.symbol, $0.color) }
        return VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Идеи")).font(.headline)
            ForEach(list.indices, id: \.self) { i in
                let item = list[i]
                Button { editing = newGoal(d, name: item.0, symbol: item.1, color: item.2) } label: {
                    HStack(spacing: DS.s12) {
                        CategoryIcon(symbol: item.1, color: Color(hex: item.2), size: DS.iconML)
                        Text(item.0).foregroundStyle(Palette.ink)
                        Spacer()
                        Image(systemName: "plus.circle.fill").foregroundStyle(Palette.control)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    private func tile(_ d: AppData, _ g: Goal) -> some View {
        let tint = Color(hex: g.colorHex)
        let pct = Int((min(g.progress, 1) * 100).rounded())
        return VStack(alignment: .leading, spacing: DS.s10) {
            if let img = g.coverImage {
                // Обложка: фото по выбранному кадру, процент — жетоном поверх.
                GoalCover(image: img, focus: .constant(g.coverFocus))
                    .frame(height: 92)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .center, endPoint: .bottom))
                    .clipShape(RoundedRectangle(cornerRadius: DS.rL, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        Image(systemName: g.isReached ? "checkmark" : g.symbol)
                            .font(.system(.footnote, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(tint))
                            .overlay(Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1))
                            .padding(DS.s8)
                    }
                    .overlay(alignment: .topTrailing) {
                        Text(verbatim: "\(pct)%").font(.system(.caption, design: .rounded).weight(.bold)).monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                            .background(Capsule().fill(.black.opacity(0.4)))
                            .padding(DS.s8)
                    }
                    .padding([.horizontal, .top], -DS.s6)
            } else {
            HStack(alignment: .top) {
                ZStack {
                    Circle().fill(tint.opacity(0.14))
                    ProgressRing(progress: g.progress, lineWidth: 6, tint: tint)
                    Image(systemName: g.isReached ? "checkmark" : g.symbol).font(.system(.title3, weight: .bold)).foregroundStyle(tint)
                }
                .frame(width: 46, height: 46)
                Spacer(minLength: 0)
                Text(verbatim: "\(pct)%").font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                    .foregroundStyle(tint)
                    .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                    .background(Capsule().fill(tint.opacity(0.15)))
            }
            }
            Text(g.name).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).lineLimit(2)
            Text(String(localized: "\(Money.short(g.saved, g.currency)) из \(Money.short(g.target, g.currency))"))
                .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
            Spacer(minLength: 0)
            // Полоса прогресса и подсказка — внизу карточки, чтобы не оставалось пустоты.
            GeometryReader { geo in
                Capsule().fill(Palette.ink.opacity(0.08))
                    .overlay(alignment: .leading) {
                        Capsule().fill(LinearGradient(colors: [tint.opacity(0.7), tint], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, geo.size.width * min(g.progress, 1)))
                            .growIn()
                    }
            }
            .frame(height: 6)
            Group {
                if g.isReached {
                    Label(String(localized: "Цель достигнута 🎉"), systemImage: "party.popper.fill").foregroundStyle(Palette.income)
                } else if let m = GoalMath.perMonth(g) {
                    Label(String(localized: "\(Money.short(m, g.currency)) / мес"), systemImage: "calendar").foregroundStyle(tint).moneyPrivacy(store.hide)
                } else if let h = d.workHours(g.target - g.saved, g.currency) {
                    Label(h, systemImage: "clock.fill").foregroundStyle(Palette.amber)
                }
            }
            .font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .topLeading)
        .card(padding: DS.s16, radius: DS.rCard, tint: tint)
    }
}

struct GoalRoute: Hashable { var id: UUID }

enum GoalMath {
    /// Сколько откладывать в месяц, чтобы успеть к дедлайну.
    static func perMonth(_ g: Goal, now: Date = Date()) -> Double? {
        guard let dl = g.deadline, !g.isReached else { return nil }
        let months = max(1, Cal.current.dateComponents([.month], from: now, to: dl).month ?? 1)
        return max(0, g.target - g.saved) / Double(months)
    }

    /// Когда закончим при текущем темпе (по последним 90 дням).
    static func eta(_ g: Goal, now: Date = Date()) -> Date? {
        guard !g.isReached else { return nil }
        let from = Cal.current.date(byAdding: .day, value: -90, to: now) ?? now
        let recent = g.contributions.filter { $0.date >= from }.reduce(0) { $0 + $1.amount }
        let perDay = recent / 90
        guard perDay > 0 else { return nil }
        let days = (g.target - g.saved) / perDay
        return Cal.current.date(byAdding: .day, value: Int(days.rounded(.up)), to: now)
    }
}

// MARK: - Цель подробно

struct GoalDetailView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var adding: Bool?
    @State private var editing = false
    @State private var celebrate = false

    var body: some View {
        let d = store.data
        Group {
            if let g = d.goals.first(where: { $0.id == id }) {
                content(d, g)
            } else {
                EmptyState(symbol: "target", title: String(localized: "Цель удалена"), subtitle: "")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .task {
            switch DebugFlags.value("-goal") {
            case "pad": adding = true
            case "celebrate": celebrate = true
            default: break
            }
        }
    }

    private func content(_ d: AppData, _ g: Goal) -> some View {
        let tint = Color(hex: g.colorHex)
        return ScrollView {
            VStack(spacing: DS.s20) {
                if let img = g.coverImage {
                    GoalCover(image: img, focus: .constant(g.coverFocus))
                        .frame(height: 200)
                        .overlay(LinearGradient(colors: [.clear, Palette.bg.opacity(0.55)], startPoint: .center, endPoint: .bottom))
                        .clipShape(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(.white.opacity(0.12)))
                        .shadow(color: tint.opacity(0.3), radius: 18, y: 8)
                        .padding(.top, DS.s8)
                }
                ZStack {
                    // Мягкое свечение цвета цели за кольцом.
                    Circle().fill(RadialGradient(colors: [tint.opacity(0.28), .clear], center: .center, startRadius: 10, endRadius: 150))
                        .frame(width: 300, height: 300)
                    TickRing(progress: g.progress, ticks: 72, tint: tint, length: 20)
                    GoalSpark(progress: g.progress, tint: tint).frame(width: 230, height: 230)
                    VStack(spacing: DS.s4) {
                        Image(systemName: g.symbol).font(.system(.title, weight: .bold)).foregroundStyle(tint)
                        Text("\(Int((g.progress * 100).rounded()))%").font(.system(size: DS.fixed(40), weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                        Text(String(localized: "\(Money.format(g.saved, g.currency)) из \(Money.format(g.target, g.currency))"))
                            .font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                }
                .frame(width: 230, height: 230)
                .padding(.top, DS.s10).padding(.bottom, DS.s16)
                .animation(.spring(duration: 0.6), value: g.saved)

                Text(g.name).font(.system(.title2, design: .rounded).weight(.bold))
                if let h = d.workHours(max(0, g.target - g.saved), g.currency), !g.isReached {
                    Label(String(localized: "осталось \(h.replacingOccurrences(of: "≈ ", with: "≈\u{00A0}"))"), systemImage: "clock.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.amber)
                }

                HStack(spacing: DS.s10) {
                    infoTile(String(localized: "Осталось"), Money.format(max(0, g.target - g.saved), g.currency), "flag.checkered", tint)
                    if let m = GoalMath.perMonth(g) {
                        infoTile(String(localized: "В месяц"), Money.format(m, g.currency), "calendar", Palette.blue)
                    }
                    if let dl = g.deadline {
                        infoTile(String(localized: "Срок"), DayFormat.dayMonth(dl), "hourglass", Palette.amber)
                    } else if let eta = GoalMath.eta(g) {
                        infoTile(String(localized: "При текущем темпе"), DayFormat.chip(eta), "speedometer", Palette.violet)
                    }
                }
                milestones(g, tint)
                GoalPaceLine(goal: g)
                GoalPathCard(goal: g)

                if let done = g.completedAt {
                    VStack(spacing: DS.s10) {
                        Label(String(localized: "Завершена \(DayFormat.dayMonth(done))"), systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
                        Button(String(localized: "Вернуть в работу")) { reopen(g) }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                    }
                } else if g.isReached {
                    VStack(spacing: DS.s10) {
                        Text(String(localized: "Собрано — цель была \(Money.format(g.target, g.currency))"))
                            .font(.subheadline.weight(.medium)).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                        HoldToConfirm(title: String(localized: "Удерживайте, чтобы завершить")) { complete(g) }
                    }
                }
                if g.completedAt == nil, !g.isReached {
                    quickAdd(g, tint)
                }
                if g.completedAt == nil {
                HStack(spacing: DS.s12) {
                    PrimaryButton(title: String(localized: "Пополнить")) { adding = true }
                    Button { adding = false } label: {
                        Image(systemName: "minus").font(.headline).foregroundStyle(Palette.ink)
                            .frame(width: DS.iconXL, height: DS.iconXL)
                            .background(Circle().fill(Palette.ink.opacity(0.08)))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(g.saved <= 0)
                }
                }

                if g.deadline == nil, g.completedAt == nil, !g.isReached {
                    Button { editing = true } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "lightbulb.max.fill").font(.subheadline.weight(.bold)).foregroundStyle(Palette.amber)
                                .frame(width: 36, height: 36).background(Circle().fill(Palette.amber.opacity(0.16)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(String(localized: "Поставьте срок")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                Text(String(localized: "Посчитаем, сколько откладывать в месяц, чтобы успеть.")).font(.caption).foregroundStyle(Palette.muted)
                                    .multilineTextAlignment(.leading)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
                        }
                        .card(padding: DS.s14, radius: DS.r2XL, tint: Palette.amber)
                    }
                    .buttonStyle(PressStyle())
                }

                if !g.contributions.isEmpty {
                    VStack(alignment: .leading, spacing: DS.s12) {
                        TileHeader(symbol: "clock.arrow.circlepath", title: String(localized: "История"),
                                   subtitle: String(localized: "Пополнений: \(g.contributions.filter { $0.amount > 0 }.count)"), tint: tint)
                        historyBars(g, tint)
                        ForEach(g.contributions.sorted { $0.date > $1.date }) { c in
                            HStack(spacing: DS.s12) {
                                Image(systemName: c.amount >= 0 ? "arrow.down" : "arrow.up")
                                    .font(.footnote.weight(.bold)).foregroundStyle(.white)
                                    .frame(width: 30, height: 30)
                                    .background(Circle().fill(c.amount >= 0 ? Palette.income : Palette.coral))
                                Text(DayFormat.label(c.date))
                                Spacer()
                                Text((c.amount >= 0 ? "+" : "−") + Money.format(abs(c.amount), g.currency))
                                    .font(.subheadline.weight(.semibold)).moneyPrivacy(store.hide)
                            }
                            .contextMenu {
                                Button(role: .destructive) { removeContribution(g, c) } label: { Label(String(localized: "Удалить"), systemImage: "trash") }
                            }
                        }
                    }
                    .card()
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(tint)
        .sensoryFeedback(.success, trigger: g.saved)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { Button { editing = true } label: { Image(systemName: "pencil").accessibilityLabel(Text("Изменить")) } }
        }
        .sheet(isPresented: $editing) { GoalEditor(goal: g, isNew: false).environment(store) }
        .sheet(item: Binding(get: { adding.map { ContributionMode(deposit: $0) } }, set: { adding = $0?.deposit })) { mode in
            GoalPad(goal: g, onSave: { v, date in contribute(g, v, date: date) }, deposit: mode.deposit)
        }
        .fullScreenCover(isPresented: $celebrate) {
            CelebrationView(symbol: g.symbol, tint: tint, title: String(localized: "Цель достигнута!"),
                            subtitle: String(localized: "«\(g.name)» — \(Money.format(g.saved, g.currency)). Вы молодец."),
                            shareText: String(localized: "Я накопил(а) на «\(g.name)» с помощью Embera 🎉"))
        }
    }

    private func infoTile(_ title: String, _ value: String, _ symbol: String, _ color: Color) -> some View {
        VStack(spacing: DS.s6) {
            Image(systemName: symbol).font(.footnote.weight(.bold)).foregroundStyle(color)
                .frame(width: 28, height: 28).background(Circle().fill(color.opacity(0.15)))
            Text(value).font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
                .contentTransition(.numericText())
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity).padding(.vertical, DS.s12).padding(.horizontal, DS.s6)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
        .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(color.opacity(0.15)))
    }

    /// Этапы пути: четверть, половина, три четверти, вся цель.
    private func milestones(_ g: Goal, _ tint: Color) -> some View {
        let steps: [(Double, String)] = [(0.25, "¼"), (0.5, "½"), (0.75, "¾"), (1, "🏁")]
        return VStack(alignment: .leading, spacing: DS.s12) {
            TileHeader(symbol: "flag.2.crossed.fill", title: String(localized: "Этапы"), tint: tint)
            HStack(spacing: 0) {
                ForEach(steps.indices, id: \.self) { i in
                    let f = steps[i].0
                    let label = steps[i].1
                    let done = g.progress >= f
                    VStack(spacing: DS.s6) {
                        ZStack {
                            Circle().fill(done ? tint : Palette.ink.opacity(0.07))
                            if done {
                                Image(systemName: "checkmark").font(.footnote.weight(.heavy)).foregroundStyle(.white)
                                    .transition(.scale.combined(with: .opacity))
                            } else {
                                Text(verbatim: label).font(.subheadline.weight(.bold)).foregroundStyle(Palette.muted)
                            }
                        }
                        .frame(width: 38, height: 38)
                        .shadow(color: done ? tint.opacity(0.5) : .clear, radius: 8)
                        Text(Money.short(g.target * f, g.currency)).font(.caption2.weight(.semibold)).monospacedDigit()
                            .foregroundStyle(done ? Palette.ink : Palette.muted).lineLimit(1).minimumScaleFactor(0.7)
                            .moneyPrivacy(store.hide)
                    }
                    .frame(maxWidth: .infinity)
                    if i < steps.count - 1 {
                        Capsule().fill(g.progress >= steps[i + 1].0 ? tint : Palette.ink.opacity(0.1))
                            .frame(height: 3).frame(maxWidth: 28).padding(.bottom, 22)
                    }
                }
            }
            .animation(.spring(duration: 0.5, bounce: 0.3), value: g.progress)
        }
        .card()
    }

    /// Быстрые суммы: одно касание — и отложено.
    private func quickAdd(_ g: Goal, _ tint: Color) -> some View {
        let left = max(0, g.target - g.saved)
        let raw = [g.target * 0.01, g.target * 0.05, g.target * 0.1].map { Self.nice($0) }
        let amounts = Array(Set(raw.filter { $0 > 0 && $0 <= left })).sorted()
        return Group {
            if !amounts.isEmpty {
                HStack(spacing: DS.s8) {
                    ForEach(amounts, id: \.self) { a in
                        Button { contribute(g, a) } label: {
                            Text(verbatim: "+" + Money.short(a, g.currency))
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .lineLimit(1).minimumScaleFactor(0.7)
                                .frame(maxWidth: .infinity).frame(minHeight: 44)
                                .background(Capsule().fill(tint.opacity(0.16)))
                                .overlay(Capsule().strokeBorder(tint.opacity(0.3)))
                        }
                        .buttonStyle(PressStyle())
                    }
                    if left > 0 {
                        Button { contribute(g, left) } label: {
                            Label(String(localized: "Всё"), systemImage: "checkmark")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                .frame(maxWidth: .infinity).frame(minHeight: 44)
                                .background(Capsule().fill(Palette.ink.opacity(0.08)))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
    }

    /// Круглая сумма: 97 → 100, 480 → 500.
    static func nice(_ v: Double) -> Double {
        guard v > 0 else { return 0 }
        let p = pow(10, floor(log10(v)))
        let n = v / p
        let r: Double = n < 1.5 ? 1 : n < 3.5 ? 2.5 : n < 7.5 ? 5 : 10
        return (r * p).rounded()
    }

    /// Столбики пополнений по неделям: видно ритм.
    private func historyBars(_ g: Goal, _ tint: Color) -> some View {
        let cal = Cal.current
        let weeks: [Double] = (0..<12).reversed().map { w in
            let start = cal.date(byAdding: .weekOfYear, value: -w, to: cal.startOfDay(for: Date())) ?? Date()
            let end = cal.date(byAdding: .day, value: 7, to: start) ?? start
            return g.contributions.filter { $0.date >= start && $0.date < end && $0.amount > 0 }.reduce(0) { $0 + $1.amount }
        }
        let mx = max(weeks.max() ?? 1, 0.01)
        return HStack(alignment: .bottom, spacing: 4) {
            ForEach(weeks.indices, id: \.self) { i in
                Capsule().fill(weeks[i] > 0 ? tint : Palette.ink.opacity(0.08))
                    .frame(maxWidth: .infinity)
                    .frame(height: max(4, CGFloat(weeks[i] / mx) * 48))
            }
        }
        .frame(height: 48, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func contribute(_ g: Goal, _ amount: Double, date: Date = Date()) {
        let wasReached = g.isReached
        var reachedNow = false
        store.change { d in
            guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
            d.goals[i].contributions.append(GoalContribution(amount: amount, date: date))
            let from = d.defaultAccount
            let note = String(localized: "Цель «\(g.name)»")
            if g.countsAsExpense == true, amount > 0 {
                var t = Txn(kind: .expense, amount: amount, currency: g.currency, accountID: g.accountID ?? from?.id, note: note, source: .manual)
                t.date = date
                d.add(t)
            } else if let goalAcc = g.accountID, let from, from.id != goalAcc {
                var t = Txn(kind: .transfer, amount: abs(amount), currency: g.currency, accountID: amount > 0 ? from.id : goalAcc, note: note, source: .manual)
                t.toAccountID = amount > 0 ? goalAcc : from.id
                t.date = date
                d.add(t)
            }
            reachedNow = !wasReached && d.goals[i].isReached
        }
        // Собрали — не празднуем сразу: цель завершают удержанием кнопки, как точку в конце.
        if reachedNow { Haptic.success(); store.show(String(localized: "Цель собрана — удерживайте «Завершить»"), symbol: "checkmark.seal.fill") }
        else { store.show(amount >= 0 ? String(localized: "Отложено") : String(localized: "Снято"), symbol: amount >= 0 ? "arrow.down.circle.fill" : "arrow.up.circle.fill") }
    }

    private func complete(_ g: Goal) {
        store.change { d in
            guard let i = d.goals.firstIndex(where: { $0.id == g.id }) else { return }
            d.goals[i].completedAt = Date()
            d.log(.completed, type: String(localized: "Цель"), title: g.name, amount: g.saved, currency: g.currency, symbol: g.symbol, color: g.colorHex)
        }
        celebrate = true
    }

    private func reopen(_ g: Goal) {
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) { d.goals[i].completedAt = nil }
        }
        store.show(String(localized: "Цель снова в работе"), symbol: "arrow.uturn.backward")
    }

    private func removeContribution(_ g: Goal, _ c: GoalContribution) {
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) { d.goals[i].contributions.removeAll { $0.id == c.id } }
        }
    }
}

struct ContributionMode: Identifiable {
    var deposit: Bool
    var id: Bool { deposit }
}

// MARK: - Редактор цели

struct GoalEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var goal: Goal
    var isNew: Bool
    @State private var hasDeadline: Bool
    @State private var confirmDelete = false
    @State private var targetPad = false
    /// Значок подбирается по названию, пока его не выбрали руками.
    @State private var autoIcon: Bool

    init(goal: Goal, isNew: Bool) {
        _goal = State(initialValue: goal)
        _hasDeadline = State(initialValue: goal.deadline != nil)
        _autoIcon = State(initialValue: isNew && goal.symbol == "target")
        self.isNew = isNew
    }

    var body: some View {
        NavigationStack {
            SpendForm(tint: Color(hex: goal.colorHex)) {
                if let img = goal.coverImage {
                    GoalCoverHeader(goal: $goal, image: img)
                        .padding(.top, DS.s8)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: DS.s16, bottom: DS.s8, trailing: DS.s16))
                } else {
                VStack(spacing: DS.s8) {
                    GoalBadge(symbol: goal.symbol, letter: GoalIconGuess.letter(goal.name), color: Color(hex: goal.colorHex))
                    Text(goal.name.isEmpty ? String(localized: "Название цели") : goal.name)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(goal.name.isEmpty ? Palette.muted : Palette.ink)
                        .lineLimit(2).multilineTextAlignment(.center)
                    if goal.target > 0 {
                        Text(Money.format(goal.target, goal.currency)).font(.system(.headline, design: .rounded)).monospacedDigit()
                            .foregroundStyle(Palette.muted).contentTransition(.numericText(value: goal.target))
                    }
                }
                .frame(maxWidth: .infinity)
                // Запас сверху под свечение значка: строка формы обрезает всё, что за её краем.
                .padding(.top, DS.s32)
                .padding(.bottom, DS.s4)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .animation(.snappy, value: goal.target)
                }
                Section {
                    GoalPhotoRow(goal: $goal)
                    IconField(symbol: "textformat") { TextField(String(localized: "Название"), text: $goal.name) }
                        .onChange(of: goal.name) { _, n in applyGuess(n) }
                    if isNew && goal.name.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: DS.s8) {
                                ForEach(GoalIdeas.list, id: \.name) { idea in
                                    Button {
                                        goal.name = idea.name; goal.symbol = idea.symbol; goal.colorHex = idea.color; autoIcon = true
                                    } label: {
                                        Label(idea.name, systemImage: idea.symbol).font(.subheadline.weight(.semibold))
                                            .padding(.horizontal, DS.s12).frame(minHeight: 34)
                                            .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                                    }
                                    .buttonStyle(PressStyle())
                                }
                            }
                        }
                        .listRowInsets(EdgeInsets(top: DS.s8, leading: DS.s12, bottom: DS.s8, trailing: DS.s12))
                    }
                    Button { targetPad = true } label: {
                        IconField(symbol: "banknote.fill") {
                            Text(String(localized: "Сколько нужно")).foregroundStyle(Palette.ink)
                            Spacer()
                            Text(goal.target > 0 ? Money.format(goal.target, goal.currency) : String(localized: "Указать"))
                                .monospacedDigit().foregroundStyle(goal.target > 0 ? Palette.ink : Palette.muted)
                            Image(systemName: "chevron.right").font(.caption.weight(.bold)).foregroundStyle(Palette.faint)
                        }
                    }
                    IconField(symbol: "dollarsign.arrow.circlepath") { CurrencyMenu(code: $goal.currency) }
                }
                Section {
                    IconField(symbol: "calendar") { Toggle(String(localized: "Срок"), isOn: $hasDeadline.animation()) }
                    if hasDeadline {
                        HStack(spacing: DS.s8) {
                            ForEach([3, 6, 12, 24], id: \.self) { m in
                                let date = Cal.current.date(byAdding: .month, value: m, to: Date()) ?? Date()
                                let on = goal.deadline.map { Cal.current.isDate($0, equalTo: date, toGranularity: .day) } ?? false
                                Button { goal.deadline = date } label: {
                                    Text(m < 12 ? String(localized: "\(m) мес.") : String(localized: "\(m / 12) г."))
                                        .font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 34)
                                        .background(Capsule().fill(on ? Palette.control : Palette.ink.opacity(0.08)))
                                        .foregroundStyle(on ? Palette.onControl : Palette.ink)
                                }
                                .buttonStyle(PressStyle())
                            }
                        }
                    }
                    if hasDeadline {
                        IconField(symbol: "flag.fill") {
                            DatePicker(String(localized: "К какому числу"), selection: Binding(get: { goal.deadline ?? Cal.current.date(byAdding: .month, value: 6, to: Date()) ?? Date() },
                                                                           set: { goal.deadline = $0 }),
                                       in: Date()..., displayedComponents: .date)
                        }
                    }
                } footer: {
                    if hasDeadline, goal.target > 0, let m = GoalMath.perMonth(withDeadline(goal)) {
                        Text(String(localized: "Нужно откладывать примерно \(Money.format(m, goal.currency)) в месяц."))
                    }
                }
                Section {
                    IconField(symbol: "building.columns.fill") {
                        Picker(String(localized: "Счёт цели"), selection: $goal.accountID) {
                            Text(String(localized: "Без счёта")).tag(UUID?.none)
                            ForEach(store.data.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(Optional(a.id)) }
                        }
                        .pickerValueOnly()
                    }
                    IconField(symbol: "arrow.up.right.circle.fill") { Toggle(String(localized: "Пополнения — это расход"), isOn: Binding(get: { goal.countsAsExpense == true }, set: { goal.countsAsExpense = $0 ? true : nil })) }
                } footer: {
                    Text(String(localized: "Со счётом цели пополнение станет переводом с основного счёта. Если пополнения — расход, они попадут в траты месяца."))
                }
                Section(String(localized: "Цвет")) { SwatchRow(hex: $goal.colorHex) }
                Section(String(localized: "Иконка")) {
                    SymbolGrid(symbol: Binding(get: { goal.symbol }, set: { goal.symbol = $0; autoIcon = false }), color: Color(hex: goal.colorHex))
                }
                if !isNew {
                    Section { Button(String(localized: "Удалить цель"), role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новая цель") : String(localized: "Цель"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }
                        .disabled(goal.name.trimmingCharacters(in: .whitespaces).isEmpty || goal.target <= 0)
                }
            }
            .sheet(isPresented: $targetPad) {
                GoalTargetPad(title: String(localized: "Сколько нужно"), value: goal.target, currency: goal.currency, hint: { v in
                    guard v > 0 else { return nil }
                    var g = withDeadline(goal); g.target = v
                    if hasDeadline, let m = GoalMath.perMonth(g) { return String(localized: "≈ \(Money.format(m, goal.currency)) в месяц") }
                    return store.data.workHours(v, goal.currency)
                }) { v in goal.target = v }
            }
            .confirmationDialog(String(localized: "Удалить «\(goal.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    let g = goal
                    store.change { d in
                        d.goals.removeAll { $0.id == g.id }
                        d.log(.deleted, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
                    }
                    dismiss()
                }
            }
        }
    }

    private func applyGuess(_ name: String) {
        guard autoIcon else { return }
        withAnimation(.spring(duration: 0.45)) {
            if let g = GoalIconGuess.guess(name) { goal.symbol = g.symbol; goal.colorHex = g.color }
            else if !GoalIdeas.list.contains(where: { $0.symbol == goal.symbol && $0.name == name }) { goal.symbol = "target" }
        }
    }

    private func withDeadline(_ g: Goal) -> Goal {
        var g = g
        if g.deadline == nil { g.deadline = Cal.current.date(byAdding: .month, value: 6, to: Date()) }
        return g
    }

    private func save() {
        var g = goal
        g.name = g.name.trimmingCharacters(in: .whitespaces)
        if !hasDeadline { g.deadline = nil } else if g.deadline == nil { g.deadline = Cal.current.date(byAdding: .month, value: 6, to: Date()) }
        store.change { d in
            if let i = d.goals.firstIndex(where: { $0.id == g.id }) {
                d.goals[i] = g
                d.log(.edited, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
            } else {
                d.goals.append(g)
                d.log(.added, type: String(localized: "Цель"), title: g.name, amount: g.target, currency: g.currency, symbol: g.symbol, color: g.colorHex)
            }
        }
        store.show(isNew ? String(localized: "Цель создана") : String(localized: "Сохранено"), symbol: "target")
        dismiss()
    }
}


/// Искра на конце прогресса цели: медленно мерцает, показывает, докуда дошли.
private struct GoalSpark: View {
    var progress: Double
    var tint: Color
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { g in
            let r = min(g.size.width, g.size.height) / 2 - 10
            let a: Double = min(max(progress, 0), 1) * 2 * .pi
            ZStack {
                Circle().fill(tint.opacity(0.35)).frame(width: 26, height: 26).scaleEffect(on ? 1.3 : 0.8).opacity(on ? 0.2 : 0.8)
                Circle().fill(.white).frame(width: 8, height: 8).shadow(color: tint, radius: 8)
            }
            .position(x: g.size.width / 2 + r * CGFloat(sin(a)), y: g.size.height / 2 - r * CGFloat(cos(a)))
            .opacity(progress > 0.005 ? 1 : 0)
        }
        .animation(.spring(duration: 0.8), value: progress)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) { on = true }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
