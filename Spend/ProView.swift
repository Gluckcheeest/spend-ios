import SwiftUI
import StoreKit
import UserNotifications

/// Покупки через StoreKit 2. Продукты появятся после настройки в App Store Connect:
/// com.gluckcheeest.spend.pro.monthly (3,99 €/мес), com.gluckcheeest.spend.pro.yearly (19,99 €/год) — одна группа подписок —
/// и com.gluckcheeest.spend.pro.lifetime (24,99 €, навсегда).
/// Pro Family — та же группа подписок: com.gluckcheeest.spend.family.monthly (6,99 €/мес)
/// и com.gluckcheeest.spend.family.yearly (39,99 €/год); «Семейный доступ» включается только у них.
@Observable
@MainActor
final class ProStore {
    static let monthlyID = "com.gluckcheeest.spend.pro.monthly"
    static let lifetimeID = "com.gluckcheeest.spend.pro.lifetime"
    static let yearlyID = "com.gluckcheeest.spend.pro.yearly"
    static let familyMonthlyID = "com.gluckcheeest.spend.family.monthly"
    static let familyYearlyID = "com.gluckcheeest.spend.family.yearly"
    static let familyIDs: Set<String> = [familyMonthlyID, familyYearlyID]
    static let subscriptionIDs: Set<String> = [monthlyID, yearlyID, familyMonthlyID, familyYearlyID]
    static let allIDs: [String] = [monthlyID, yearlyID, lifetimeID, familyMonthlyID, familyYearlyID]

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
    @State private var redeem = false
    @State private var family = false

    /// Цвета Pro: тёплый градиент «углей» — от золота к кораллу и фиолетовому.
    static let ember: [Color] = [Color(hex: 0xFFC56B), Color(hex: 0xFF7A59), Color(hex: 0xC86BFA)]

    /// Цвет Pro — акцент приложения: экран выглядит частью Embera, а не отдельной рекламой.
    private var tint: Color { Palette.accent }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s20) {
                ProHero(isPro: pro.isPro, trialEnds: pro.trialEnds,
                        family: pro.isPro ? ProStore.familyIDs.contains(pro.activeProductID ?? "") : family)
                if let reason {
                    Label(reason, systemImage: "lock.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                        .padding(DS.s12).frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(tint.opacity(0.14)))
                }
                if !pro.isPro { plans }
                comparison
                trustRow
                if let a = pro.activeProductID, ProStore.subscriptionIDs.contains(a) {
                    Button(String(localized: "Управлять подпиской")) { manage = true }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        .frame(maxWidth: .infinity)
                }
                if let m = pro.message {
                    Text(m).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.control)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity)
                }
                HStack(spacing: DS.s16) {
                    Button(String(localized: "Восстановить покупки")) { Task { await pro.restore() } }
                    Button(String(localized: "Промокод")) { redeem = true }
                    Link(String(localized: "Условия"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                }
                .lineLimit(1).minimumScaleFactor(0.75)
                .font(.caption).foregroundStyle(Palette.muted)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, DS.s20)
            .padding(.bottom, DS.s20)
        }
        .scrollIndicators(.hidden)
        // Кнопка покупки всегда под пальцем; список уходит под неё.
        .safeAreaInset(edge: .bottom, spacing: 0) { if !pro.isPro { buyBar } }
        .overlay(alignment: .topTrailing) {
            GlassButton(symbol: "xmark", size: 40) { dismiss() }.padding(DS.s16)
        }
        .background { ProBackdrop().ignoresSafeArea() }
        .presentationBackground(Palette.bg)
        .task { await pro.load() }
        .manageSubscriptionsSheet(isPresented: $manage)
        // Код предложения из App Store Connect: Apple сама показывает поле ввода и активирует покупку.
        .offerCodeRedemption(isPresented: $redeem) { _ in Task { await pro.restore() } }
    }

    /// Честное сравнение: что есть бесплатно и что открывает Pro. Свои занятые лимиты видны прямо в строке.
    private var comparison: some View {
        let d = SharedStore.load()
        let limits: [(String, String, Int, FreeLimits.Kind)] = [
            ("creditcard.fill", String(localized: "Счета"), d.accounts.count, .accounts),
            ("target", String(localized: "Цели"), d.goals.count, .goals),
            ("arrow.clockwise", String(localized: "Регулярные платежи"), d.recurring.count, .recurring),
            ("square.on.square", String(localized: "Шаблоны"), d.templates.count, .templates),
            ("gift.fill", String(localized: "Хотелки"), d.wishes.count, .wishes),
            ("checklist", String(localized: "Трекеры"), d.trackers.count, .trackers),
        ]
        let only: [(String, String)] = [
            ("apple.logo", String(localized: "Apple Pay автоимпорт")),
            ("square.grid.2x2.fill", String(localized: "Все виджеты")),
            ("chart.bar.xaxis", String(localized: "Глубокая аналитика")),
            ("person.2.fill", String(localized: "Семейный доступ")),
        ]
        return VStack(spacing: 0) {
            HStack {
                Text(String(localized: "Бесплатная версия")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Text(verbatim: "Pro").font(.caption.weight(.heavy)).foregroundStyle(tint)
                    .frame(width: 56)
            }
            .padding(.horizontal, DS.s16).padding(.vertical, DS.s10)
            ForEach(only, id: \.1) { r in
                compareRow(r.0, r.1) {
                    Image(systemName: "minus").foregroundStyle(Palette.faint)
                }
            }
            ForEach(limits, id: \.1) { r in
                let lim = FreeLimits.limit(r.3)
                compareRow(r.0, r.1) {
                    Text(verbatim: pro.isPro ? "\(lim)" : "\(min(r.2, lim)) / \(lim)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(!pro.isPro && r.2 >= lim ? Palette.amber : Palette.muted)
                }
            }
        }
        .padding(.bottom, DS.s6)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
    }

    private func compareRow<F: View>(_ symbol: String, _ title: String, @ViewBuilder free: () -> F) -> some View {
        VStack(spacing: 0) {
            Divider().overlay(Palette.ink.opacity(0.04)).padding(.leading, 52)
            HStack(spacing: DS.s12) {
                Image(systemName: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                    .frame(width: 24)
                Text(title).font(.subheadline).foregroundStyle(Palette.ink)
                    .lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
                free().frame(minWidth: 52, alignment: .trailing)
                Image(systemName: "checkmark").font(.subheadline.weight(.bold)).foregroundStyle(tint)
                    .frame(width: 56)
            }
            .padding(.horizontal, DS.s16).padding(.vertical, DS.s10)
        }
    }

    /// Три коротких обещания вместо рекламных лозунгов.
    private var trustRow: some View {
        let items: [(String, String)] = [
            ("lock.shield.fill", String(localized: "Ваши данные — ваши")),
            ("xmark.circle", String(localized: "Отмена в любой момент")),
            family ? ("person.2.fill", String(localized: "Одна покупка — до 6 человек в семье"))
                   : ("icloud.fill", String(localized: "На всех ваших устройствах")),
        ]
        return VStack(alignment: .leading, spacing: DS.s10) {
            ForEach(items, id: \.1) { i in
                Label(i.1, systemImage: i.0).font(.footnote).foregroundStyle(Palette.muted)
            }
        }
        .padding(.horizontal, DS.s4)
    }

    /// Нижняя панель: одна спокойная кнопка в цвет акцента и честная строка под ней.
    private var buyBar: some View {
        let product = pro.products.first { $0.id == selected }
        let title = product == nil ? (pro.loading ? String(localized: "Загрузка…") : String(localized: "Скоро в App Store"))
            : (selected == ProStore.lifetimeID ? String(localized: "Купить навсегда")
               : (trialDays != nil ? String(localized: "Попробовать бесплатно") : String(localized: "Оформить подписку")))
        return VStack(spacing: DS.s8) {
            Button { if let product { Task { await pro.buy(product) } } } label: {
                Text(title).font(.headline).foregroundStyle(Color.black.opacity(0.85))
                    .frame(maxWidth: .infinity).frame(height: DS.controlL)
                    .primaryFill(tint)
            }
            .buttonStyle(PressStyle())
            .opacity(product == nil ? 0.55 : 1)
            .disabled(product == nil)
            Text(pro.products.isEmpty && !pro.loading
                 ? String(localized: "Покупки станут доступны после публикации приложения в App Store.")
                 : (selected == ProStore.lifetimeID ? String(localized: "Одна оплата · выгоднее всего") : String(localized: "Отмена в любой момент")))
                .font(.caption).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
        }
        .padding(.horizontal, DS.s20).padding(.top, DS.s16).padding(.bottom, DS.s8)
        .background {
            LinearGradient(stops: [.init(color: Palette.bg.opacity(0), location: 0), .init(color: Palette.bg, location: 0.3)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    /// Пробный период: из App Store, а пока продуктов нет — 7 дней, как будет настроено.
    private var trialDays: Int? {
        guard pro.trialEligible else { return nil }
        if pro.products.isEmpty { return 7 }
        return pro.trialDays(pro.products.first { $0.id == (selectedIsSub ? selected : (family ? ProStore.familyMonthlyID : ProStore.monthlyID)) })
    }

    private var selectedIsSub: Bool { ProStore.subscriptionIDs.contains(selected) }

    /// Годовая подписка: цена за месяц и экономия против помесячной оплаты.
    private var yearly: (perMonth: String, saving: Int) {
        let m = pro.products.first { $0.id == (family ? ProStore.familyMonthlyID : ProStore.monthlyID) }
        let y = pro.products.first { $0.id == (family ? ProStore.familyYearlyID : ProStore.yearlyID) }
        if let m, let y, m.price > 0 {
            let per = y.price / 12
            let saving = 1 - NSDecimalNumber(decimal: y.price).doubleValue / (NSDecimalNumber(decimal: m.price).doubleValue * 12)
            return (per.formatted(y.priceFormatStyle), Int((saving * 100).rounded()))
        }
        // Пока продуктов нет — по ценам, которые будут в App Store.
        let (fm, fy) = family ? (6.99, 39.99) : (3.99, 19.99)
        return (Money.format(fy / 12, "EUR"), Int(((1 - fy / (fm * 12)) * 100).rounded()))
    }

    @ViewBuilder private var plans: some View {
        // Pro — для себя, Pro Family — для всей группы «Семейного доступа» Apple.
        Segments(selection: Binding(get: { family }, set: { v in
            family = v
            selected = v ? ProStore.familyYearlyID : ProStore.yearlyID
        }), items: [(false, "Pro"), (true, "Pro Family")], height: 42)
        if family {
            HStack(alignment: .top, spacing: DS.s12) {
                Image(systemName: "person.3.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .frame(width: DS.iconS, height: DS.iconS)
                    .background(Circle().fill(Palette.ink.opacity(0.06)))
                VStack(alignment: .leading, spacing: DS.s4) {
                    Text(String(localized: "До 6 человек — у каждого свой Pro")).font(.subheadline.weight(.semibold))
                    Text(String(localized: "Подписка работает у всех, кто состоит с вами в одной группе «Семейного доступа» Apple. Данные у каждого свои."))
                        .font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                    Link(String(localized: "Как настроить семейный доступ"), destination: URL(string: "https://support.apple.com/HT201088")!)
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.control)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .card()
        }
        if let days = trialDays, selectedIsSub { trialTimeline(days) }
        VStack(spacing: DS.s10) {
            if family {
                let y = yearly
                plan(id: ProStore.familyYearlyID, title: String(localized: "Год"), price: y.perMonth,
                     priceNote: String(localized: "в месяц"),
                     note: String(localized: "\(price(ProStore.familyYearlyID, fallback: "39,99 €")) в год · дешевле помесячной"),
                     badge: String(localized: "−\(y.saving)%"))
                plan(id: ProStore.familyMonthlyID, title: String(localized: "Месяц"), price: price(ProStore.familyMonthlyID, fallback: "6,99 €"),
                     priceNote: String(localized: "в месяц"),
                     note: trialDays.map { String(localized: "\($0) дней бесплатно, потом помесячно") } ?? String(localized: "Отмена в любой момент"),
                     badge: nil)
            } else {
            plan(id: ProStore.monthlyID, title: String(localized: "Месяц"), price: price(ProStore.monthlyID, fallback: "3,99 €"),
                 priceNote: String(localized: "в месяц"),
                 note: trialDays.map { String(localized: "\($0) дней бесплатно, потом помесячно") } ?? String(localized: "Отмена в любой момент"),
                 badge: nil)
            let y = yearly
            plan(id: ProStore.yearlyID, title: String(localized: "Год"), price: y.perMonth,
                 priceNote: String(localized: "в месяц"),
                 note: String(localized: "\(price(ProStore.yearlyID, fallback: "19,99 €")) в год · дешевле помесячной"),
                 badge: String(localized: "−\(y.saving)%"))
            plan(id: ProStore.lifetimeID, title: String(localized: "Навсегда"), price: price(ProStore.lifetimeID, fallback: "24,99 €"),
                 note: String(localized: "Одна оплата · выгоднее всего"), badge: String(localized: "Лучшая цена"))
            }
        }
        if trialDays != nil, selectedIsSub {
            Toggle(String(localized: "Напомнить за 2 дня до оплаты"), isOn: Binding(get: { remindTrial }, set: { v in
                remindTrial = v
                TrialReminder.enabled = v
                if !v { TrialReminder.cancel() } else if let end = pro.trialEnds { TrialReminder.schedule(ends: end) }
            }))
            .font(.subheadline)
            .padding(.horizontal, DS.s4)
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
            ("creditcard.fill", DayFormat.dayMonth(charge), String(localized: "Первое списание \(price(selected, fallback: Self.fallbackPrice(selected))). Отмена — в любой момент до этого"), Palette.coral),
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

    static func fallbackPrice(_ id: String) -> String {
        switch id {
        case ProStore.yearlyID: "19,99 €"
        case ProStore.familyMonthlyID: "6,99 €"
        case ProStore.familyYearlyID: "39,99 €"
        default: "3,99 €"
        }
    }

    private func price(_ id: String, fallback: String) -> String {
        pro.products.first { $0.id == id }?.displayPrice ?? fallback
    }

    private func plan(id: String, title: String, price: String, priceNote: String? = nil, note: String, badge: String?) -> some View {
        let on = selected == id
        return Button { withAnimation(.snappy) { selected = id } } label: {
            HStack(spacing: DS.s14) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(on ? tint : Palette.faint)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: DS.s2) {
                    HStack(spacing: DS.s8) {
                        Text(title).font(.headline).foregroundStyle(Palette.ink)
                        if let badge {
                            Text(badge).font(.caption2.weight(.bold))
                                .padding(.horizontal, DS.s6).padding(.vertical, DS.s2)
                                .background(Capsule().fill(tint.opacity(0.18))).foregroundStyle(tint)
                        }
                    }
                    Text(note).font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: DS.s8)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(price).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink).monospacedDigit()
                    if let priceNote { Text(priceNote).font(.caption2).foregroundStyle(Palette.muted) }
                }
            }
            .padding(.horizontal, DS.s16).padding(.vertical, DS.s14)
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
            .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(tint.opacity(on ? 0.1 : 0)))
            .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                .strokeBorder(on ? tint : Palette.ink.opacity(0.06), lineWidth: on ? 1.5 : 1))
        }
        .buttonStyle(PressStyle())
        .sensoryFeedback(.selection, trigger: on)
    }
}

/// Шапка Pro: вместо абстрактного шара — сам продукт. Два живых фрагмента Embera
/// (кольцо бюджета и трата, записанная из Apple Pay) и спокойный заголовок слева.
private struct ProHero: View {
    var isPro: Bool
    var trialEnds: Date?
    var family = false
    @Environment(SpendStore.self) private var store: SpendStore?
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let tint = Palette.accent
        let base = store?.data.base ?? "EUR"
        VStack(alignment: .leading, spacing: DS.s16) {
            ZStack {
                // Кольцо бюджета — главный экран в миниатюре.
                HStack(spacing: DS.s12) {
                    ProgressRing(progress: 0.64, lineWidth: 7, tint: tint, tint2: Palette.accent3)
                        .frame(width: 54, height: 54)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(String(localized: "Осталось")).font(.caption).foregroundStyle(Palette.muted)
                        Text(Money.format(1240, base)).font(.system(.title3, design: .rounded, weight: .bold)).monospacedDigit()
                    }
                    Spacer(minLength: 0)
                }
                .padding(DS.s14)
                .frame(width: 230)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
                .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.ink.opacity(0.06)))
                .rotationEffect(.degrees(shown ? -4 : 0))
                .offset(x: shown ? -46 : 0, y: shown ? -26 : 0)

                // Трата, которая записалась сама.
                HStack(spacing: DS.s10) {
                    Image(systemName: "apple.logo").font(.subheadline.weight(.bold)).foregroundStyle(Color.black.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(tint))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(String(localized: "Записано автоматически")).font(.caption.weight(.semibold))
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Text(String(localized: "Кафе")).font(.caption2).foregroundStyle(Palette.muted)
                    }
                    Spacer(minLength: DS.s6)
                    Text(Money.format(-4.8, base)).font(.subheadline.weight(.semibold)).monospacedDigit()
                }
                .padding(DS.s12)
                .frame(width: 236)
                .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.cardHi))
                .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(tint.opacity(0.25)))
                .shadow(color: .black.opacity(0.25), radius: 16, y: 8)
                .rotationEffect(.degrees(shown ? 3 : 0))
                .offset(x: shown ? 40 : 0, y: shown ? 40 : 0)
                .opacity(shown ? 1 : 0)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 176)
            .padding(.top, DS.s40)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: DS.s6) {
                HStack(spacing: DS.s8) {
                    Text(verbatim: "Embera").font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text(verbatim: family ? "PRO FAMILY" : "PRO").font(.system(.subheadline, design: .rounded, weight: .heavy))
                        .foregroundStyle(Color.black.opacity(0.85))
                        .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                        .background(Capsule().fill(tint))
                }
                Text(isPro ? String(localized: "У вас Pro. Спасибо, что поддерживаете Embera!") : String(localized: "Всё, чтобы деньги считались сами"))
                    .font(.body).foregroundStyle(Palette.muted)
                if let end = trialEnds {
                    Label(String(localized: "Пробный период до \(DayFormat.dayMonth(end))"), systemImage: "gift.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                }
            }
        }
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(.spring(duration: 0.7, bounce: 0.25).delay(0.15)) { shown = true } }
        }
    }
}

/// Фон Pro: обычный фон приложения с одним мягким светом акцента сверху.
private struct ProBackdrop: View {
    var body: some View {
        ZStack(alignment: .top) {
            Palette.bg
            Ellipse().fill(Palette.accent.opacity(0.22)).frame(width: 520, height: 360).blur(radius: 110).offset(y: -170)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
