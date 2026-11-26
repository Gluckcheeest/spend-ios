import SwiftUI
import StoreKit

/// Покупки через StoreKit 2. Продукты появятся после настройки в App Store Connect:
/// com.gluckcheeest.spend.pro.monthly (3,99 €/мес, подписка) и com.gluckcheeest.spend.pro.lifetime (24,99 €, навсегда).
/// В App Store Connect для обоих включается «Семейный доступ».
@Observable
@MainActor
final class ProStore {
    static let monthlyID = "com.gluckcheeest.spend.pro.monthly"
    static let lifetimeID = "com.gluckcheeest.spend.pro.lifetime"

    var products: [Product] = []
    var isPro = UserDefaults.standard.bool(forKey: "isPro")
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
        products = ((try? await Product.products(for: [Self.monthlyID, Self.lifetimeID])) ?? [])
            .sorted { $0.price < $1.price }
        await refreshEntitlements()
    }

    func refreshEntitlements() async {
        var pro = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, [Self.monthlyID, Self.lifetimeID].contains(t.productID), t.revocationDate == nil { pro = true }
        }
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
                if isPro { message = "Добро пожаловать в Spend Pro!" }
            case .pending: message = "Покупка ожидает подтверждения."
            case .userCancelled: break
            @unknown default: break
            }
        } catch {
            message = "Не получилось: \(error.localizedDescription)"
        }
    }

    func restore() async {
        try? await AppStore.sync()
        await refreshEntitlements()
        message = isPro ? "Покупки восстановлены." : "Покупок не найдено."
    }
}

struct ProView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pro = ProStore()
    @State private var selected = ProStore.lifetimeID

    private let features: [(String, String, String)] = [
        ("infinity", "Без ограничений", "Счета, цели, трекеры и шаблоны — сколько угодно"),
        ("apple.logo", "Apple Pay автоимпорт", "Покупки записываются сами, с категориями по правилам"),
        ("square.grid.2x2.fill", "Все виджеты", "Экран «Домой», блокировки и Пункт управления"),
        ("chart.bar.xaxis", "Глубокая аналитика", "Прогноз, сравнение периодов, оценка финансов"),
        ("person.2.fill", "Семейный доступ", "Одна покупка — до 6 человек в семье"),
        ("lock.shield.fill", "Ваши данные — ваши", "Без рекламы и без отправки трат на серверы"),
    ]

    var body: some View {
        ZStack {
            Palette.bg.ignoresSafeArea()
            RadialGradient(colors: [Palette.amber.opacity(0.28), .clear], center: .top, startRadius: 0, endRadius: 420).ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    HStack {
                        Spacer()
                        GlassButton(symbol: "xmark", size: 40) { dismiss() }
                    }
                    Image(systemName: "crown.fill").font(.system(size: 54)).foregroundStyle(Palette.amber)
                        .shadow(color: Palette.amber.opacity(0.6), radius: 20)
                    VStack(spacing: 6) {
                        Text("Spend Pro").font(.system(size: 36, weight: .bold, design: .rounded))
                        Text(pro.isPro ? "У вас Pro. Спасибо, что поддерживаете Spend!" : "Всё, чтобы деньги считались сами")
                            .font(.body).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                    }
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(features.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: features[i].0).font(.system(size: 17, weight: .semibold)).foregroundStyle(Palette.amber)
                                    .frame(width: 34, height: 34).background(Circle().fill(Palette.amber.opacity(0.14)))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(features[i].1).font(.headline)
                                    Text(features[i].2).font(.subheadline).foregroundStyle(Palette.muted)
                                }
                            }
                        }
                    }
                    .card()

                    if !pro.isPro { plans }

                    if let m = pro.message {
                        Text(m).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.accent).multilineTextAlignment(.center)
                    }
                    HStack(spacing: 18) {
                        Button("Восстановить покупки") { Task { await pro.restore() } }
                        Link("Условия", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                    }
                    .font(.caption).foregroundStyle(Palette.muted)
                }
                .padding(20)
            }
        }
        .task { await pro.load() }
    }

    @ViewBuilder private var plans: some View {
        VStack(spacing: 10) {
            plan(id: ProStore.lifetimeID, title: "Навсегда", price: price(ProStore.lifetimeID, fallback: "24,99 €"), note: "Одна оплата · выгоднее всего", badge: "Лучший выбор")
            plan(id: ProStore.monthlyID, title: "Месяц", price: price(ProStore.monthlyID, fallback: "3,99 €"), note: "Отмена в любой момент", badge: nil)
        }
        let product = pro.products.first { $0.id == selected }
        PrimaryButton(title: product == nil ? (pro.loading ? "Загрузка…" : "Скоро в App Store") : (selected == ProStore.lifetimeID ? "Купить навсегда" : "Оформить подписку"),
                      tint: Palette.amber) {
            if let product { Task { await pro.buy(product) } }
        }
        .opacity(product == nil ? 0.5 : 1)
        .disabled(product == nil)
        if pro.products.isEmpty && !pro.loading {
            Text("Покупки станут доступны после публикации приложения в App Store.").font(.caption).foregroundStyle(Palette.faint).multilineTextAlignment(.center)
        }
    }

    private func price(_ id: String, fallback: String) -> String {
        pro.products.first { $0.id == id }?.displayPrice ?? fallback
    }

    private func plan(id: String, title: String, price: String, note: String, badge: String?) -> some View {
        let on = selected == id
        return Button { withAnimation(.snappy) { selected = id } } label: {
            HStack(spacing: 14) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title2).foregroundStyle(on ? Palette.amber : Palette.faint)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title).font(.headline).foregroundStyle(.white)
                        if let badge {
                            Text(badge).font(.caption2.weight(.bold)).padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Palette.amber)).foregroundStyle(.black)
                        }
                    }
                    Text(note).font(.caption).foregroundStyle(Palette.muted)
                }
                Spacer()
                Text(price).font(.system(.headline, design: .rounded)).foregroundStyle(.white)
            }
            .padding(16)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Palette.card))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(on ? Palette.amber : Color.white.opacity(0.06), lineWidth: on ? 2 : 1))
        }
        .buttonStyle(PressStyle())
    }
}
