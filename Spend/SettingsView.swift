import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(SpendStore.self) private var store
    @State private var importing = false
    @State private var importMode: ImportMode = .csv

    enum ImportMode { case csv, backup }
    @State private var importMessage: String?
    @State private var confirmWipe = false
    @State private var showPro = false
    @State private var csvURL: URL?
    @State private var backupURL: URL?

    var body: some View {
        let d = store.data
        let s = d.settings
        List {
            Section {
                Button { showPro = true } label: { proBanner }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                TextField("Ваше имя", text: Binding(get: { s.userName }, set: { v in store.updateSettings { $0.userName = v } }))
                HStack {
                    Text("Мой час работы")
                    Spacer()
                    AmountField(placeholder: "не задан", value: Binding(get: { s.hourlyRate }, set: { v in store.updateSettings { $0.hourlyRate = v } }), currency: d.base)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 140)
                }
            } header: { Text("Профиль") } footer: {
                Text("Зная, сколько стоит ваш час, Spend покажет цену покупок и целей в часах работы: «кроссовки = 9 ч».")
            }
            .listRowBackground(Palette.card)

            Section {
                NavigationLink(value: HubPage.currency) {
                    row("eurosign.circle.fill", Palette.accent, "Основная валюта", value: "\(Currencies.flag(s.baseCurrency)) \(s.baseCurrency)")
                }
                NavigationLink(value: HubPage.budgets) {
                    row("chart.pie.fill", Color(hex: 0x4ADE80), "Бюджет на месяц", value: d.budget.map { Money.format($0, d.base) } ?? "не задан")
                }
                NavigationLink(value: HubPage.categories) { row("folder.fill", Color(hex: 0x38BDF8), "Категории") }
                NavigationLink(value: HubPage.accounts) { row("building.columns.fill", Color(hex: 0x60A5FA), "Счета") }
            } header: { Text("Основное") }
            .listRowBackground(Palette.card)

            Section {
                Picker(selection: Binding(get: { s.heroStyle }, set: { v in store.updateSettings { $0.heroStyle = v } })) {
                    ForEach(HeroStyle.allCases) { h in Text(h.title).tag(h) }
                } label: { row("circle.dashed", Palette.violet, "Главный экран") }
                Toggle(isOn: Binding(get: { s.hideAmounts }, set: { v in store.updateSettings { $0.hideAmounts = v } })) {
                    row("eye.slash.fill", Palette.muted, "Скрывать суммы")
                }
                AppIconPicker()
            } header: { Text("Вид") } footer: {
                Text("Суммы можно быстро скрыть и долгим нажатием на главную цифру — удобно в метро.")
            }
            .listRowBackground(Palette.card)

            Section {
                Toggle(isOn: Binding(get: { s.lockWithFaceID }, set: { v in toggleLock(v) })) {
                    row("faceid", Palette.blue, "Вход по Face ID")
                }
                Toggle(isOn: Binding(get: { s.dailyReminder }, set: { v in toggleReminder(v) })) {
                    row("bell.badge.fill", Palette.coral, "Напоминание в 21:00")
                }
                Toggle(isOn: Binding(get: { s.paymentReminders }, set: { v in togglePayments(v) })) {
                    row("calendar.badge.clock", Color(hex: 0x818CF8), "Напоминать о платежах")
                }
                Toggle(isOn: Binding(get: { s.spotlight }, set: { v in
                    store.updateSettings { $0.spotlight = v }
                    SpotlightIndex.reindex(store.data)
                })) {
                    row("magnifyingglass", Palette.muted, "Траты в поиске iPhone")
                }
            } header: { Text("Безопасность и напоминания") } footer: {
                Text("Напомним записать траты, только если за день ничего не добавлено, и накануне регулярных платежей. В поиск iPhone попадают название, место и дата — без сумм.")
            }
            .listRowBackground(Palette.card)

            Section {
                if let csvURL {
                    ShareLink(item: csvURL) { row("tablecells.fill", Palette.accent, "Экспорт в CSV", value: "\(d.txns.count)") }
                }
                Button { importMode = .csv; importing = true } label: { row("square.and.arrow.down.fill", Palette.blue, "Импорт из CSV") }
                if let backupURL {
                    ShareLink(item: backupURL) { row("externaldrive.fill", Palette.violet, "Резервная копия") }
                }
                Button { importMode = .backup; importing = true } label: { row("arrow.counterclockwise.circle.fill", Palette.amber, "Восстановить из копии") }
            } header: { Text("Данные") } footer: {
                Text("Все данные хранятся только на этом iPhone и в его резервной копии iCloud. Spend не отправляет ваши траты на серверы.")
            }
            .listRowBackground(Palette.card)

            Section {
                NavigationLink(value: HubPage.siri) { row("waveform", Color(hex: 0xE879F9), "Siri и Команды") }
                NavigationLink(value: HubPage.autoImport) { row("apple.logo", .white, "Apple Pay автоимпорт") }
                NavigationLink(value: HubPage.history) { row("clock.arrow.circlepath", Palette.violet, "История изменений") }
            }
            .listRowBackground(Palette.card)

            Section {
                Button(role: .destructive) { confirmWipe = true } label: {
                    Label("Удалить все данные", systemImage: "trash").foregroundStyle(Palette.coral)
                }
            }
            .listRowBackground(Palette.card)

            Section {
                VStack(spacing: 6) {
                    Text("Spend \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Palette.muted)
                    Text("Сделано с заботой о ваших деньгах").font(.caption).foregroundStyle(Palette.faint)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
        .scrollContentBackground(.hidden)
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            csvURL = DataTransfer.exportCSV(d)
            backupURL = DataTransfer.exportBackup(d)
        }
        .fileImporter(isPresented: $importing,
                      allowedContentTypes: importMode == .csv ? [.commaSeparatedText, .plainText, .text] : [.json]) { result in
            if importMode == .csv { importCSV(result) } else { restore(result) }
        }
        .alert("Импорт", isPresented: Binding(get: { importMessage != nil }, set: { if !$0 { importMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(importMessage ?? "") }
        .confirmationDialog("Удалить все данные?", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("Удалить всё безвозвратно", role: .destructive) {
                store.change { $0 = AppData() }
                UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
                SpotlightIndex.removeAll()
            }
        } message: {
            Text("Операции, счета, цели и настройки будут удалены. Сначала сохраните резервную копию.")
        }
        .sheet(isPresented: $showPro) { ProView() }
    }

    private var proBanner: some View {
        HStack(spacing: 14) {
            Image(systemName: "crown.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(.black)
                .frame(width: 50, height: 50).background(Circle().fill(Palette.amber))
            VStack(alignment: .leading, spacing: 2) {
                Text("Spend Pro").font(.system(.headline, design: .rounded)).foregroundStyle(.white)
                Text("Без лимитов, семейный доступ, все виджеты").font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Palette.muted)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Palette.amber.opacity(0.25), Palette.coral.opacity(0.12)], startPoint: .topLeading, endPoint: .bottomTrailing))
        )
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(Palette.amber.opacity(0.3)))
    }

    private func row(_ symbol: String, _ tint: Color, _ title: String, value: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 14, weight: .semibold)).foregroundStyle(tint == .white ? .black : .white)
                .frame(width: 30, height: 30).background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(tint))
            Text(title).foregroundStyle(.white)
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
                if await Biometrics.authenticate(reason: "Включить вход по Face ID") { store.updateSettings { $0.lockWithFaceID = true } }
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
                if ok { Reminder.schedule(store.data) } else { importMessage = "Разрешите уведомления для Spend в Настройках iOS." }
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
            importMessage = "Не удалось прочитать файл."
            return
        }
        let parsed = DataTransfer.parse(text, into: store.data)
        let fresh = DataTransfer.dedupe(parsed.txns, against: store.data.txns)
        guard !fresh.isEmpty else {
            importMessage = parsed.txns.isEmpty ? "Не нашёл операций. Нужны колонки с датой и суммой." : "Все операции из файла уже есть в Spend."
            return
        }
        store.change { d in
            d.txns.append(contentsOf: fresh)
            d.log(.added, type: "Импорт", title: "CSV: \(fresh.count) операций", symbol: "square.and.arrow.down.fill", color: 0x60A5FA)
        }
        let dup = parsed.txns.count - fresh.count
        importMessage = "Добавлено \(fresh.count) \(plural(fresh.count, "операция", "операции", "операций"))."
            + (dup > 0 ? " Пропущено дубликатов: \(dup)." : "")
            + (parsed.skipped > 0 ? " Не распознано строк: \(parsed.skipped)." : "")
        csvURL = DataTransfer.exportCSV(store.data)
    }

    private func restore(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), let restored = DataTransfer.restore(from: data) else {
            importMessage = "Это не резервная копия Spend."
            return
        }
        store.change { $0 = restored }
        importMessage = "Восстановлено: \(restored.txns.count) операций, \(restored.accounts.count) счетов."
    }
}

// MARK: - Ежедневное напоминание

enum Reminder {
    static let id = "spend.daily"

    /// Ставит напоминание на 21:00 ближайших 7 дней, пропуская дни, когда уже что-то записано.
    static func schedule(_ d: AppData) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<7).map { "\(id).\($0)" })
        schedulePayments(d)
        guard d.settings.dailyReminder else { return }
        let cal = Calendar.current
        for i in 0..<7 {
            guard let day = cal.date(byAdding: .day, value: i, to: cal.startOfDay(for: Date())),
                  let fire = cal.date(bySettingHour: 21, minute: 0, second: 0, of: day), fire > Date() else { continue }
            let hasEntries = d.txns.contains { cal.isDate($0.createdAt, inSameDayAs: day) }
            if hasEntries { continue }
            let content = UNMutableNotificationContent()
            content.title = "Spend"
            content.body = ["Как прошёл день? Запишите траты — это 10 секунд.", "Не забудьте записать сегодняшние траты 💸", "Пара касаний — и день учтён."][i % 3]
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
            center.removePendingNotificationRequests(withIdentifiers: reqs.map(\.identifier).filter { $0.hasPrefix("spend.pay.") })
            guard d.settings.paymentReminders else { return }
            let cal = Calendar.current
            let end = cal.date(byAdding: .day, value: 15, to: Date()) ?? Date()
            for (i, r) in d.upcomingPayments(until: end).filter({ $0.kind == .expense }).prefix(20).enumerated() {
                guard let dayBefore = cal.date(byAdding: .day, value: -1, to: cal.startOfDay(for: r.nextDate)),
                      let fire = cal.date(bySettingHour: 10, minute: 0, second: 0, of: dayBefore), fire > Date() else { continue }
                let content = UNMutableNotificationContent()
                content.title = "Завтра: \(r.name)"
                content.body = "Спишется \(Money.format(r.amount, r.currency))" + (r.autoRecord ? " — Spend запишет сам." : ".")
                content.sound = .default
                let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
                center.add(UNNotificationRequest(identifier: "spend.pay.\(i)", content: content,
                                                 trigger: UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)))
            }
        }
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: (0..<7).map { "\(id).\($0)" })
    }
}

// MARK: - Альтернативные иконки

struct AppIconPicker: View {
    @State private var current = UIApplication.shared.alternateIconName
    private let icons: [(String?, String, String)] = [
        (nil, "Default", "Мята"), ("AppIcon-Light", "Light", "Светлая"), ("AppIcon-Coral", "Coral", "Коралл"), ("AppIcon-Mono", "Mono", "Моно"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Иконка приложения")
            HStack(spacing: 14) {
                ForEach(icons.indices, id: \.self) { i in
                    let icon = icons[i]
                    Button {
                        UIApplication.shared.setAlternateIconName(icon.0) { _ in
                            DispatchQueue.main.async { current = UIApplication.shared.alternateIconName }
                        }
                    } label: {
                        VStack(spacing: 6) {
                            Image("IconPreview-\(icon.1)").resizable()
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .strokeBorder(current == icon.0 ? Palette.accent : .clear, lineWidth: 2.5).padding(-4))
                            Text(icon.2).font(.caption2).foregroundStyle(current == icon.0 ? .white : Palette.muted)
                        }
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 6)
    }
}
