import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(SpendStore.self) private var store
    @State private var editingProfile = false
    @State private var importing = false
    @State private var importMode: ImportMode = .csv

    enum ImportMode { case csv, backup }
    @State private var importMessage: String?
    @State private var confirmWipe = false
    @State private var showPro = false
    @State private var csvURL: URL?
    @State private var backupURL: URL?
    @State private var pending: PendingImport?
    // `-export` открывает лист экспорта сразу — для снимков.
    @State private var exporting = DebugFlags.args.contains("-export")

    struct PendingImport: Identifiable {
        let id = UUID()
        var txns: [Txn]
        var duplicates: Int
        var skipped: Int
    }

    /// Кто вы в приложении: имя и сколько уже записано.
    private func profileHero(_ d: AppData) -> some View {
        let name = d.settings.userName.trimmingCharacters(in: .whitespaces)
        let first = d.txns.map(\.date).min()
        let days = first.map { max(1, (Cal.current.dateComponents([.day], from: $0, to: Date()).day ?? 0) + 1) } ?? 0
        return VStack(alignment: .leading, spacing: DS.s14) {
            HStack(spacing: DS.s12) {
                AvatarView(size: DS.iconXL)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "pencil").font(.caption2.weight(.bold)).foregroundStyle(Palette.onInk)
                            .frame(width: 22, height: 22).background(Circle().fill(Palette.ink))
                            .overlay(Circle().strokeBorder(Palette.card, lineWidth: 2))
                            .offset(x: 2, y: 2)
                    }
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.isEmpty ? String(localized: "Ваше имя") : name).font(.title3.weight(.semibold)).foregroundStyle(name.isEmpty ? Palette.muted : Palette.ink).lineLimit(1)
                    Text(first.map { String(localized: "Ведёте учёт с \(DayFormat.dayMonth($0))") } ?? String(localized: "Первая запись ещё впереди"))
                        .font(.footnote).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: DS.s8) {
                profileStat("\(d.txns.count)", String(localized: "Операции"))
                profileStat("\(d.accounts.count)", String(localized: "Счета"))
                profileStat("\(days)", String(localized: "Дни"))
            }
        }
        .card(padding: DS.s16, radius: DS.rCard, tint: Palette.accent)
    }

    private func profileStat(_ value: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.system(.headline, design: .rounded)).monospacedDigit().contentTransition(.numericText())
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, DS.s12).padding(.vertical, DS.s10)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }

    var body: some View {
        let d = store.data
        let s = d.settings
        GlassList {
            Section {
                Button { showPro = true } label: { proBanner }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                // Касание по карточке — редактор профиля: фото, эмодзи, цвет, имя.
                Button { editingProfile = true } label: { profileHero(d) }
                    .buttonStyle(PressStyle())
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                TextField(String(localized: "Ваше имя"), text: Binding(get: { s.userName }, set: { v in store.updateSettings { $0.userName = v } }))
                HStack {
                    Text(String(localized: "Мой час работы"))
                    Spacer()
                    AmountField(placeholder: String(localized: "не задан"), value: Binding(get: { s.hourlyRate }, set: { v in store.updateSettings { $0.hourlyRate = v } }), currency: d.base)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 140)
                }
            } header: { Text(String(localized: "Профиль")) } footer: {
                Text(String(localized: "Зная, сколько стоит ваш час, Embera покажет цену покупок и целей в часах работы: «кроссовки = 9 ч»."))
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                NavigationLink(value: HubPage.currency) {
                    row("eurosign.circle.fill", Palette.accent, String(localized: "Основная валюта"), value: "\(Currencies.flag(s.baseCurrency)) \(s.baseCurrency)")
                }
                NavigationLink(value: HubPage.budgets) {
                    row("chart.pie.fill", Palette.lime, String(localized: "Бюджет на месяц"), value: d.budget.map { Money.format($0, d.base) } ?? String(localized: "не задан"))
                }
                NavigationLink(value: HubPage.categories) { row("folder.fill", Palette.sky, String(localized: "Категории")) }
                NavigationLink(value: HubPage.accounts) { row("building.columns.fill", Palette.blue, String(localized: "Счета")) }
            } header: { Text(String(localized: "Основное")) }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                Picker(selection: Binding(get: { s.heroStyle }, set: { v in store.updateSettings { $0.heroStyle = v } })) {
                    ForEach(HeroStyle.allCases) { h in Text(h.title).tag(h) }
                } label: { row("circle.dashed", Palette.violet, String(localized: "Главный экран")) }
                Picker(selection: Binding(get: { s.theme }, set: { v in store.updateSettings { $0.theme = v } })) {
                    Text(String(localized: "Тёмная")).tag(0)
                    Text(String(localized: "Как в системе")).tag(1)
                    Text(String(localized: "Светлая")).tag(2)
                } label: { row("circle.lefthalf.filled", Palette.ink, String(localized: "Тема")) }
                Toggle(isOn: Binding(get: { s.hideAmounts }, set: { v in store.updateSettings { $0.hideAmounts = v } })) {
                    row("eye.slash.fill", Palette.muted, String(localized: "Скрывать суммы"))
                }
                NavigationLink { HomeEditorView() } label: { row("square.grid.2x2.fill", Palette.accent, String(localized: "Карточки на главной")) }
                NavigationLink { AppearanceView() } label: { row("paintpalette.fill", Palette.coral, String(localized: "Оформление"), value: nil) }
                NavigationLink { EntrySettingsView() } label: { row("keyboard", Palette.accent, String(localized: "Ввод операции"), value: nil) }
                NavigationLink { AppLanguageView() } label: {
                    row("globe", Palette.violet, String(localized: "Язык приложения"), value: AppLanguages.all.first { $0.code == AppLocale.language }?.native)
                }
                NavigationLink { GeneralSettingsView() } label: { row("slider.horizontal.3", Palette.blue, String(localized: "Общие"), value: nil) }
                AppIconPicker()
            } header: { Text(String(localized: "Вид")) } footer: {
                Text(String(localized: "Суммы можно быстро скрыть и долгим нажатием на главную цифру — удобно в метро."))
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                Toggle(isOn: Binding(get: { s.lockWithFaceID }, set: { v in toggleLock(v) })) {
                    row("faceid", Palette.blue, String(localized: "Вход по Face ID"))
                }
                NavigationLink { ReminderSettingsView() } label: {
                    row("bell.badge.fill", Palette.coral, String(localized: "Напоминание"),
                        value: s.dailyReminder ? String(format: "%02d:%02d", s.reminderHour, s.reminderMinute) : String(localized: "выкл."))
                }
                Toggle(isOn: Binding(get: { s.paymentReminders }, set: { v in togglePayments(v) })) {
                    row("calendar.badge.clock", Color(hex: 0x818CF8), String(localized: "Напоминать о платежах"))
                }
                Toggle(isOn: Binding(get: { s.spotlight }, set: { v in
                    store.updateSettings { $0.spotlight = v }
                    SpotlightIndex.reindex(store.data)
                })) {
                    row("magnifyingglass", Palette.muted, String(localized: "Траты в поиске iPhone"))
                }
            } header: { Text(String(localized: "Безопасность и напоминания")) } footer: {
                Text(String(localized: "Напомним записать траты, только если за день ничего не добавлено, и накануне регулярных платежей. В поиск iPhone попадают название, место и дата — без сумм."))
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                Button { exporting = true } label: { row("tablecells.fill", Palette.accent, String(localized: "Экспорт в CSV"), value: "\(d.txns.count)") }
                Button { importMode = .csv; importing = true } label: { row("square.and.arrow.down.fill", Palette.blue, String(localized: "Импорт из CSV")) }
                if let backupURL {
                    let size = ((try? FileManager.default.attributesOfItem(atPath: backupURL.path)[.size]) as? Int).map {
                        ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .file)
                    }
                    ShareLink(item: backupURL) { row("externaldrive.fill", Palette.violet, String(localized: "Резервная копия"), value: size) }
                }
                Button { importMode = .backup; importing = true } label: { row("arrow.counterclockwise.circle.fill", Palette.amber, String(localized: "Восстановить из копии")) }
                Toggle(isOn: Binding(get: { s.iCloudSync }, set: { v in
                    store.updateSettings { $0.iCloudSync = v }
                    if v { store.pullCloud() }
                })) {
                    row("arrow.triangle.2.circlepath.icloud.fill", Palette.blue, String(localized: "Синхронизация между устройствами"))
                }
                .disabled(!CloudSync.available && !s.iCloudSync)
                Toggle(isOn: Binding(get: { s.autoBackup }, set: { v in store.updateSettings { $0.autoBackup = v }; if v { AutoBackup.runIfNeeded(store, force: true) } })) {
                    row("icloud.fill", Palette.sky, String(localized: "Автокопия в iCloud Drive"))
                }
                if s.autoBackup {
                    Button { AutoBackup.runIfNeeded(store, force: true) } label: {
                        row("arrow.clockwise.icloud.fill", Palette.sky, String(localized: "Сохранить копию сейчас"),
                            value: s.lastBackup.map { DayFormat.chip($0) } ?? String(localized: "ещё не было"))
                    }
                }
            } header: { Text(String(localized: "Данные")) } footer: {
                if s.iCloudSync {
                    Text(String(localized: "Данные синхронизируются между вашими устройствами через ваш iCloud — при правке на двух устройствах сразу остаётся последнее изменение. Embera не отправляет траты на свои серверы."))
                } else {
                Text(String(localized: "Все данные хранятся только на этом iPhone. Раз в сутки Embera кладёт копию в папку «Embera» в iCloud Drive (хранятся 7 последних) — из неё можно восстановиться на новом телефоне. Embera не отправляет ваши траты на свои серверы."))
                }
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                NavigationLink(value: HubPage.siri) { row("waveform", Palette.magenta, String(localized: "Siri и Команды")) }
                NavigationLink(value: HubPage.autoImport) { row("apple.logo", .white, String(localized: "Apple Pay автоимпорт")) }
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                Button(role: .destructive) { confirmWipe = true } label: {
                    Label(String(localized: "Удалить все данные"), systemImage: "trash").foregroundStyle(Palette.coral)
                }
            }
            .listRowBackground(Rectangle().fill(.surface))

            Section {
                NavigationLink { AboutView() } label: {
                    row("info.circle", Palette.ink, String(localized: "О приложении"),
                        value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .scrollContentBackground(.hidden)
        .sheet(isPresented: $editingProfile) {
            ProfileEditor().environment(store)
                .presentationDetents([.large])
                
                .themedSheet(Palette.accent)
        }
        .themedList(Palette.indigo)
        .navigationTitle(String(localized: "Настройки"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $pending) { p in ImportPreview(pending: p) { commitImport(p) }.environment(store) }
        .sheet(isPresented: $exporting) { ExportOptionsView().environment(store) }
        .onAppear {
            csvURL = DataTransfer.exportCSV(d)
            backupURL = DataTransfer.exportBackup(d)
        }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: importMode == .csv ? [.commaSeparatedText, .plainText, .text] : [.json]) { result in
            if importMode == .csv { importCSV(result) } else { restore(result) }
        }
        .alert(String(localized: "Импорт"), isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(importMessage ?? "") }
        .confirmationDialog(String(localized: "Удалить все данные?"), isPresented: $confirmWipe, titleVisibility: .visible) {
            Button(String(localized: "Удалить всё безвозвратно"), role: .destructive) {
                store.change { $0 = AppData() }
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                SpotlightIndex.removeAll()
            }
        } message: {
            Text(String(localized: "Операции, счета, цели и настройки будут удалены. Сначала сохраните резервную копию."))
        }
        .fullScreenCover(isPresented: $showPro) { ProView() }
    }

    private var proBanner: some View {
        HStack(spacing: DS.s14) {
            Image(systemName: "crown.fill").font(.system(.title2, weight: .bold)).foregroundStyle(.black)
                .frame(width: 50, height: 50).background(Circle().fill(Palette.amber))
            VStack(alignment: .leading, spacing: DS.s2) {
                Text("Embera Pro").font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                Text(String(localized: "Без лимитов, семейный доступ, все виджеты")).font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Palette.muted)
        }
        .padding(DS.s16)
        .background(
            RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous)
                .fill(LinearGradient(colors: [Palette.amber.opacity(0.25), Palette.coral.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).strokeBorder(Palette.amber.opacity(0.3)))
    }

    private func row(_ symbol: String, _ tint: Color, _ title: String, value: String? = nil) -> some View {
        HStack(spacing: DS.s12) {
            // Спокойные контурные значки без цветных плашек — список читается ровнее.
            Image(systemName: symbol.hasSuffix(".fill") ? String(symbol.dropLast(5)) : symbol)
                .font(.system(.body, weight: .regular)).foregroundStyle(Palette.ink)
                .frame(width: 28)
            Text(title).foregroundStyle(Palette.ink)
            if let value {
                Spacer()
                Text(value).foregroundStyle(Palette.muted)
            }
        }
    }

    // MARK: Действия

    private func toggleLock(_ on: Bool) {
        Task { @MainActor in
            // Включаем только после успешной проверки — чтобы не запереть себя.
            if on {
                if await Biometrics.authenticate(reason: String(localized: "Включить вход по Face ID")) { store.updateSettings { $0.lockWithFaceID = true } }
            } else {
                store.updateSettings { $0.lockWithFaceID = false }
            }
        }
    }

    private func toggleReminder(_ on: Bool) {
        Task { @MainActor in
            if on {
                let ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
                store.updateSettings { $0.dailyReminder = ok }
                if ok { Reminder.schedule(store.data) } else { importMessage = String(localized: "Разрешите уведомления для Embera в Настройках iOS.") }
            } else {
                store.updateSettings { $0.dailyReminder = false }
                Reminder.cancel()
            }
        }
    }

    private func togglePayments(_ on: Bool) {
        Task { @MainActor in
            if on { _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) }
            store.updateSettings { $0.paymentReminders = on }
            Reminder.schedule(store.data)
        }
    }

    private func importCSV(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .windowsCP1251) ?? String(data: data, encoding: .isoLatin1) else {
            importMessage = String(localized: "Не удалось прочитать файл.")
            return
        }
        let parsed = DataTransfer.parse(text, into: store.data)
        let fresh = DataTransfer.dedupe(parsed.txns, against: store.data.txns)
        guard !fresh.isEmpty else {
            importMessage = parsed.txns.isEmpty ? String(localized: "Не нашёл операций. Нужны колонки с датой и суммой.") : String(localized: "Все операции из файла уже есть в Embera.")
            return
        }
        pending = PendingImport(txns: fresh, duplicates: parsed.txns.count - fresh.count, skipped: parsed.skipped)
    }

    private func commitImport(_ p: PendingImport) {
        let fresh = p.txns
        store.change { d in
            d.txns.append(contentsOf: fresh)
            d.log(.added, type: String(localized: "Импорт"), title: String(localized: "CSV: \(fresh.count) операций"), symbol: "square.and.arrow.down.fill", color: 0x60A5FA)
        }
        let dup = p.duplicates
        importMessage = String(localized: "Добавлено \(fresh.count) \(plural(fresh.count, String(localized: "операция"), String(localized: "операции"), String(localized: "операций"))).")
            + (dup > 0 ? String(localized: " Пропущено дубликатов: \(dup).") : "")
            + (p.skipped > 0 ? String(localized: " Не распознано строк: \(p.skipped).") : "")
        csvURL = DataTransfer.exportCSV(store.data)
    }

    private func restore(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let restored = DataTransfer.restore(from: data) else {
            importMessage = String(localized: "Это не резервная копия Embera.")
            return
        }
        store.change { $0 = restored }
        importMessage = String(localized: "Восстановлено: \(restored.txns.count) операций, \(restored.accounts.count) счетов.")
    }
}

// MARK: - Ежедневное напоминание

enum Reminder {
    static let id = "spend.daily"

    /// Ставит напоминание на ближайшие 7 дней в выбранные дни и время, пропуская дни, когда уже что-то записано.
    static func schedule(_ d: AppData) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<7).map { "\(id).\($0)" })
        schedulePayments(d)
        let s = d.settings
        guard s.dailyReminder, !s.notificationsOff else { return }
        let cal = Cal.current
        for i in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: i, to: cal.startOfDay(for: Date())),
                  s.reminderDays.contains(cal.component(.weekday, from: day)),
                  let fire = cal.date(bySettingHour: s.reminderHour, minute: s.reminderMinute, second: 0, of: day), fire > Date() else { continue }
            let hasEntries = d.txns.contains { cal.isDate($0.createdAt, inSameDayAs: day) }
            if hasEntries { continue }
            let content = UNMutableNotificationContent()
            content.title = "Embera"
            let custom = s.reminderText.trimmingCharacters(in: .whitespacesAndNewlines)
            content.body = custom.isEmpty ? [String(localized: "Как прошёл день? Запишите траты — это 10 секунд."), String(localized: "Не забудьте записать сегодняшние траты 💸"), String(localized: "Пара касаний — и день учтён.")][i % 3] : custom
            content.sound = .default
            let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let req = UNNotificationRequest(identifier: "\(id).\(i)", content: content, trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false))
            center.add(req)
        }
    }

    /// Накануне регулярного платежа в 10:00.
    static func schedulePayments(_ d: AppData) {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            center.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix("spend.pay.") || $0.hasPrefix("spend.warr.") || $0.hasPrefix("spend.trial.") })
            guard !d.settings.notificationsOff else { return }
            let cal = Cal.current
            // Гарантии: за 30 дней до окончания.
            for w in d.warranties {
                guard let day = cal.date(byAdding: .day, value: -30, to: w.expires),
                      let fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: day), fire > Date() else { continue }
                let c = UNMutableNotificationContent()
                c.title = String(localized: "Гарантия заканчивается")
                c.body = String(localized: "«\(w.name)» — до \(DayFormat.dayMonth(w.expires)). Если что-то не так, самое время обратиться в магазин.")
                center.add(UNNotificationRequest(identifier: "spend.warr.\(w.id.uuidString)", content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire), repeats: false)))
            }
            // Пробные периоды подписок: за день до первого списания.
            for r in d.recurring where r.isActive {
                guard let end = r.trialEnds, let day = cal.date(byAdding: .day, value: -1, to: end),
                      let fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: day), fire > Date() else { continue }
                let c = UNMutableNotificationContent()
                c.title = String(localized: "Завтра закончится пробный период")
                c.body = String(localized: "\(r.name): спишется \(Money.format(r.amount, r.currency)). Отменить можно сегодня.")
                center.add(UNNotificationRequest(identifier: "spend.trial.\(r.id.uuidString)", content: c,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire), repeats: false)))
            }
            guard d.settings.paymentReminders else { return }
            let end = cal.date(byAdding: .day, value: 15, to: Date()) ?? Date()
            for (i, r) in d.upcomingPayments(until: end).filter({ $0.kind == .expense && ($0.notifyDays ?? 1) >= 0 }).prefix(20).enumerated() {
                let ahead = max(0, r.notifyDays ?? 1)
                guard let dayBefore = cal.date(byAdding: .day, value: -ahead, to: cal.startOfDay(for: r.nextDate)),
                      let fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: dayBefore), fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = ahead == 1 ? String(localized: "Завтра: \(r.name)") : ahead == 0 ? String(localized: "Сегодня: \(r.name)") : String(localized: "Через \(ahead) дн.: \(r.name)")
                content.body = r.isVariable
                    ? String(localized: "Обычно около \(Money.format(r.estimate, r.currency)). Пришла квитанция — впишите сумму в Embera.")
                    : String(localized: "Спишется \(Money.format(r.amount, r.currency))") + (r.autoRecord ? String(localized: " — Embera запишет сам.") : ".")
                content.sound = .default
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: "spend.pay.\(i)", content: content,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

    /// Напоминание о долге в день срока, в 10:00.
    static func scheduleDebt(_ debt: Debt, at day: Date) {
        let cal = Cal.current
        guard let fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: day), fire > Date() else { return }
        let content = UNMutableNotificationContent()
        content.title = debt.iOwe ? String(localized: "Пора вернуть долг") : String(localized: "Срок возврата долга")
        content.body = debt.iOwe ? String(localized: "\(debt.person): \(Money.format(debt.left, debt.currency))") : String(localized: "\(debt.person) должен вернуть \(Money.format(debt.left, debt.currency))")
        content.sound = .default
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "spend.debt.\(debt.id.uuidString)", content: content,
                                                                     trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: (0..<7).map { "\(id).\($0)" })
    }
}

// MARK: - Альтернативные иконки

struct AppIconPicker: View {
    @State private var current = UIApplication.shared.alternateIconName
    private let icons: [(String?, String, String)] = [
        (nil, "Default", String(localized: "Мята")), ("AppIcon-Light", "Light", String(localized: "Светлая")), ("AppIcon-Coral", "Coral", String(localized: "Коралл")), ("AppIcon-Mono", "Mono", String(localized: "Моно")),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Text(String(localized: "Иконка приложения"))
            HStack(spacing: DS.s14) {
                ForEach(icons.indices, id: \.self) { i in
                    let icon = icons[i]
                    Button {
                        UIApplication.shared.setAlternateIconName(icon.0) { _ in
                            DispatchQueue.main.async { current = UIApplication.shared.alternateIconName }
                        }
                    } label: {
                        VStack(spacing: DS.s6) {
                            Image("IconPreview-\(icon.1)").resizable()
                                .frame(width: DS.iconXL, height: DS.iconXL)
                                .clipShape(RoundedRectangle(cornerRadius: DS.rM, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: DS.rL, style: .continuous)
                                    .strokeBorder(current == icon.0 ? Palette.control : .clear, lineWidth: 2.5).padding(-4))
                            Text(icon.2).font(.caption2).foregroundStyle(current == icon.0 ? Palette.ink : Palette.muted)
                        }
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, DS.s6)
    }
}

// MARK: - Предпросмотр импорта CSV

struct ImportPreview: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let pending: SettingsView.PendingImport
    var onImport: () -> Void

    var body: some View {
        let d = store.data
        let total = pending.txns.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        NavigationStack {
            GlassList {
                Section {
                    LabeledContent(String(localized: "Операций"), value: "\(pending.txns.count)")
                    LabeledContent(String(localized: "Расходы"), value: Money.format(total, d.base))
                    if pending.duplicates > 0 { LabeledContent(String(localized: "Уже есть в Embera"), value: "\(pending.duplicates)") }
                    if pending.skipped > 0 { LabeledContent(String(localized: "Не распознано"), value: "\(pending.skipped)") }
                }
                Section(String(localized: "Первые строки")) {
                    ForEach(pending.txns.prefix(25)) { t in
                        HStack {
                            VStack(alignment: .leading, spacing: DS.s2) {
                                Text(d.title(of: t)).lineLimit(1)
                                Text(DayFormat.chip(t.date) + " · " + (d.category(t.categoryID)?.name ?? String(localized: "Без категории"))).font(.caption).foregroundStyle(Palette.muted)
                            }
                            Spacer()
                            Text(Money.signed(t.amount, t.currency, kind: t.kind)).font(.subheadline.weight(.semibold))
                        }
                    }
                }
            }
            .themedList(Palette.slate)
            .navigationTitle(String(localized: "Проверьте импорт"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Импортировать")) { onImport(); dismiss() }.bold() }
            }
        }
    }
}

// MARK: - Экспорт с выбором периода и счёта

struct ExportOptionsView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var period = 0
    @State private var account: UUID?
    @State private var url: URL?

    private func data() -> AppData {
        var d = store.data
        let cal = Cal.current
        let start: Date? = {
            switch period {
            case 1: return d.thisMonth.start
            case 2: return cal.date(byAdding: .month, value: -3, to: Date())
            case 3: return cal.date(byAdding: .year, value: -1, to: Date())
            default: return nil
            }
        }()
        d.txns = d.txns.filter { t in (start.map { t.date >= $0 } ?? true) && (account == nil || t.accountID == account || t.toAccountID == account) }
        return d
    }

    var body: some View {
        let d = data()
        let base = store.data.base
        let spent = d.txns.filter { $0.kind == .expense }.reduce(0) { $0 + d.baseAmount($1) }
        let earned = d.txns.filter { $0.kind == .income }.reduce(0) { $0 + d.baseAmount($1) }
        let first = d.txns.map(\.date).min(), last = d.txns.map(\.date).max()
        NavigationStack {
            GlassList {
                ListIntro(symbol: "square.and.arrow.up.fill", title: String(localized: "Данные остаются вашими"), text: String(localized: "Выгрузите операции за нужный период в файл — для таблицы, бухгалтера или архива."), tint: Palette.income)
                Section {
                    ChipPicker(title: String(localized: "Период"), selection: $period,
                               options: [(0, String(localized: "Всё время")), (1, String(localized: "Этот месяц")), (2, String(localized: "3 месяца")), (3, String(localized: "Год"))])
                    IconField(symbol: "building.columns.fill") {
                        Picker(String(localized: "Счёт"), selection: $account) {
                            Text(String(localized: "Все счета")).tag(UUID?.none)
                            ForEach(store.data.accounts) { a in Label(a.name, systemImage: a.kind.symbol).tag(Optional(a.id)) }
                        }
                        .pickerValueOnly()
                    }
                }
                // Превью файла: сколько строк, какие суммы и за какие даты — видно до отправки.
                Section {
                    VStack(alignment: .leading, spacing: DS.s14) {
                        HStack(spacing: DS.s12) {
                            Image(systemName: "tablecells.fill")
                                .font(.title3.weight(.semibold)).foregroundStyle(.white)
                                .frame(width: 46, height: 46)
                                .background(Squircle().fill(LinearGradient(colors: [Palette.income.mix(with: .white, by: 0.15), Palette.income.mix(with: .black, by: 0.25)], startPoint: .top, endPoint: .bottom)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: url?.lastPathComponent ?? "Embera.csv").font(.headline.monospaced()).lineLimit(1).minimumScaleFactor(0.8)
                                if let first, let last {
                                    Text(verbatim: "\(DayFormat.chip(first)) – \(DayFormat.chip(last))").font(.caption).foregroundStyle(Palette.muted)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        HStack(spacing: DS.s8) {
                            exportStat(String(localized: "Операций"), "\(d.txns.count)", Palette.ink)
                            exportStat(String(localized: "Расходы"), Money.short(spent, base), Palette.coral)
                            exportStat(String(localized: "Доходы"), Money.short(earned, base), Palette.income)
                        }
                        VStack(alignment: .leading, spacing: DS.s6) {
                            Text(String(localized: "Колонки")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                            FlowChips(items: [String(localized: "Дата"), String(localized: "Тип"), String(localized: "Сумма"), String(localized: "Валюта"),
                                              String(localized: "Категория"), String(localized: "Счёт"), String(localized: "Заметка"), String(localized: "Теги")])
                        }
                    }
                    .padding(.vertical, DS.s6)
                    .animation(.snappy, value: d.txns.count)
                }
            }
            .scrollContentBackground(.hidden).backdrop(Palette.income)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Group {
                    if let url, !d.txns.isEmpty {
                        ShareLink(item: url) {
                            Label(String(localized: "Сохранить или отправить файл"), systemImage: "square.and.arrow.up")
                                .font(.headline).foregroundStyle(.white)
                                .frame(maxWidth: .infinity).frame(height: 54)
                                .background(Capsule().fill(LinearGradient(colors: [Palette.income, Palette.income.mix(with: .black, by: 0.2)], startPoint: .top, endPoint: .bottom)))
                                .shadow(color: Palette.income.opacity(0.4), radius: 14, y: 6)
                        }
                        .buttonStyle(PressStyle())
                    } else {
                        Text(String(localized: "Нет операций за этот период"))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                            .frame(maxWidth: .infinity).frame(height: 54)
                            .background(Capsule().fill(Palette.ink.opacity(0.06)))
                    }
                }
                .padding(.horizontal, DS.s20).padding(.bottom, DS.s8)
            }
            .navigationTitle(String(localized: "Экспорт в CSV"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() } } }
            .task(id: "\(period)-\(account?.uuidString ?? "")") { url = DataTransfer.exportCSV(data()) }
        }
    }

    private func exportStat(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: value).font(.system(.headline, design: .rounded)).monospacedDigit().foregroundStyle(tint)
                .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
            Text(title).font(.caption2).foregroundStyle(Palette.muted).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s10)
        .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
    }
}

/// Плашки в несколько строк (переносятся по ширине).
private struct FlowChips: View {
    var items: [String]
    var body: some View {
        FlowLayoutLite(spacing: DS.s6) {
            ForEach(items, id: \.self) { t in
                Text(t).font(.caption.weight(.semibold)).foregroundStyle(Palette.ink)
                    .padding(.horizontal, DS.s10).padding(.vertical, DS.s4)
                    .background(Capsule().fill(Palette.ink.opacity(0.07)))
            }
        }
    }
}

private struct FlowLayoutLite: Layout {
    var spacing: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > w { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height)
        }
        return CGSize(width: w, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > bounds.minX && x + s.width > bounds.maxX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}
