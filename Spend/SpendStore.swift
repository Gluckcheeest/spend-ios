import Foundation
import Observation
import SwiftUI

/// Состояние приложения поверх общего файла данных.
@Observable
final class SpendStore {
    /// Открыт раздел внутри вкладки «Разделы»: таб-бар и «+» прячутся, чтобы не мешать экрану.
    var tabBarHidden = false
    var data: AppData
    var isRefreshingRates = false
    /// Последняя попытка обновить курсы не удалась (нет сети или сервис недоступен).
    var ratesFailed = DebugFlags.args.contains("-rates-error")
    /// Короткое сообщение сверху экрана («Записано», «Удалено»).
    var toast: Toast?

    struct Toast: Equatable, Identifiable {
        let id = UUID()
        var text: String
        var symbol: String
        var tint: UInt32 = 0x34D399
        var actionTitle: String?
        var action: (() -> Void)?
        static func == (a: Toast, b: Toast) -> Bool { a.id == b.id }
    }

    init() {
        data = SharedStore.load()
        // Новый облик включается один раз; то, что человек выбрал сам, не трогаем.
        if data.settings.designVersion < 2 {
            data = SharedStore.mutate { d in
                if d.settings.accentHex == 0x34D399 { d.settings.accentHex = Palette.defaultAccent }
                if d.settings.homeBackground == 0 { d.settings.homeBackground = 1 }
                d.settings.squareIcons = true
                d.settings.designVersion = 2
                return d
            }
        }
        // Кнопки «Сканировать» и «Голосом» внизу главной теперь включены у всех; выключить можно в настройках.
        if data.settings.designVersion < 3 {
            data = SharedStore.mutate { d in
                d.settings.homeScanButton = true
                d.settings.homeVoiceButton = true
                d.settings.designVersion = 3
                return d
            }
        }
        // Белый акцент убран из палитры: у кого он был выбран — мягкий серый на его месте.
        if data.settings.designVersion < 4 {
            data = SharedStore.mutate { d in
                if d.settings.accentHex == 0xF5F5F5 { d.settings.accentHex = 0xA1A1AA }
                d.settings.designVersion = 4
                return d
            }
        }
        // Тема по умолчанию — как в системе: светлый iPhone — светлое приложение, тёмный — тёмное.
        if data.settings.designVersion < 4 {
            data = SharedStore.mutate { d in
                if d.settings.theme == 0 { d.settings.theme = 1 }
                d.settings.designVersion = 4
                return d
            }
        }
        // Графит — облик по умолчанию: включается у всех один раз.
        if data.settings.designVersion < 5 {
            data = SharedStore.mutate { d in
                d.settings.accentHex = Palette.defaultAccent
                d.settings.heroStyle = .number
                d.settings.designVersion = 5
                return d
            }
        }
        Palette.setAccent(data.settings.accentHex)
        Palette.setPureBlack(data.settings.pureBlack)
        Prefs.sync(data.settings)
        WatchBridge.shared.start(self)
        if !UserDefaults.standard.bool(forKey: "catsV10"), !data.categories.isEmpty {
            UserDefaults.standard.set(true, forKey: "catsV10")
            change { DefaultData.addMissing(to: &$0.categories) }
        }
        // Язык приложения сменился — стандартные категории переименовываются вслед за ним.
        let lang = Bundle.main.preferredLocalizations.first ?? ""
        if UserDefaults.standard.string(forKey: "catNamesLang") != lang, !data.categories.isEmpty {
            UserDefaults.standard.set(lang, forKey: "catNamesLang")
            var cats = data.categories
            if DefaultData.relocalizeNames(&cats) { change { $0.categories = cats } }
        }
        if !UserDefaults.standard.bool(forKey: "petsV1"), !data.categories.isEmpty {
            UserDefaults.standard.set(true, forKey: "petsV1")
            change { DefaultData.migratePets(&$0.categories) }
        }
    }

    var settings: AppSettings { data.settings }
    var base: String { data.base }
    var hide: Bool { data.settings.hideAmounts }

    func reload() {
        data = SharedStore.load()
        Palette.setAccent(data.settings.accentHex)
    }

    /// Все изменения идут через файл, чтобы не потерять то, что записали виджет или Siri.
    func change(_ f: (inout AppData) -> Void) {
        data = SharedStore.mutate { d in
            f(&d)
            return d
        }
        Prefs.sync(data.settings)
        CloudSync.push(data)
        WatchBridge.shared.push(data)
        LiveMoney.update(data)
        LiveTrip.update(data)
        LifeOSBridge.push(data)
    }

    /// Подтянуть изменения с другого своего устройства.
    func pullCloud() {
        guard data.settings.iCloudSync else { return }
        CloudSync.pull { [weak self] remote in
            guard let self, var remote else { return }
            // Настройки этого устройства (тема, Face ID) оставляем свои.
            remote.settings.iCloudSync = true
            self.data = SharedStore.mutate { d in d = remote; return d }
            Palette.setAccent(self.data.settings.accentHex)
            self.show(String(localized: "Обновлено из iCloud"), symbol: "icloud.and.arrow.down.fill")
        }
    }

    func show(_ text: String, symbol: String = "checkmark.circle.fill", tint: UInt32 = 0x34D399,
              actionTitle: String? = nil, action: (() -> Void)? = nil) {
        withAnimation(.spring(duration: 0.4)) {
            toast = Toast(text: text, symbol: symbol, tint: tint, actionTitle: actionTitle, action: action)
        }
        let id = toast?.id
        // С кнопкой «Вернуть» тост висит дольше, чтобы успеть нажать.
        DispatchQueue.main.asyncAfter(deadline: .now() + (action == nil ? 2.2 : 5)) { [weak self] in
            guard let self, self.toast?.id == id else { return }
            withAnimation(.easeOut(duration: 0.3)) { self.toast = nil }
        }
    }

    // MARK: Операции

    func save(_ t: Txn, isNew: Bool) {
        var t = t
        if isNew, t.latitude == nil, data.settings.saveLocation || data.activeTrip != nil, let loc = LocationOnce.shared.recent {
            t.latitude = loc.coordinate.latitude
            t.longitude = loc.coordinate.longitude
        }
        let wasOver = data.isOverBudget
        let shareBefore = data.budgetShare ?? 0
        change { d in
            if isNew { d.add(t) } else { d.update(t) }
        }
        if !wasOver, data.isOverBudget {
            Haptic.error()
            NotificationCenter.default.post(name: Pulse.overNotification, object: nil)
            show(String(localized: "Бюджет превышен"), symbol: "exclamationmark.triangle.fill", tint: 0xFF6B5E)
        } else if isNew, shareBefore < 0.8, (data.budgetShare ?? 0) >= 0.8 {
            Haptic.warning()
            show(String(localized: "Потрачено 80 % бюджета"), symbol: "gauge.with.dots.needle.67percent", tint: 0xFBBF24)
        } else if isNew {
            Haptic.success()
        }
        if isNew {
            Pulse.fire(t.id)
            let sym = data.symbol(of: t), col = data.color(of: t)
            let amt = (t.kind == .income ? "+" : t.kind == .expense ? "−" : "") + Money.format(t.amount, t.currency)
            Task { @MainActor in Flight.shared.launch(symbol: sym, color: col, amount: amt) }
        }
        if data.family.enabled, let saved = data.txns.first(where: { $0.id == t.id }) {
            let author = data.family.myName, title = data.title(of: saved)
            Task { @MainActor in
                if saved.shared == true { await FamilySync.shared.push(saved, author: author, title: title) }
                else if !isNew { await FamilySync.shared.remove(saved.id) }
            }
        }
        if isNew, let w = data.limitWarning(after: t) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
                self?.show(w, symbol: "exclamationmark.triangle.fill", tint: 0xFBBF24)
            }
        }
    }

    func delete(_ t: Txn) {
        change { $0.deleteTxn(t.id) }
        if t.shared == true { Task { @MainActor in await FamilySync.shared.remove(t.id) } }
        show(String(localized: "Удалено"), symbol: "trash.fill", tint: 0xFF6B5E, actionTitle: String(localized: "Вернуть")) { [weak self] in
            self?.restore(t)
        }
    }

    /// Возврат только что удалённой операции.
    func restore(_ t: Txn) {
        guard !data.txns.contains(where: { $0.id == t.id }) else { return }
        withAnimation(.snappy(duration: 0.3)) { change { $0.add(t) } }
        if t.shared == true {
            let author = data.family.myName, title = data.title(of: t)
            Task { @MainActor in await FamilySync.shared.push(t, author: author, title: title) }
        }
        show(String(localized: "Возвращено"), symbol: "arrow.uturn.backward.circle.fill")
    }

    func duplicate(_ t: Txn) {
        var copy = t
        copy.id = UUID()
        copy.date = Date()
        copy.createdAt = Date()
        copy.source = .manual
        change { $0.add(copy) }
        show(String(localized: "Скопировано"))
    }

    // MARK: Счета, категории

    func saveAccount(_ a: Account) {
        change { d in
            if a.isDefault { for i in d.accounts.indices { d.accounts[i].isDefault = false } }
            if let i = d.accounts.firstIndex(where: { $0.id == a.id }) {
                d.accounts[i] = a
                d.log(.edited, type: String(localized: "Счёт"), title: a.name, amount: a.initialBalance, currency: a.currency, symbol: a.kind.symbol, color: a.colorHex)
            } else {
                d.accounts.append(a)
                d.log(.added, type: String(localized: "Счёт"), title: a.name, amount: a.initialBalance, currency: a.currency, symbol: a.kind.symbol, color: a.colorHex)
            }
            if !d.accounts.contains(where: { $0.isDefault }), !d.accounts.isEmpty { d.accounts[0].isDefault = true }
        }
    }

    func deleteAccount(_ a: Account) {
        change { d in
            d.accounts.removeAll { $0.id == a.id }
            d.pinnedAccountIDs.removeAll { $0 == a.id }
            // операции остаются, но без счёта
            for i in d.txns.indices {
                if d.txns[i].accountID == a.id { d.txns[i].accountID = nil }
                if d.txns[i].toAccountID == a.id { d.txns[i].toAccountID = nil }
            }
            // Платежи, шаблоны, правила, цели, долги и бюджеты тоже отпускают удалённый счёт —
            // иначе они молча пишут операции в никуда.
            for i in d.recurring.indices where d.recurring[i].accountID == a.id { d.recurring[i].accountID = nil }
            for i in d.templates.indices where d.templates[i].accountID == a.id { d.templates[i].accountID = nil }
            for i in d.rules.indices where d.rules[i].accountID == a.id { d.rules[i].accountID = nil }
            for i in d.goals.indices where d.goals[i].accountID == a.id { d.goals[i].accountID = nil }
            for i in d.debts.indices where d.debts[i].accountID == a.id { d.debts[i].accountID = nil }
            for i in d.settings.customBudgets.indices where d.settings.customBudgets[i].accountID == a.id { d.settings.customBudgets[i].accountID = nil }
            if !d.accounts.contains(where: { $0.isDefault }), !d.accounts.isEmpty { d.accounts[0].isDefault = true }
            d.log(.deleted, type: String(localized: "Счёт"), title: a.name, symbol: a.kind.symbol, color: a.colorHex)
        }
    }

    func saveCategory(_ c: SpendCategory) {
        change { d in
            if let i = d.categories.firstIndex(where: { $0.id == c.id }) {
                d.categories[i] = c
                d.log(.edited, type: String(localized: "Категория"), title: c.name, symbol: c.symbol, color: c.colorHex)
            } else {
                d.categories.append(c)
                d.log(.added, type: String(localized: "Категория"), title: c.name, symbol: c.symbol, color: c.colorHex)
            }
        }
    }

    func deleteCategory(_ c: SpendCategory) {
        change { d in
            let ids = Set([c.id] + d.children(of: c.id).map(\.id))
            d.categories.removeAll { ids.contains($0.id) }
            for i in d.txns.indices where ids.contains(d.txns[i].categoryID ?? "") {
                d.txns[i].categoryID = c.parentID
            }
            // Платежи, шаблоны и правила переходят к родителю, как и операции.
            for i in d.recurring.indices where ids.contains(d.recurring[i].categoryID ?? "") { d.recurring[i].categoryID = c.parentID }
            for i in d.templates.indices where ids.contains(d.templates[i].categoryID ?? "") { d.templates[i].categoryID = c.parentID }
            for i in d.rules.indices where ids.contains(d.rules[i].categoryID ?? "") { d.rules[i].categoryID = c.parentID }
            for i in d.settings.customBudgets.indices { d.settings.customBudgets[i].categoryIDs.removeAll { ids.contains($0) } }
            for id in ids { d.settings.categoryLimits[id] = nil }
            d.log(.deleted, type: String(localized: "Категория"), title: c.name, symbol: c.symbol, color: c.colorHex)
        }
    }

    // MARK: Настройки

    func updateSettings(_ f: (inout AppSettings) -> Void) {
        change { f(&$0.settings) }
    }

    func toggleHidden() {
        updateSettings { $0.hideAmounts.toggle() }
    }

    func finishOnboarding(currency: String, budget: Double?, name: String) {
        change { d in
            d.settings.baseCurrency = currency
            d.settings.monthlyBudget = budget
            d.settings.userName = name
            d.settings.onboardingDone = true
            // стартовые счета создаём в выбранной валюте, если ими ещё не пользовались
            if d.txns.isEmpty { d.accounts = DefaultData.accounts(currency: currency) }
        }
    }

    // MARK: Курсы

    var ratesAreStale: Bool {
        guard let u = data.rates.updatedAt else { return true }
        return Date().timeIntervalSince(u) > 6 * 3600
    }

    @MainActor
    func refreshRates(force: Bool = false) async {
        guard force || ratesAreStale, !isRefreshingRates, !DebugFlags.args.contains("-rates-error") else { return }
        isRefreshingRates = true
        defer { isRefreshingRates = false }
        if let r = try? await FXService.fetch() {
            change { $0.rates = r }
            ratesFailed = false
        } else {
            ratesFailed = true
        }
    }

    // MARK: Плановые операции

    func postDue() {
        var n = 0
        change { n = $0.postDueRecurring() }
        if n > 0 { show(String(localized: "Записано платежей: \(n)"), symbol: "arrow.triangle.2.circlepath") }
    }

    /// Подтянуть общие операции семьи из iCloud.
    @MainActor
    func refreshFamily() async {
        #if DEBUG
        // Снимки: семья из демо, без iCloud (в неподписанной сборке контейнер CloudKit недоступен).
        if DebugFlags.args.contains("-family-demo") { return }
        #endif
        guard data.family.enabled, let feed = try? await FamilySync.shared.fetch() else { return }
        let myIDs = Set(data.txns.map(\.id))
        change { d in
            d.familyFeed = feed.filter { !myIDs.contains($0.id) }
            d.family.lastSync = Date()
        }
    }

}

// MARK: - Окружение

private struct HideAmountsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var hideAmounts: Bool {
        get { self[HideAmountsKey.self] }
        set { self[HideAmountsKey.self] = newValue }
    }
}

private struct IconStyleKey: EnvironmentKey { static let defaultValue = 0 }
private struct SquareIconsKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    var iconStyle: Int {
        get { self[IconStyleKey.self] }
        set { self[IconStyleKey.self] = newValue }
    }
    var squareIcons: Bool {
        get { self[SquareIconsKey.self] }
        set { self[SquareIconsKey.self] = newValue }
    }
}
