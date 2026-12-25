import SwiftUI
import StoreKit
import UserNotifications

/// Покупки через StoreKit 2. Продукты появятся после настройки в App Store Connect:
/// com.gluckcheeest.spend.pro.monthly (3,99 €/мес), com.gluckcheeest.spend.pro.yearly (19,99 €/год) — одна группа подписок —
/// и com.gluckcheeest.spend.pro.lifetime (24,99 €, навсегда).
/// В App Store Connect для обоих включается «Семейный доступ».
@Observable
@MainActor
final class ProStore {
    static let monthlyID = "com.gluckcheeest.spend.pro.monthly"
    static let lifetimeID = "com.gluckcheeest.spend.pro.lifetime"
    static let yearlyID = "com.gluckcheeest.spend.pro.yearly"
    static let subscriptionIDs: Set<String> = [monthlyID, yearlyID]
    static let allIDs: [String] = [monthlyID, yearlyID, lifetimeID]

    var products: [Product] = []
    var isPro = UserDefaults.standard.bool(forKey: "isPro")
    /// Пробный период: доступен ли новому пользователю и когда заканчивается текущий.
    var trialEligible = true
    var trialEnds: Date?
    var activeProductID: String?
    var loading = false
    var message: String?
    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refreshEntitlements()
            }
        }
    }

    func load() async {
        loading = true
        defer { loading = false }
        products = ((try? await Product.products(for: Self.allIDs)) ?? [])
            .sorted { $0.price < $1.price }
        // Лимиты бесплатной версии включаются, только когда покупки реально доступны в App Store.
        UserDefaults.standard.set(!products.isEmpty, forKey: FreeLimits.storeReadyKey)
        if let sub = products.first(where: { Self.subscriptionIDs.contains($0.id) })?.subscription {
            trialEligible = await sub.isEligibleForIntroOffer
        }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var pro = false
        var trialEnd: Date?
        var active: String?
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, Self.allIDs.contains(t.productID), t.revocationDate == nil {
                pro = true
                active = t.productID
                if t.offer?.type == .introductory, let exp = t.expirationDate, exp > Date() { trialEnd = exp }
            }
        }
        trialEnds = trialEnd
        activeProductID = active
        if let trialEnd { TrialReminder.schedule(ends: trialEnd) } else { TrialReminder.cancel() }
        isPro = pro
        UserDefaults.standard.set(pro, forKey: "isPro")
    }

    func buy(_ p: Product) async {
        do {
            let result = try await p.purchase()
            switch result {
            case .success(let v):
                if case .verified(let t) = v { await t.finish() }
                await refreshEntitlements()
                if let end = trialEnds {
                    message = String(localized: "Пробный период до \(DayFormat.dayMonth(end)). Напомним за 2 дня до списания.")
                } else if isPro {
                    message = String(localized: "Добро пожаловать в Embera Pro!")
                }
            case .pending: message = String(localized: "Покупка ожидает подтверждения.")
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            message = String(localized: "Не получилось: \(error.localizedDescription)")
        }
    }

    /// Длина пробного периода из App Store Connect (например, 7 дней).
    func trialDays(_ p: Product?) -> Int? {
        guard let offer = p?.subscription?.introductoryOffer, offer.paymentMode == .freeTrial else { return nil }
        let v = offer.period.value
        switch offer.period.unit {
        case .day: return v
        case .week: return v * 7
        case .month: return v * 30
        case .year: return v * 365
        @unknown default: return nil
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
        message = isPro ? String(localized: "Покупки восстановлены.") : String(localized: "Покупок не найдено.")
    }
}

/// Честный триал: напоминание за 2 дня до первого списания.
enum TrialReminder {
    static let id = "spend.trial.end"

    static var enabled: Bool {
        get { !UserDefaults.standard.bool(forKey: "trialReminderOff") }
        set { UserDefaults.standard.set(!newValue, forKey: "trialReminderOff") }
    }

    static func schedule(ends: Date) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard enabled else { return }
        let cal = Cal.current
        guard let day = cal.date(byAdding: .day, value: -2, to: ends),
              var fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: day) else { return }
        if fire <= Date() { fire = Date().addingTimeInterval(60 * 60) }
        guard fire < ends else { return }
        Task {
            _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Пробный период Embera Pro заканчивается")
            content.body = String(localized: "\(DayFormat.dayMonth(ends)) начнётся платная подписка. Отменить можно в Настройках → Apple ID → Подписки.")
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

struct ProView: View {
    /// Почему открылся экран — например, упёрлись в лимит.
    var reason: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var pro = ProStore()
    @State private var selected = ProStore.yearlyID
    @State private var manage = false
    @State private var remindTrial = TrialReminder.enabled

    private let features: [(String, String, String)] = [
        ("infinity", String(localized: "Без ограничений"), String(localized: "Счета, цели, трекеры и шаблоны — сколько угодно")),
        ("apple.logo", String(localized: "Apple Pay автоимпорт"), String(localized: "Покупки записываются сами, с категориями по правилам")),
        ("square.grid.2x2.fill", String(localized: "Все виджеты"), String(localized: "Экран «Домой», блокировки и Пункт управления")),
        ("chart.bar.xaxis", String(localized: "Глубокая аналитика"), String(localized: "Прогноз, сравнение периодов, оценка финансов")),
        ("person.2.fill", String(localized: "Семейный доступ"), String(localized: "Одна покупка — до 6 человек в семье")),
        ("lock.shield.fill", String(localized: "Ваши данные — ваши"), String(localized: "Без рекламы и без отправки трат на серверы")),
    ]

    private let capsules: [(String, String)] = [
        ("doc.viewfinder", String(localized: "Скан чеков")), ("mic.fill", String(localized: "Голос")), ("sparkles", String(localized: "Инсайты")),
        ("icloud.fill", String(localized: "Автокопия")), ("gift.fill", String(localized: "Хотелки")), ("arrow.left.arrow.right", String(localized: "Мультивалютность")),
        ("bell.badge.fill", String(localized: "Напоминания")), ("magnifyingglass", String(localized: "Поиск в iPhone")), ("leaf.fill", String(localized: "Отказ от привычек")),
        ("target", String(localized: "Цели")), ("chart.pie.fill", String(localized: "Бюджеты")), ("faceid", String(localized: "Face ID")),
    ]

    /// Сколько уже занято в бесплатной версии.
    private var usage: some View {
        let d = SharedStore.load()
        let rows: [(String, Int, FreeLimits.Kind)] = [
            (String(localized: "Счета"), d.accounts.count, .accounts), (String(localized: "Цели"), d.goals.count, .goals),
            (String(localized: "Регулярные платежи"), d.recurring.count, .recurring), (String(localized: "Шаблоны"), d.templates.count, .templates),
            (String(localized: "Хотелки"), d.wishes.count, .wishes), (String(localized: "Трекеры"), d.trackers.count, .trackers),
        ]
        return VStack(alignment: .leading, spacing: DS.s12) {
            Text(String(localized: "Бесплатная версия")).font(.headline)
            ForEach(rows, id: \.0) { r in
                let lim = FreeLimits.limit(r.2)
                VStack(alignment: .leading, spacing: DS.s4) {
                    HStack {
                        Text(r.0).font(.subheadline)
                        Spacer()
                        Text("\(min(r.1, lim)) / \(lim)").font(.subheadline.monospacedDigit()).foregroundStyle(r.1 >= lim ? Palette.amber : Palette.muted)
                    }
                    RulerBar(fraction: (Double(min(r.1, lim))) / max(Double(lim), 0.0001)).tint(r.1 >= lim ? Palette.amber : Palette.accent)
                }
            }
        }
        .card()
    }

    var body: some View {
        ZStack {
            Color.clear.backdrop(Palette.amber)
            RadialGradient(colors: [Palette.amber.opacity(0.28), .clear], center: .top, startRadius: 0, endRadius: 420).ignoresSafeArea()
            ScrollView {
                VStack(spacing: DS.s24) {
                    HStack {
                        Spacer()
                        GlassButton(symbol: "xmark", size: 40) { dismiss() }
                    }
                    Image(systemName: "crown.fill").font(.system(size: DS.fixed(54))).foregroundStyle(Palette.amber)
                        .shadow(color: Palette.amber.opacity(0.6), radius: 20)
                    VStack(spacing: DS.s6) {
                        Text("Embera Pro").font(.system(.largeTitle, design: .rounded, weight: .bold))
                        Text(pro.isPro ? String(localized: "У вас Pro. Спасибо, что поддерживаете Embera!") : String(localized: "Всё, чтобы деньги считались сами"))
                            .font(.body).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                        if let end = pro.trialEnds {
                            Label(String(localized: "Пробный период до \(DayFormat.dayMonth(end))"), systemImage: "gift.fill")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.amber).padding(.top, DS.s4)
                        }
                    }
                    if let reason {
                        Label(reason, systemImage: "lock.fill")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.amber)
                            .padding(DS.s12).frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.amber.opacity(0.12)))
                    }
                    FeatureMarquee(items: capsules).padding(.horizontal, -20)
                    VStack(alignment: .leading, spacing: DS.s16) {
                        ForEach(features.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: DS.s14) {
                                Image(systemName: features[i].0).font(.system(.body, weight: .semibold)).foregroundStyle(Palette.amber)
                                    .frame(width: DS.iconM, height: DS.iconM).background(IconPlate(tint: Palette.amber))
                                VStack(alignment: .leading, spacing: DS.s2) {
                                    Text(features[i].1).font(.headline)
                                    Text(features[i].2).font(.subheadline).foregroundStyle(Palette.muted)
                                }
                            }
                        }
                    }
                    .card()

                    if !pro.isPro { usage }
                    if !pro.isPro { plans }
                    if let a = pro.activeProductID, ProStore.subscriptionIDs.contains(a) {
                        Button(String(localized: "Управлять подпиской")) { manage = true }
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                    }

                    if let m = pro.message {
                        Text(m).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control).multilineTextAlignment(.center)
                    }
                    HStack(spacing: DS.s20) {
                        Button(String(localized: "Восстановить покупки")) { Task { await pro.restore() } }
                        Link(String(localized: "Условия"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    }
                    .font(.caption).foregroundStyle(Palette.muted)
                }
                .padding(DS.s20)
            }
        }
        .task { await pro.load() }
        .manageSubscriptionsSheet(isPresented: $manage)
    }

    /// Пробный период: из App Store, а пока продуктов нет — 7 дней, как будет настроено.
    private var trialDays: Int? {
        guard pro.trialEligible else { return nil }
        if pro.products.isEmpty { return 7 }
        return pro.trialDays(pro.products.first { $0.id == (selectedIsSub ? selected : ProStore.monthlyID) })
    }

    private var selectedIsSub: Bool { ProStore.subscriptionIDs.contains(selected) }

    /// Годовая подписка: цена за месяц и экономия против помесячной оплаты.
    private var yearly: (perMonth: String, saving: Int) {
        let m = pro.products.first { $0.id == ProStore.monthlyID }
        let y = pro.products.first { $0.id == ProStore.yearlyID }
        if let m, let y, m.price > 0 {
            let per = y.price / 12
            let saving = 1 - NSDecimalNumber(decimal: y.price).doubleValue / (NSDecimalNumber(decimal: m.price).doubleValue * 12)
            return (per.formatted(y.priceFormatStyle), Int((saving * 100).rounded()))
        }
        // Пока продуктов нет — по ценам, которые будут в App Store.
        return (Money.format(19.99 / 12, "EUR"), Int(((1 - 19.99 / (3.99 * 12)) * 100).rounded()))
    }

    @ViewBuilder private var plans: some View {
        if let days = trialDays, selectedIsSub { trialTimeline(days) }
        VStack(spacing: DS.s10) {
            let y = yearly
            plan(id: ProStore.yearlyID, title: String(localized: "Год"), price: y.perMonth,
                 priceNote: String(localized: "в месяц"),
                 note: String(localized: "\(price(ProStore.yearlyID, fallback: "19,99 €")) в год · дешевле помесячной"),
                 badge: String(localized: "−\(y.saving)%"))
            plan(id: ProStore.monthlyID, title: String(localized: "Месяц"), price: price(ProStore.monthlyID, fallback: "3,99 €"),
                 priceNote: String(localized: "в месяц"),
                 note: trialDays.map { String(localized: "\($0) дней бесплатно, потом помесячно") } ?? String(localized: "Отмена в любой момент"),
                 badge: nil)
            plan(id: ProStore.lifetimeID, title: String(localized: "Навсегда"), price: price(ProStore.lifetimeID, fallback: "24,99 €"),
                 note: String(localized: "Одна оплата · выгоднее всего"), badge: String(localized: "Лучшая цена"))
        }
        if trialDays != nil, selectedIsSub {
            Toggle(String(localized: "Напомнить за 2 дня до оплаты"), isOn: Binding(get: { remindTrial }, set: { v in
                remindTrial = v
                TrialReminder.enabled = v
                if !v { TrialReminder.cancel() } else if let end = pro.trialEnds { TrialReminder.schedule(ends: end) }
            }))
            .font(.subheadline).tint(Palette.amber)
            .padding(.horizontal, DS.s4)
        }
        let product = pro.products.first { $0.id == selected }
        PrimaryButton(title: product == nil ? (pro.loading ? String(localized: "Загрузка…") : String(localized: "Скоро в App Store"))
                      : (selected == ProStore.lifetimeID ? String(localized: "Купить навсегда")
                         : (trialDays != nil ? String(localized: "Попробовать бесплатно") : String(localized: "Оформить подписку"))),
                      tint: Palette.amber) {
            if let product { Task { await pro.buy(product) } }
        }
        .opacity(product == nil ? 0.5 : 1)
        .disabled(product == nil)
        if pro.products.isEmpty && !pro.loading {
            Text(String(localized: "Покупки станут доступны после публикации приложения в App Store.")).font(.caption).foregroundStyle(Palette.faint).multilineTextAlignment(.center)
        }
    }

    /// Честная шкала: что произойдёт и когда.
    private func trialTimeline(_ days: Int) -> some View {
        let cal = Cal.current
        let remind = cal.date(byAdding: .day, value: max(days - 2, 0), to: Date()) ?? Date()
        let charge = cal.date(byAdding: .day, value: days, to: Date()) ?? Date()
        let steps: [(String, String, String, Color)] = [
            ("lock.open.fill", String(localized: "Сегодня"), String(localized: "Полный доступ ко всему Pro"), Palette.accent),
            ("bell.fill", DayFormat.dayMonth(remind), String(localized: "Напомним, что пробный период заканчивается"), Palette.amber),
            ("creditcard.fill", DayFormat.dayMonth(charge), String(localized: "Первое списание \(price(selected, fallback: selected == ProStore.yearlyID ? "19,99 €" : "3,99 €")). Отмена — в любой момент до этого"), Palette.coral),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            Text(String(localized: "Как работает пробный период")).font(.headline).padding(.bottom, DS.s14)
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: DS.s14) {
                    VStack(spacing: 0) {
                        Image(systemName: steps[i].0).font(.system(.subheadline, weight: .bold)).foregroundStyle(.black)
                            .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(steps[i].3))
                        if i < steps.count - 1 {
                            Rectangle().fill(Palette.ink.opacity(0.12)).frame(width: 2, height: 26)
                        }
                    }
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(steps[i].1).font(.subheadline.weight(.semibold))
                        Text(steps[i].2).font(.caption).foregroundStyle(Palette.muted)
                    }
                    .padding(.top, DS.s4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }

    private func price(_ id: String, fallback: String) -> String {
        pro.products.first { $0.id == id }?.displayPrice ?? fallback
    }

    private func plan(id: String, title: String, price: String, priceNote: String? = nil, note: String, badge: String?) -> some View {
        let on = selected == id
        return Button { withAnimation(.snappy) { selected = id } } label: {
            HStack(spacing: DS.s14) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? Palette.amber : Palette.faint)
                VStack(alignment: .leading, spacing: DS.s2) {
                    HStack(spacing: DS.s8) {
                        Text(title).font(.headline).foregroundStyle(Palette.ink)
                        if let badge {
                            Text(badge).font(.caption2.weight(.bold)).padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                                .background(Capsule().fill(Palette.amber)).foregroundStyle(.black)
                        }
                    }
                    Text(note).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text(price).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).monospacedDigit()
                    if let priceNote { Text(priceNote).font(.caption2).foregroundStyle(Palette.muted) }
                }
            }
            .padding(DS.s16)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(on ? Palette.amber : Palette.ink.opacity(0.06), lineWidth: on ? 2 : 1))
        }
        .buttonStyle(PressStyle())
    }
}


/// Две ленты капсул с возможностями, плывущие навстречу друг другу.
struct FeatureMarquee: View {
    let items: [(String, String)]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let half = items.count / 2
        VStack(spacing: DS.s10) {
            row(Array(items.prefix(half)), speed: 28)
            row(Array(items.suffix(items.count - half)), speed: -22)
        }
        .accessibilityHidden(true)
    }

    private func row(_ list: [(String, String)], speed: Double) -> some View {
        MarqueeRow(list: list, speed: speed, paused: reduceMotion)
    }
}

private struct MarqueeRow: View {
    let list: [(String, String)]
    let speed: Double
    let paused: Bool
    @State private var width: CGFloat = 0

    private var strip: some View {
        HStack(spacing: DS.s8) {
            ForEach(list.indices, id: \.self) { i in
                Label(list[i].1, systemImage: list[i].0)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.ink)
                    .padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                    .background(Capsule().fill(Palette.ink.opacity(0.07)))
                    .overlay(Capsule().strokeBorder(Palette.amber.opacity(0.25)))
                    .fixedSize()
            }
        }
        .padding(.trailing, DS.s8)
    }

    var body: some View {
        TimelineView(.animation(paused: paused)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate * abs(speed)
            let x = width > 0 ? CGFloat(t.truncatingRemainder(dividingBy: Double(width))) : 0
            // Лента в overlay — её ширина не раздувает экран.
            Color.clear
                .overlay(alignment: .leading) {
                    HStack(spacing: 0) {
                        strip.onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                        strip
                        strip
                    }
                    .fixedSize()
                    .offset(x: speed > 0 ? -x : x - width)
                }
        }
        .frame(height: 40)
        .clipped()
    }
}
