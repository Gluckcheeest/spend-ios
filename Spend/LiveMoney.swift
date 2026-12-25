import ActivityKit
import SwiftUI

/// Что показывать на экране блокировки и в Dynamic Island.
enum LiveMoneyKind: String, CaseIterable, Identifiable {
    case today, budget, goal, split
    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: return String(localized: "Деньги за сегодня")
        case .budget: return String(localized: "Остаток бюджета")
        case .goal: return String(localized: "Цель")
        case .split: return String(localized: "Общая подписка")
        }
    }

    var subtitle: String {
        switch self {
        case .today: return String(localized: "Траты, доход и сколько можно ещё сегодня")
        case .budget: return String(localized: "Сколько осталось до конца месяца")
        case .goal: return String(localized: "Прогресс ближайшей цели")
        case .split: return String(localized: "Кто уже вернул долю за подписку")
        }
    }

    var symbol: String {
        switch self {
        case .today: return "sun.max.fill"
        case .budget: return "chart.pie.fill"
        case .goal: return "flag.fill"
        case .split: return "person.2.fill"
        }
    }
}

enum LiveMoney {
    static let key = "liveMoneyKind"
    static var kind: LiveMoneyKind? { UserDefaults.standard.string(forKey: key).flatMap(LiveMoneyKind.init) }

    /// Что сейчас показать для выбранного вида. nil — показывать нечего.
    static func state(_ kind: LiveMoneyKind, _ d: AppData) -> (MoneyActivityAttributes.ContentState, String)? {
        let today = Period.day.interval(containing: Date())
        switch kind {
        case .today:
            let spent = d.spent(in: today)
            let income = d.total(.income, in: today)
            if let per = d.perDayAllowance, per > 0 {
                let left = per - spent
                return (.init(value: spent, secondary: income, progress: min(1, spent / per),
                              caption: left >= 0 ? String(localized: "Можно ещё \(Money.format(left, d.base))") : String(localized: "Сверх дня на \(Money.format(-left, d.base))")),
                        String(localized: "Сегодня"))
            }
            return (.init(value: spent, secondary: income, progress: nil, caption: String(localized: "Доход: \(Money.format(income, d.base))")), String(localized: "Сегодня"))
        case .budget:
            guard let b = d.budget, b > 0 else { return nil }
            let left = b - d.spentThisMonth
            let days = max(1, (Cal.current.range(of: .day, in: .month, for: Date())?.count ?? 30) - Cal.current.component(.day, from: Date()) + 1)
            return (.init(value: left, secondary: b, progress: min(1, max(0, d.spentThisMonth / b)),
                          caption: String(localized: "Дней до конца месяца: \(days)")), String(localized: "Бюджет месяца"))
        case .goal:
            guard let g = d.goals.first(where: { !$0.isReached }) else { return nil }
            return (.init(value: g.saved, secondary: g.target, progress: g.target > 0 ? min(1, g.saved / g.target) : nil,
                          caption: String(localized: "Осталось \(Money.format(max(0, g.target - g.saved), g.currency))")), g.name)
        case .split:
            guard let r = d.recurring.first(where: { !($0.splitWith?.isEmpty ?? true) && $0.isActive }) else { return nil }
            let st = d.splitStatus(r)
            let waiting = st.debts.filter { !$0.closed && $0.left > 0.005 }.reduce(0) { $0 + $1.left }
            return (.init(value: waiting, secondary: nil, progress: st.total > 0 ? Double(st.paid) / Double(st.total) : nil,
                          caption: String(localized: "\(st.paid) из \(st.total) оплатили")), r.name)
        }
    }

    static func start(_ kind: LiveMoneyKind, _ d: AppData) {
        UserDefaults.standard.set(kind.rawValue, forKey: key)
        guard ActivityAuthorizationInfo().areActivitiesEnabled, let (s, title) = state(kind, d) else { return }
        Task {
            for a in Activity<MoneyActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) }
            _ = try? Activity.request(attributes: MoneyActivityAttributes(kind: kind.rawValue, title: title, symbol: kind.symbol, currency: d.base),
                                      content: ActivityContent(state: s, staleDate: nil))
        }
    }

    static func stop() {
        UserDefaults.standard.removeObject(forKey: key)
        Task { for a in Activity<MoneyActivityAttributes>.activities { await a.end(nil, dismissalPolicy: .immediate) } }
    }

    /// После каждой записи цифра на экране блокировки обновляется сама.
    static func update(_ d: AppData) {
        guard let kind, let a = Activity<MoneyActivityAttributes>.activities.first, let (s, _) = state(kind, d) else { return }
        guard a.content.state != s else { return }
        Task { await a.update(ActivityContent(state: s, staleDate: nil)) }
    }
}

// MARK: - Выбор

struct LiveMoneyView: View {
    @Environment(SpendStore.self) private var store
    @AppStorage(LiveMoney.key) private var chosen: String = ""

    var body: some View {
        let d = store.data
        GlassList {
            ListIntro(symbol: "livephoto", title: String(localized: "Цифра всегда на виду"), text: String(localized: "Выберите, какая сумма живёт на экране блокировки и в Dynamic Island."), tint: Palette.cyan)
            Section {
                ForEach(LiveMoneyKind.allCases) { k in
                    let available = LiveMoney.state(k, d) != nil
                    Button {
                        if chosen == k.rawValue { LiveMoney.stop(); chosen = "" }
                        else { LiveMoney.start(k, d); chosen = k.rawValue }
                        Haptic.success()
                    } label: {
                        HStack(spacing: DS.s12) {
                            Image(systemName: k.symbol).font(.headline).foregroundStyle(Palette.ink)
                                .frame(width: 40, height: 40)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Palette.ink.opacity(0.07)))
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: DS.s6) {
                                    Text(k.title).foregroundStyle(Palette.ink)
                                    if k == .today {
                                        Text(String(localized: "Советуем")).font(.caption2.weight(.bold))
                                            .padding(.horizontal, 6).padding(.vertical, 2)
                                            .background(Capsule().fill(Palette.control)).foregroundStyle(Palette.onControl)
                                    }
                                }
                                Text(available ? k.subtitle : String(localized: "Пока нечего показать")).font(.caption).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Image(systemName: chosen == k.rawValue ? "checkmark.circle.fill" : "circle")
                                .font(.title3).foregroundStyle(chosen == k.rawValue ? Palette.income : Palette.faint)
                        }
                    }
                    .disabled(!available)
                }
            } footer: {
                Text(String(localized: "Выбранная цифра держится на экране блокировки и в Dynamic Island и обновляется после каждой записи. Нажмите ещё раз, чтобы убрать."))
            }
        }
        .scrollContentBackground(.hidden).backdrop(Palette.cyan)
        .navigationTitle(String(localized: "На экране блокировки"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
