import SwiftUI
import LinkPresentation
import StoreKit
import PhotosUI
import Vision
import CoreImage
import UserNotifications

// MARK: - Карточки главного экрана

enum HomeCard: String, CaseIterable, Identifiable {
    case stats, metrics, streak, week, scoreUpcoming, subscriptions, recent, tracker, goal, wishlist, accounts, credit, debts, work, family, trends, catBudgets
    var id: String { rawValue }

    var title: String {
        switch self {
        case .stats: return String(localized: "Сегодня и неделя")
        case .metrics: return String(localized: "Пузыри показателей")
        case .streak: return String(localized: "Серия записей")
        case .week: return String(localized: "Неделя по дням")
        case .scoreUpcoming: return String(localized: "Оценка и платежи")
        case .subscriptions: return String(localized: "Подписки")
        case .recent: return String(localized: "Недавние")
        case .tracker: return String(localized: "Отказ от привычки")
        case .goal: return String(localized: "Цель")
        case .wishlist: return String(localized: "Хотелки")
        case .accounts: return String(localized: "Счета")
        case .credit: return String(localized: "Кредитные карты")
        case .debts: return String(localized: "Долги")
        case .work: return String(localized: "Работа и смены")
        case .family: return String(localized: "Кто что платит")
        case .trends: return String(localized: "Тенденции")
        case .catBudgets: return String(localized: "Бюджеты категорий")
        }
    }

    /// Цвет плитки карточки — по смыслу, как на главной.
    var tint: Color {
        switch self {
        case .stats: return Palette.amber
        case .metrics: return Palette.sky
        case .streak: return Palette.coral
        case .week: return Palette.blue
        case .scoreUpcoming: return Palette.magenta
        case .subscriptions: return Palette.indigo
        case .recent: return Palette.muted
        case .tracker: return Palette.lime
        case .goal: return Palette.income
        case .wishlist: return Palette.magenta
        case .accounts: return Palette.blue
        case .credit: return Palette.violet
        case .debts: return Palette.coral
        case .work: return Palette.amber
        case .family: return Palette.indigo
        case .trends: return Palette.violet
        case .catBudgets: return Palette.cyan
        }
    }

    var symbol: String {
        switch self {
        case .stats: return "calendar"
        case .metrics: return "circle.grid.2x1.fill"
        case .streak: return "flame.fill"
        case .week: return "chart.bar.fill"
        case .scoreUpcoming: return "gauge.with.dots.needle.67percent"
        case .subscriptions: return "arrow.triangle.2.circlepath"
        case .recent: return "list.bullet"
        case .tracker: return "leaf.fill"
        case .goal: return "target"
        case .wishlist: return "gift.fill"
        case .accounts: return "building.columns.fill"
        case .credit: return "creditcard.and.123"
        case .debts: return "arrow.left.arrow.right.circle.fill"
        case .work: return "clock.badge.checkmark.fill"
        case .family: return "person.2.fill"
        case .trends: return "chart.line.uptrend.xyaxis"
        case .catBudgets: return "chart.pie.fill"
        }
    }

    /// Порядок из настроек; новые карточки — в конец.
    static func ordered(_ s: AppSettings) -> [HomeCard] {
        var list = s.homeOrder.compactMap(HomeCard.init(rawValue:))
        for c in allCases where !list.contains(c) { list.append(c) }
        return list
    }
}

struct HomeEditorView: View {
    @Environment(SpendStore.self) private var store
    @State private var cards: [HomeCard] = []
    @State private var openMetrics = false
    @State private var openLook = false

    var body: some View {
        let hidden = Set(store.settings.homeHidden)
        GlassList {
            ListIntro(symbol: "square.grid.2x2.fill", title: String(localized: "Главная под вас"), text: String(localized: "Включайте только нужные карточки и тяните их в свой порядок."), tint: Palette.accent)
            Section {
                ForEach(cards) { c in
                    let on = !hidden.contains(c.rawValue)
                    HStack(spacing: DS.s12) {
                        Image(systemName: c.symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: DS.iconS, height: DS.iconS)
                            .background(RoundedRectangle(cornerRadius: DS.rS, style: .continuous)
                                .fill(LinearGradient(colors: [c.tint.mix(with: .white, by: 0.1), c.tint.mix(with: .black, by: 0.2)], startPoint: .top, endPoint: .bottom)))
                            .saturation(on ? 1 : 0)
                            .opacity(on ? 1 : 0.5)
                        Text(c.title).foregroundStyle(on ? Palette.ink : Palette.muted)
                        Spacer()
                        Toggle("", isOn: Binding(get: { !hidden.contains(c.rawValue) }, set: { on in
                            store.updateSettings { s in
                                s.homeHidden.removeAll { $0 == c.rawValue }
                                if !on { s.homeHidden.append(c.rawValue) }
                            }
                        }))
                        .labelsHidden().fixedSize()
                    }
                }
                .onMove { from, to in
                    cards.move(fromOffsets: from, toOffset: to)
                    store.updateSettings { $0.homeOrder = cards.map(\.rawValue) }
                }
            } footer: {
                Text(String(localized: "Перетащите, чтобы поменять порядок. Выключенные карточки не показываются на главном экране."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            HomeLookSection()
            Section {
                // В режиме перестановки ссылки списка неактивны — открываем экраны кнопками.
                linkRow(String(localized: "Пузыри показателей"), "circle.grid.2x1.fill", Palette.blue) { openMetrics = true }
                linkRow(String(localized: "Оформление"), "paintpalette.fill", Palette.magenta) { openLook = true }
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Button(String(localized: "Вернуть как было")) {
                    store.updateSettings { $0.homeOrder = []; $0.homeHidden = [] }
                    cards = HomeCard.allCases
                }
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .environment(\.editMode, .constant(.active))
        .themedList(Palette.violet)
        .navigationTitle(String(localized: "Главный экран"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(isPresented: $openMetrics) { MetricsEditor() }
        .navigationDestination(isPresented: $openLook) { AppearanceView() }
        .onAppear { cards = HomeCard.ordered(store.settings) }
    }

    private func linkRow(_ title: String, _ symbol: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.s12) {
                Image(systemName: symbol).font(.system(.subheadline, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: DS.iconS, height: DS.iconS)
                    .background(RoundedRectangle(cornerRadius: DS.rS, style: .continuous).fill(color))
                Text(title).foregroundStyle(Palette.ink)
                Spacer()
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Palette.faint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Веер иконок подписок

struct SubscriptionFan: View {
    let items: [RecurringPayment]
    var size: CGFloat = 46

    var body: some View {
        let shown = Array(items.prefix(5))
        ZStack {
            ForEach(Array(shown.enumerated()), id: \.element.id) { i, r in
                let mid = Double(shown.count - 1) / 2
                let angle = (Double(i) - mid) * 14
                Text(String(r.name.prefix(1)).uppercased())
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded))
                    .foregroundStyle(Palette.ink)
                    .frame(width: size, height: size)
                    .background(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).fill(Color(hex: r.colorHex).gradient))
                    .overlay(RoundedRectangle(cornerRadius: size * 0.28, style: .continuous).strokeBorder(Color.black.opacity(0.35), lineWidth: 2))
                    .rotationEffect(.degrees(angle), anchor: .bottom)
                    .offset(x: (Double(i) - mid) * size * 0.42, y: abs(Double(i) - mid) * 4)
                    .zIndex(Double(i))
            }
        }
        .frame(height: size + 14)
        .accessibilityHidden(true)
    }
}

// MARK: - Напоминания

struct ReminderSettingsView: View {
    @Environment(SpendStore.self) private var store

    var body: some View {
        let s = store.settings
        let symbols = Cal.current.veryShortWeekdaySymbols
        let order = (0..<7).map { (($0 + Cal.current.firstWeekday - 1) % 7) + 1 }
        GlassList {
            ListIntro(symbol: "bell.badge.fill", title: String(localized: "Только полезные сигналы"), text: String(localized: "Выберите, о чём Embera напоминает, а о чём молчит."), tint: Palette.coral)
            Section {
                Toggle(String(localized: "Уведомления Embera"), isOn: Binding(get: { !s.notificationsOff }, set: { v in
                    store.updateSettings { $0.notificationsOff = !v }
                    if v { Reminder.schedule(store.data) } else { UNUserNotificationCenter.current().removeAllPendingNotificationRequests() }
                }))
            } footer: {
                Text(String(localized: "Общий выключатель: напоминания, платежи, пробные периоды, гарантии и долги."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                Toggle(String(localized: "Ежедневное напоминание"), isOn: Binding(get: { s.dailyReminder }, set: { v in
                    Task { @MainActor in
                        var ok = v
                        if v { ok = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false }
                        store.updateSettings { $0.dailyReminder = ok }
                        Reminder.schedule(store.data)
                    }
                }))
            }
            .listRowBackground(Rectangle().fill(.surface))
            if s.dailyReminder {
                Section {
                    HStack(spacing: DS.s6) {
                        ForEach(order, id: \.self) { w in
                            let on = s.reminderDays.contains(w)
                            Button {
                                store.updateSettings { st in
                                    if on { st.reminderDays.removeAll { $0 == w } } else { st.reminderDays.append(w) }
                                }
                                Reminder.schedule(store.data)
                            } label: {
                                Text(symbols[w - 1])
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(on ? Palette.onControl : Palette.ink)
                                    .frame(maxWidth: .infinity).frame(height: 40)
                                    .background(Circle().fill(on ? Palette.control : Palette.ink.opacity(0.08)))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    DatePicker(String(localized: "Время"), selection: Binding(get: {
                        Cal.current.date(bySettingHour: s.reminderHour, minute: s.reminderMinute, second: 0, of: Date()) ?? Date()
                    }, set: { v in
                        let c = Cal.current.dateComponents([.hour, .minute], from: v)
                        store.updateSettings { $0.reminderHour = c.hour ?? 21; $0.reminderMinute = c.minute ?? 0 }
                        Reminder.schedule(store.data)
                    }), displayedComponents: .hourAndMinute)
                    TextField(String(localized: "Свой текст (необязательно)"), text: Binding(get: { s.reminderText }, set: { v in
                        store.updateSettings { $0.reminderText = v }
                    }), axis: .vertical)
                    .onSubmit { Reminder.schedule(store.data) }
                } header: { Text(String(localized: "Когда и что")) } footer: {
                    Text(String(localized: "Напомним, только если в этот день ещё ничего не записано."))
                }
                .listRowBackground(Rectangle().fill(.surface))
            }
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.amber)
        .navigationTitle(String(localized: "Напоминания"))
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { Reminder.schedule(store.data) }
    }
}

// MARK: - Общие настройки

struct GeneralSettingsView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.requestReview) private var requestReview
    @State private var sampleURL: URL?
    @State private var tipsPending = UserDefaults.standard.bool(forKey: "resetTips")
    @State private var askRestart = false
    // `-links` открывает «Ссылки и касание сзади» сразу — для снимков.
    @State private var showLinks = DebugFlags.args.contains("-links")

    var body: some View {
        let s = store.settings
        GlassList {
            ListIntro(symbol: "slider.horizontal.3", title: String(localized: "Как ведёт себя приложение"), text: String(localized: "Язык голоса и мелочи, которые делают запись быстрее."), tint: Palette.sky)
            Section {
                // Все языки, которые распознаёт iPhone, — на отдельном экране с поиском.
                NavigationLink { VoiceLanguageView() } label: {
                    LabeledContent(String(localized: "Язык голоса"), value: VoiceLanguageView.title(s.voiceLanguage))
                }
                Picker(String(localized: "Первый день недели"), selection: Binding(get: { s.firstWeekday }, set: { v in
                    store.updateSettings { $0.firstWeekday = v }
                })) {
                    Text(String(localized: "Как в iPhone")).tag(0)
                    Text(Calendar.current.standaloneWeekdaySymbols[1]).tag(2)
                    Text(Calendar.current.standaloneWeekdaySymbols[0]).tag(1)
                    Text(Calendar.current.standaloneWeekdaySymbols[6]).tag(7)
                }
                Toggle(String(localized: "Вибро при нажатиях"), isOn: Binding(get: { s.haptics }, set: { v in store.updateSettings { $0.haptics = v } }))
                Toggle(String(localized: "Округлять суммы"), isOn: Binding(get: { s.roundTotals }, set: { v in store.updateSettings { $0.roundTotals = v } }))
            } footer: {
                Text(String(localized: "Округление убирает копейки во всех суммах на экране; в данных они остаются."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                NavigationLink { AppearanceView() } label: { ThinLabel(String(localized: "Оформление"), "paintpalette.fill") }
                Picker(String(localized: "Тема"), selection: Binding(get: { s.theme }, set: { v in store.updateSettings { $0.theme = v } })) {
                    Text(String(localized: "Тёмная")).tag(0)
                    Text(String(localized: "Как в системе")).tag(1)
                    Text(String(localized: "Светлая")).tag(2)
                }
                VStack(alignment: .leading, spacing: DS.s10) {
                    Text(String(localized: "Цвет акцента"))
                    // Выбранный цвет виден всегда — даже если его выбрали в «Оформлении» из большой палитры.
                    let current = Palette.accentHex
                    let swatches = Palette.accents.contains(current) ? Palette.accents : [current] + Array(Palette.accents.prefix(Palette.accents.count - 1))
                    // Кружки делят ширину строки поровну — ряд не вылезает за край при любом размере экрана.
                    HStack(spacing: 0) {
                        ForEach(swatches, id: \.self) { h in
                            let on = current == h
                            Button {
                                Palette.setAccent(h)
                                store.updateSettings { $0.accentHex = h }
                            } label: {
                                Circle().fill(Palette.swatch(h)).frame(width: DS.iconS, height: DS.iconS)
                                    .overlay { if on { Image(systemName: "checkmark").font(.caption.weight(.heavy)).foregroundStyle(.black.opacity(0.75)) } }
                                    .padding(4)
                                    .overlay(Circle().strokeBorder(Palette.ink, lineWidth: on ? 2 : 0))
                                    .animation(.snappy, value: on)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(h == 0xF5F5F5 ? String(localized: "Монохром") : String(localized: "Цвет"))
                        }
                    }
                }
                .padding(.vertical, DS.s4)
                Toggle(String(localized: "Доходы на главной"), isOn: Binding(get: { s.showIncomeOnHome }, set: { v in store.updateSettings { $0.showIncomeOnHome = v } }))
                Toggle(String(localized: "Переводы вне капитала — расход"), isOn: Binding(get: { s.transfersAsExpense }, set: { v in store.updateSettings { $0.transfersAsExpense = v } }))
                Toggle(String(localized: "Корректировка как доход/расход"), isOn: Binding(get: { s.adjustmentAsFlow }, set: { v in store.updateSettings { $0.adjustmentAsFlow = v } }))
                Toggle(String(localized: "Долг как доход/расход"), isOn: Binding(get: { s.debtAsFlow }, set: { v in store.updateSettings { $0.debtAsFlow = v } }))
                Toggle(String(localized: "Встряхнуть — новая трата"), isOn: Binding(get: { s.shakeToAdd }, set: { v in store.updateSettings { $0.shakeToAdd = v } }))
                // Подсказки TipKit сбрасываются только при запуске — поэтому сразу предлагаем перезапуск,
                // а строка показывает, что сброс уже запланирован.
                Button {
                    UserDefaults.standard.set(true, forKey: "resetTips")
                    tipsPending = true
                    askRestart = true
                } label: {
                    HStack(spacing: DS.s12) {
                        Image(systemName: tipsPending ? "checkmark.circle.fill" : "lightbulb.max.fill")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(Palette.accent)
                            .contentTransition(.symbolEffect(.replace))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Показать подсказки заново")).foregroundStyle(Palette.ink)
                            if tipsPending {
                                Text(String(localized: "Появятся после перезапуска")).font(.caption).foregroundStyle(Palette.muted)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.success, trigger: tipsPending)
                .confirmationDialog(String(localized: "Подсказки появятся после перезапуска"), isPresented: $askRestart, titleVisibility: .visible) {
                    Button(String(localized: "Закрыть приложение")) { exit(0) }
                    Button(String(localized: "Позже"), role: .cancel) {}
                }
            } header: { Text(String(localized: "Главная")) } footer: {
                Text(String(localized: "Перевод на счёт, который не входит в капитал (например, вклад у родителей), будет считаться тратой. Корректировка остатка и движение по долгам по умолчанию не попадают в статистику."))
            }
            .listRowBackground(Rectangle().fill(.surface))
            Section {
                NavigationLink { HelpView() } label: { ThinLabel(String(localized: "Справочник"), "questionmark.circle.fill") }
                NavigationLink { DeeplinksView() } label: { ThinLabel(String(localized: "Ссылки и касание сзади"), "link") }
                Button(String(localized: "Оценить Embera")) { requestReview() }
                if let sampleURL {
                    ShareLink(item: sampleURL) { Text(String(localized: "Пример CSV для импорта")) }
                }
                Link(String(localized: "Условия использования"), destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                NavigationLink(String(localized: "Конфиденциальность")) { PrivacyView() }
                Button {
                    let v = "Embera \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") (\(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""))"
                    UIPasteboard.general.string = v
                    store.show(String(localized: "Скопировано"), symbol: "doc.on.doc.fill")
                } label: {
                    LabeledContent(String(localized: "Версия"), value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                }
            } header: { Text(String(localized: "Поддержка")) } footer: {
                Text(String(localized: "Заполните пример своими операциями и загрузите через «Импорт из CSV» в настройках."))
            }
            .listRowBackground(Rectangle().fill(.surface))
        }
        .scrollContentBackground(.hidden)
        .themedList(Palette.slate)
        .navigationTitle(String(localized: "Общие"))
        .navigationDestination(isPresented: $showLinks) { DeeplinksView() }
        .navigationBarTitleDisplayMode(.inline)
        .task { if sampleURL == nil { sampleURL = DataTransfer.writeTemp(DataTransfer.sampleCSV, name: "Embera-sample.csv") } }
    }
}

// MARK: - Автокопия в iCloud Drive

enum AutoBackup {
    /// Папка «Spend» в iCloud Drive; без iCloud — папка приложения в «Файлах».
    static func folder() -> (url: URL, cloud: Bool)? {
        let fm = FileManager.default
        if let c = fm.url(forUbiquityContainerIdentifier: nil)?.appendingPathComponent("Documents", isDirectory: true) {
            try? fm.createDirectory(at: c, withIntermediateDirectories: true)
            return (c, true)
        }
        guard let docs = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        let dir = docs.appendingPathComponent("Backups", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return (dir, false)
    }

    /// Раз в сутки, в фоне. Хранит 7 последних копий.
    static func runIfNeeded(_ store: SpendStore, force: Bool = false) {
        let s = store.settings
        guard force || s.autoBackup else { return }
        if !force, let last = s.lastBackup, Date().timeIntervalSince(last) < 20 * 3600 { return }
        let data = store.data
        DispatchQueue.global(qos: .utility).async {
            guard let (dir, _) = folder() else { return }
            let enc = JSONEncoder()
            enc.outputFormatting = [.prettyPrinted, .sortedKeys]
            enc.dateEncodingStrategy = .iso8601
            guard let json = try? enc.encode(data) else { return }
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"
            let url = dir.appendingPathComponent("Embera-\(f.string(from: Date())).json")
            var err: NSError?
            NSFileCoordinator().coordinate(writingItemAt: url, options: .forReplacing, error: &err) { u in try? json.write(to: u) }
            let fm = FileManager.default
            if let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).filter({ $0.lastPathComponent.hasPrefix("Embera-") }).sorted(by: { $0.lastPathComponent > $1.lastPathComponent }), files.count > 7 {
                for old in files.dropFirst(7) { try? fm.removeItem(at: old) }
            }
            DispatchQueue.main.async { store.updateSettings { $0.lastBackup = Date() } }
        }
    }
}

// MARK: - Хотелки

enum WishImages {
    static var dir: URL? {
        guard let c = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SharedStore.appGroup) else { return nil }
        let d = c.appendingPathComponent("wishes", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func url(_ name: String) -> URL? { dir?.appendingPathComponent(name) }
    static func image(_ name: String?) -> UIImage? { name.flatMap(url).flatMap { UIImage(contentsOfFile: $0.path) } }

    static func save(_ img: UIImage) -> String? {
        let name = UUID().uuidString + ".png"
        guard let url = url(name), let data = img.pngData() else { return nil }
        try? data.write(to: url)
        return name
    }

    /// Вырезает главный объект с фото (iOS 17+). Если не вышло — исходное фото.
    static func cutout(_ img: UIImage) async -> UIImage {
        guard let cg = img.normalized().cgImage else { return img }
        return await Task.detached(priority: .userInitiated) {
            let req = VNGenerateForegroundInstanceMaskRequest()
            let handler = VNImageRequestHandler(cgImage: cg)
            guard (try? handler.perform([req])) != nil, let obs = req.results?.first,
                  let buf = try? obs.generateMaskedImage(ofInstances: obs.allInstances, from: handler, croppedToInstancesExtent: true) else { return img }
            let ci = CIImage(cvPixelBuffer: buf)
            guard let out = CIContext().createCGImage(ci, from: ci.extent) else { return img }
            return UIImage(cgImage: out)
        }.value
    }

    /// Наклейка: вырезанный предмет в белой обводке. Если вырезать не удалось —
    /// фото превращается в карточку с белой рамкой и скруглёнными углами, как напечатанный стикер.
    static func sticker(_ img: UIImage) async -> UIImage {
        let cut = await cutout(img)
        let isCut = cut !== img
        let base = cut.normalized(maxSide: 1000)
        guard let cg = base.cgImage else { return cut }
        return await Task.detached(priority: .userInitiated) {
            let w = CGFloat(cg.width), h = CGFloat(cg.height)
            let border = max(8, max(w, h) * 0.035)
            if isCut {
                // Обводка: альфа предмета, раздутая на ширину рамки и залитая белым.
                let src = CIImage(cgImage: cg).transformed(by: CGAffineTransform(translationX: border * 2, y: border * 2))
                let canvas = CGRect(x: 0, y: 0, width: w + border * 4, height: h + border * 4)
                let white = src.applyingFilter("CIColorMatrix", parameters: [
                    "inputRVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 0, z: 0, w: 0),
                    "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0), "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 1),
                    "inputBiasVector": CIVector(x: 1, y: 1, z: 1, w: 0),
                ])
                let outline = white.applyingFilter("CIMorphologyMaximum", parameters: ["inputRadius": border])
                    .applyingGaussianBlur(sigma: 1.2).cropped(to: canvas)
                let out = src.composited(over: outline).cropped(to: canvas)
                guard let res = CIContext().createCGImage(out, from: canvas) else { return cut }
                return UIImage(cgImage: res)
            } else {
                // Карточка: белая рамка, скруглённые углы.
                let size = CGSize(width: w + border * 2, height: h + border * 2)
                let r = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; return f }())
                return r.image { _ in
                    UIColor.white.setFill()
                    UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: border * 1.6).fill()
                    let inner = CGRect(x: border, y: border, width: w, height: h)
                    UIBezierPath(roundedRect: inner, cornerRadius: border * 0.8).addClip()
                    base.draw(in: inner)
                }
            }
        }.value
    }

    /// Наклон наклейки: у каждой хотелки свой, но постоянный — живая стопка, а не ровная сетка.
    static func tilt(_ id: UUID) -> Double {
        let v = id.uuid.0 ^ id.uuid.5 ^ id.uuid.11
        return Double(Int(v % 9) - 4)
    }
}

extension UIImage {
    /// Поворачивает пиксели по ориентации и уменьшает до 1200 px.
    func normalized(maxSide: CGFloat = 1200) -> UIImage {
        let scale = min(1, maxSide / max(size.width, size.height))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let r = UIGraphicsImageRenderer(size: target)
        return r.image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}

struct WishlistView: View {
    @Environment(SpendStore.self) private var store
    @State private var editing: Wish?
    @State private var adding = false
    @State private var query = ""
    @State private var sort: WishSort = .newest
    @State private var collection: String?
    /// 0 — «Хочу», 1 — «Есть» (куплено, в том числе проданное).
    @State private var shelf = 0
    @State private var sharing: [Any]?

    enum WishSort: String, CaseIterable, Identifiable {
        case newest, cheap, expensive, date
        var id: String { rawValue }
        var title: String {
            switch self {
            case .newest: return String(localized: "Сначала новые")
            case .cheap: return String(localized: "Сначала дешёвые")
            case .expensive: return String(localized: "Сначала дорогие")
            case .date: return String(localized: "По дате желания")
            }
        }
        var symbol: String {
            switch self {
            case .newest: return "sparkles"
            case .cheap: return "arrow.down.circle"
            case .expensive: return "arrow.up.circle"
            case .date: return "calendar"
            }
        }
    }

    private func sorted(_ list: [Wish], _ d: AppData) -> [Wish] {
        switch sort {
        case .newest: return list.sorted { $0.createdAt > $1.createdAt }
        case .cheap: return list.sorted { d.convert($0.price, from: $0.currency, to: d.base) < d.convert($1.price, from: $1.currency, to: d.base) }
        case .expensive: return list.sorted { d.convert($0.price, from: $0.currency, to: d.base) > d.convert($1.price, from: $1.currency, to: d.base) }
        case .date: return list.sorted { ($0.targetDate ?? .distantFuture) < ($1.targetDate ?? .distantFuture) }
        }
    }

    var body: some View {
        let d = store.data
        let collections = d.wishes.compactMap(\.collection).filter { !$0.isEmpty }.uniqued()
        let visible = d.wishes.filter { w in
            (query.isEmpty || w.name.localizedCaseInsensitiveContains(query) || (w.store ?? "").localizedCaseInsensitiveContains(query))
                && (collection == nil || w.collection == collection)
        }
        let open = sorted(visible.filter { !$0.bought }, d), bought = visible.filter(\.bought)
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                if d.wishes.isEmpty {
                    VStack(spacing: DS.s10) {
                        Image(systemName: "gift.fill").font(.system(size: DS.fixed(40))).foregroundStyle(Palette.coral)
                        Text(String(localized: "Список хотелок")).font(.title3.weight(.bold))
                        Text(String(localized: "Добавьте то, что хочется купить: фото, цену и ссылку. Embera покажет, сколько часов работы это стоит, и вырежет фон с фото."))
                            .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, DS.s40)
                }
                if !collections.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: DS.s8) {
                            Button { collection = nil } label: { Chip(title: String(localized: "Все"), active: collection == nil) }.buttonStyle(.plain)
                            ForEach(collections, id: \.self) { c in
                                Button { collection = collection == c ? nil : c } label: { Chip(title: c, symbol: "folder.fill", active: collection == c, tint: Palette.coral) }.buttonStyle(.plain)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                if !d.wishes.filter(\.bought).isEmpty {
                    Segments(selection: $shelf.animation(.snappy), items: [(0, String(localized: "Хочу · \(open.count)")), (1, String(localized: "Есть · \(bought.count)"))])
                }
                if shelf == 0, !open.isEmpty {
                    let total = open.reduce(0) { $0 + d.convert($1.price, from: $1.currency, to: d.base) }
                    HStack {
                        Text(String(localized: "Всего хочется")).foregroundStyle(Palette.muted)
                        Spacer()
                        Text(Money.short(total, d.base)).font(.system(.headline, design: .rounded)).moneyPrivacy(store.hide)
                    }
                    .card(tint: Color(hex: 0xF472B6))
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(open) { w in Button { editing = w } label: { WishCard(wish: w) }.buttonStyle(.plain) }
                    }
                }
                if shelf == 1, !bought.isEmpty {
                    let have = bought.filter { $0.soldAt == nil }
                    let sold = bought.filter { $0.soldAt != nil }
                    let spentHave = have.reduce(0) { $0 + d.convert($1.price, from: $1.currency, to: d.base) }
                    HStack {
                        Text(String(localized: "Вещей у вас: \(have.count)")).foregroundStyle(Palette.muted)
                        Spacer()
                        Text(Money.short(spentHave, d.base)).font(.system(.headline, design: .rounded)).moneyPrivacy(store.hide)
                    }
                    .card(tint: Palette.income)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(sorted(have, d)) { w in Button { editing = w } label: { WishCard(wish: w) }.buttonStyle(.plain) }
                    }
                    if !sold.isEmpty {
                        Text(String(localized: "Продано")).font(.headline).padding(.top, DS.s6)
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                            ForEach(sold) { w in Button { editing = w } label: { WishCard(wish: w).opacity(0.6) }.buttonStyle(.plain) }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s32)
        }
        .backdrop(Palette.magenta)
        .navigationTitle(String(localized: "Хотелки"))
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, prompt: String(localized: "Поиск хотелок"))
        .toolbar {
            ToolbarItem(placement: .primaryAction) { Button { adding = true } label: { Image(systemName: "plus").accessibilityLabel(Text("Добавить")) } }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker(String(localized: "Сортировка"), selection: $sort) { ForEach(WishSort.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) } }
                } label: { Image(systemName: "arrow.up.arrow.down").accessibilityLabel(Text("Сортировка")) }
            }
            ToolbarItem(placement: .topBarLeading) {
                if !open.isEmpty {
                    Button { sharing = WishShare.items(open, title: collection ?? String(localized: "Мои хотелки"), data: d) } label: {
                        Image(systemName: "square.and.arrow.up").accessibilityLabel(Text(String(localized: "Поделиться списком")))
                    }
                }
            }
        }
        .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) { ShareSheet(items: sharing ?? []) }
        .sheet(isPresented: $adding) { LimitGate(kind: .wishes, count: store.data.wishes.count, isNew: true) { WishEditor(wish: nil).environment(store) } }
        .sheet(item: $editing) { w in WishEditor(wish: w).environment(store) }
    }
}

struct WishCard: View {
    @Environment(SpendStore.self) private var store
    let wish: Wish

    var body: some View {
        let d = store.data
        VStack(alignment: .leading, spacing: DS.s8) {
            ZStack {
                // Свет под предметом гаснет внутри плитки: без резкой границы ни в светлой, ни в тёмной теме.
                RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                    .fill(Palette.ink.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous)
                        .fill(RadialGradient(colors: [Palette.coral.opacity(0.28), .clear], center: .center, startRadius: 4, endRadius: 80)))
                if let img = WishImages.image(wish.image) {
                    Image(uiImage: img).resizable().scaledToFit().padding(DS.s10)
                        .rotationEffect(.degrees(WishImages.tilt(wish.id)))
                        .shadow(color: .black.opacity(0.28), radius: 10, y: 6)
                } else if let h = d.workHours(wish.price, wish.currency) {
                    // Без фото главная цифра — сколько работы стоит желание.
                    VStack(spacing: DS.s4) {
                        Image(systemName: "hourglass").font(.title3.weight(.semibold)).foregroundStyle(Palette.coral)
                        Text(h).font(.system(.headline, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
                            .foregroundStyle(Palette.ink).padding(.horizontal, DS.s8)
                    }
                } else {
                    Image(systemName: "gift.fill").font(.system(.largeTitle)).foregroundStyle(Palette.coral)
                        .symbolEffect(.bounce, value: wish.id)
                }
            }
            .frame(height: DS.chartS)
            Text(wish.name).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(Money.format(wish.price, wish.currency)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
            if wish.soldAt != nil {
                Text(wish.soldPrice.map { String(localized: "Продано за \(Money.format($0, wish.currency))") } ?? String(localized: "Продано"))
                    .font(.caption.weight(.semibold)).foregroundStyle(Palette.income).lineLimit(1).minimumScaleFactor(0.8)
                    .padding(.horizontal, DS.s8).padding(.vertical, DS.s2)
                    .background(Capsule().fill(Palette.income.opacity(0.14))).moneyPrivacy(store.hide)
            } else if wish.bought, let at = wish.boughtAt {
                Text(String(localized: "Есть с \(DayFormat.dayMonth(at))")).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            } else if WishImages.image(wish.image) != nil, let h = d.workHours(wish.price, wish.currency) {
                Text(h).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                    .padding(.horizontal, DS.s8).padding(.vertical, DS.s2)
                    .background(Capsule().fill(Palette.ink.opacity(0.08)))
            }
        }
        .padding(DS.s10)
        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
    }
}

struct WishEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let wish: Wish?

    @State private var name = ""
    @State private var price: Double?
    @State private var currency = ""
    @State private var link = ""
    @State private var image: String?
    @State private var pick: PhotosPickerItem?
    @State private var added: UIImage?
    @State private var working = false
    @State private var collection = ""
    @State private var fetching = false
    @State private var shop = ""
    @State private var hasDate = false
    @State private var askSold = false
    @State private var soldText = ""
    @State private var targetDate = Cal.current.date(byAdding: .month, value: 3, to: Date()) ?? Date()

    var body: some View {
        let d = store.data
        let collections = d.wishes.compactMap(\.collection).filter { !$0.isEmpty }.uniqued()
        NavigationStack {
            SpendForm {
                EditorHeader(symbol: "gift.fill", color: Palette.magenta, title: name, amount: price, currency: currency.isEmpty ? store.data.base : currency)
                Section {
                    PhotosPicker(selection: $pick, matching: .images) {
                        // Без фото — одна строка; с фото — аккуратное превью, а не пустой блок на полэкрана.
                        if working {
                            HStack { ProgressView(); Text(String(localized: "Вырезаю фон…")).foregroundStyle(Palette.muted) }
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        } else if let img = WishImages.image(image) {
                            HStack(spacing: DS.s14) {
                                Image(uiImage: img).resizable().scaledToFit()
                                    .frame(width: 76, height: 76)
                                    .background(RoundedRectangle(cornerRadius: DS.rL, style: .continuous).fill(Palette.ink.opacity(0.05)))
                                ThinLabel(String(localized: "Изменить фото"), "photo").foregroundStyle(Palette.control)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        } else {
                            ThinLabel(String(localized: "Добавить фото"), "photo.badge.plus").foregroundStyle(Palette.control)
                                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(.plain)
                }
                Section {
                    IconField(symbol: "gift.fill") { TextField(String(localized: "Что хочется"), text: $name) }
                    IconField(symbol: "banknote.fill") {
                        // Валюта одна — в выборе справа; знак в самом поле не дублируем.
                        AmountField(placeholder: String(localized: "Цена"), value: $price, currency: currency, showsSymbol: false)
                        Picker("", selection: $currency) {
                            CurrencyPickerItems(current: currency, data: d)
                        }
                        .labelsHidden().fixedSize()
                    }
                    IconField(symbol: "link") { TextField(String(localized: "Ссылка"), text: $link).keyboardType(.URL).textInputAutocapitalization(.never) }
                    if let u = URL(string: link.trimmingCharacters(in: .whitespaces)), u.scheme?.hasPrefix("http") == true {
                        Button { fetchLink(u) } label: {
                            HStack {
                                ThinLabel(String(localized: "Подтянуть название и фото"), "link.badge.plus")
                                if fetching { Spacer(); ProgressView() }
                            }
                        }
                        .disabled(fetching)
                    }
                    IconField(symbol: "storefront.fill") { TextField(String(localized: "Магазин"), text: $shop) }
                } footer: {
                    if let p = price, let h = d.workHours(p, currency) { Text(h) }
                }
                Section {
                    IconField(symbol: "folder.fill") { TextField(String(localized: "Подборка, например Дом"), text: $collection) }
                    if !collections.isEmpty {
                        ScrollView(.horizontal) {
                            HStack { ForEach(collections, id: \.self) { c in Button { collection = c } label: { Chip(title: c, active: collection == c) }.buttonStyle(.plain) } }
                        }
                        .scrollIndicators(.hidden)
                    }
                    IconField(symbol: "calendar") { Toggle(String(localized: "Хочу к дате"), isOn: $hasDate.animation()) }
                    if hasDate { IconField(symbol: "flag.fill") { DatePicker(String(localized: "Когда"), selection: $targetDate, in: Date()..., displayedComponents: .date) } }
                } footer: {
                    if hasDate, let p = price {
                        let months = max(1, Cal.current.dateComponents([.month], from: Date(), to: targetDate).month ?? 1)
                        Text(String(localized: "Откладывайте по \(Money.format(p / Double(months), currency)) в месяц."))
                    }
                }
                if let wish {
                    Section {
                        if !wish.bought {
                            Button {
                                store.change { dd in
                                    if let i = dd.wishes.firstIndex(where: { $0.id == wish.id }) { dd.wishes[i].bought = true; dd.wishes[i].boughtAt = Date() }
                                    dd.add(Txn(kind: .expense, amount: wish.price, currency: wish.currency, accountID: dd.defaultAccount?.id,
                                               categoryID: dd.matchCategory(wish.name)?.id, note: wish.name, merchant: wish.store ?? "", source: .manual))
                                }
                                store.show(String(localized: "Покупка записана"), symbol: "bag.fill")
                                dismiss()
                            } label: {
                                ThinLabel(String(localized: "Купить сейчас"), "bag.fill")
                                    .font(.body.weight(.semibold)).foregroundStyle(Palette.magenta)
                            }
                        }
                        if !wish.bought, !d.goals.contains(where: { $0.name == wish.name }) {
                            Button {
                                store.change { dd in
                                    dd.goals.append(Goal(name: wish.name, symbol: "gift.fill", target: wish.price, currency: wish.currency, deadline: wish.targetDate))
                                }
                                store.show(String(localized: "Цель создана"), symbol: "target")
                                dismiss()
                            } label: { ThinLabel(String(localized: "Копить на это"), "target").foregroundStyle(Palette.ink) }
                        }
                        Button {
                            store.change { dd in
                                guard let i = dd.wishes.firstIndex(where: { $0.id == wish.id }) else { return }
                                dd.wishes[i].bought.toggle()
                                dd.wishes[i].boughtAt = dd.wishes[i].bought ? Date() : nil
                                if !dd.wishes[i].bought { dd.wishes[i].soldAt = nil; dd.wishes[i].soldPrice = nil }
                            }
                            dismiss()
                        } label: {
                            Label(wish.bought ? String(localized: "Вернуть в хотелки") : String(localized: "Куплено — в «Есть»"),
                                  systemImage: wish.bought ? "arrow.uturn.backward.circle" : "checkmark.circle.fill").foregroundStyle(Palette.ink)
                        }
                        if wish.bought {
                            if wish.soldAt == nil {
                                Button { soldText = ""; askSold = true } label: { ThinLabel(String(localized: "Продал"), "tag").foregroundStyle(Palette.ink) }
                            } else {
                                Button {
                                    store.change { dd in if let i = dd.wishes.firstIndex(where: { $0.id == wish.id }) { dd.wishes[i].soldAt = nil; dd.wishes[i].soldPrice = nil } }
                                    dismiss()
                                } label: { ThinLabel(String(localized: "Снова у меня"), "arrow.uturn.backward").foregroundStyle(Palette.ink) }
                            }
                        }
                        if let u = URL(string: wish.link), !wish.link.isEmpty {
                            Link(destination: u) { ThinLabel(String(localized: "Открыть ссылку"), "safari").foregroundStyle(Palette.ink) }
                        }
                    }
                    Section {
                        Button(role: .destructive) {
                            store.change { $0.wishes.removeAll { $0.id == wish.id } }
                            dismiss()
                        } label: { ThinLabel(String(localized: "Удалить"), "trash").foregroundStyle(Palette.coral) }
                    }
                }
            }
            .navigationTitle(wish == nil ? String(localized: "Новая хотелка") : String(localized: "Хотелка"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || (price ?? 0) <= 0)
                }
            }
            .onAppear {
                name = wish?.name ?? ""; price = wish?.price; currency = wish?.currency ?? d.base
                link = wish?.link ?? ""; image = wish?.image
                collection = wish?.collection ?? ""; shop = wish?.store ?? ""
                if let t = wish?.targetDate { hasDate = true; targetDate = t }
            }
            .overlay {
                if let added {
                    WishAddedView(image: added, name: name, price: Money.format(price ?? 0, currency)) { dismiss() }
                        .transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: added != nil)
            .alert(String(localized: "За сколько продали?"), isPresented: $askSold) {
                TextField(String(localized: "Сумма"), text: $soldText).keyboardType(.decimalPad)
                Button(String(localized: "Отмена"), role: .cancel) {}
                Button(String(localized: "Готово")) {
                    guard let wish else { return }
                    let v = Double(soldText.replacingOccurrences(of: ",", with: ".").filter { "0123456789.".contains($0) })
                    store.change { dd in
                        guard let i = dd.wishes.firstIndex(where: { $0.id == wish.id }) else { return }
                        dd.wishes[i].soldAt = Date(); dd.wishes[i].soldPrice = v
                        if let v, v > 0 {
                            dd.add(Txn(kind: .income, amount: v, currency: wish.currency, accountID: dd.defaultAccount?.id,
                                       categoryID: nil, note: String(localized: "Продажа: \(wish.name)"), merchant: "", source: .manual))
                        }
                    }
                    store.show(String(localized: "Отмечено как продано"), symbol: "tag.fill")
                    dismiss()
                }
            } message: { Text(String(localized: "Сумма запишется доходом, а вещь останется в истории.")) }
            .onChange(of: pick) { _, item in
                guard let item else { return }
                working = true
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let ui = UIImage(data: data) {
                        let sticker = await WishImages.sticker(ui)
                        image = WishImages.save(sticker)
                    }
                    working = false
                }
            }
        }
    }

    /// Название, магазин и картинка со страницы товара.
    private func fetchLink(_ url: URL) {
        fetching = true
        if shop.isEmpty, let host = url.host { shop = host.replacingOccurrences(of: "www.", with: "") }
        LPMetadataProvider().startFetchingMetadata(for: url) { meta, _ in
            let title = meta?.title
            let provider = meta?.imageProvider
            DispatchQueue.main.async {
                if let title, name.isEmpty { name = String(title.prefix(80)) }
                guard let provider, provider.canLoadObject(ofClass: UIImage.self) else { fetching = false; return }
                provider.loadObject(ofClass: UIImage.self) { obj, _ in
                    let img = obj as? UIImage
                    DispatchQueue.main.async {
                        guard let img, image == nil else { fetching = false; return }
                        // Картинка со страницы товара тоже становится наклейкой.
                        Task {
                            let sticker = await WishImages.sticker(img)
                            if image == nil { image = WishImages.save(sticker) }
                            fetching = false
                        }
                    }
                }
            }
        }
    }

    private func save() {
        guard let p = price else { return }
        store.change { d in
            if let wish, let i = d.wishes.firstIndex(where: { $0.id == wish.id }) {
                d.wishes[i].name = name; d.wishes[i].price = p; d.wishes[i].currency = currency
                d.wishes[i].link = link; d.wishes[i].image = image
                d.wishes[i].collection = collection.isEmpty ? nil : collection
                d.wishes[i].store = shop.isEmpty ? nil : shop
                d.wishes[i].targetDate = hasDate ? targetDate : nil
            } else {
                var w = Wish(name: name, price: p, currency: currency, image: image, link: link)
                w.collection = collection.isEmpty ? nil : collection
                w.store = shop.isEmpty ? nil : shop
                w.targetDate = hasDate ? targetDate : nil
                d.wishes.append(w)
            }
        }
        // Новая хотелка с наклейкой — короткий праздник: наклейка «прилипает» на экран.
        if wish == nil, let img = WishImages.image(image) { added = img } else { dismiss() }
    }
}

// MARK: - Мерцание и печатающаяся подсказка

struct Shimmer: ViewModifier {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay {
                if active && !reduceMotion {
                    GeometryReader { g in
                        LinearGradient(colors: [.clear, .white.opacity(0.18), .clear], startPoint: .leading, endPoint: .trailing)
                            .frame(width: g.size.width * 0.6)
                            .offset(x: phase * g.size.width * 1.6)
                    }
                    .mask(content)
                    .allowsHitTesting(false)
                    .onAppear {
                        phase = -1
                        withAnimation(.linear(duration: 1.2).repeatForever(autoreverses: false)) { phase = 1 }
                    }
                }
            }
    }
}

extension View {
    func shimmer(_ active: Bool = true) -> some View { modifier(Shimmer(active: active)) }
}

/// Заготовка строки, пока фраза разбирается.
struct SkeletonRow: View {
    var body: some View {
        HStack(spacing: DS.s12) {
            Circle().fill(Palette.ink.opacity(0.08)).frame(width: DS.iconML, height: DS.iconML)
            VStack(alignment: .leading, spacing: DS.s6) {
                Capsule().fill(Palette.ink.opacity(0.08)).frame(width: 120, height: 12)
                Capsule().fill(Palette.ink.opacity(0.06)).frame(width: 70, height: 10)
            }
            Spacer()
            Capsule().fill(Palette.ink.opacity(0.08)).frame(width: 64, height: 14)
        }
        .shimmer()
        .accessibilityLabel(String(localized: "Разбираю фразу"))
    }
}

/// Подсказка, которая сама «печатается» и стирается, перебирая примеры.
struct TypingPlaceholder: View {
    let phrases: [String]
    @State private var shown = ""
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(shown.isEmpty ? " " : shown)
            .lineLimit(1)
            .task {
                guard !phrases.isEmpty else { return }
                if reduceMotion { shown = phrases[0]; return }
                var i = 0
                while !Task.isCancelled {
                    let p = phrases[i % phrases.count]
                    for n in 1...p.count {
                        shown = String(p.prefix(n))
                        try? await Task.sleep(for: .milliseconds(55))
                        if Task.isCancelled { return }
                    }
                    try? await Task.sleep(for: .milliseconds(1600))
                    while !shown.isEmpty && !Task.isCancelled {
                        shown.removeLast()
                        try? await Task.sleep(for: .milliseconds(25))
                    }
                    try? await Task.sleep(for: .milliseconds(300))
                    i += 1
                }
            }
    }
}

// MARK: - Лимиты бесплатной версии

enum FreeLimits {
    static let storeReadyKey = "storeReady"

    enum Kind { case accounts, goals, trackers, recurring, templates, wishes }

    static func limit(_ k: Kind) -> Int {
        switch k {
        case .accounts: return 3
        case .goals: return 2
        case .trackers: return 1
        case .recurring: return 5
        case .templates: return 5
        case .wishes: return 10
        }
    }

    /// Пока продуктов нет в App Store (или у пользователя Pro) — ничего не ограничиваем.
    static var enforced: Bool {
        UserDefaults.standard.bool(forKey: storeReadyKey) && !UserDefaults.standard.bool(forKey: "isPro")
    }

    static func blocks(_ k: Kind, count: Int) -> Bool { enforced && count >= limit(k) }

    static func reason(_ k: Kind) -> String {
        let n = limit(k)
        switch k {
        case .accounts: return String(localized: "В бесплатной версии — до \(n) счетов")
        case .goals: return String(localized: "В бесплатной версии — до \(n) целей")
        case .trackers: return String(localized: "В бесплатной версии — \(n) трекер привычки")
        case .recurring: return String(localized: "В бесплатной версии — до \(n) регулярных платежей")
        case .templates: return String(localized: "В бесплатной версии — до \(n) шаблонов")
        case .wishes: return String(localized: "В бесплатной версии — до \(n) хотелок")
        }
    }
}

/// Редактор новой записи — или экран Pro, если упёрлись в лимит.
struct LimitGate<Content: View>: View {
    let kind: FreeLimits.Kind
    let count: Int
    let isNew: Bool
    @ViewBuilder var content: Content

    var body: some View {
        if isNew && FreeLimits.blocks(kind, count: count) { ProView(reason: FreeLimits.reason(kind)) } else { content }
    }
}

struct PrivacyView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    private var items: [(String, Color, String, String)] {
        [("lock.shield.fill", Palette.income, String(localized: "Данные на вашем устройстве"), String(localized: "Траты, счета и настройки хранятся на iPhone. У Embera нет своих серверов и нет аккаунта.")),
         ("icloud.fill", Palette.blue, String(localized: "iCloud — только ваш"), String(localized: "Копии, синхронизация и семья работают через ваш iCloud. Мы их не видим.")),
         ("cpu.fill", Palette.violet, String(localized: "Распознавание на iPhone"), String(localized: "Голос, чеки и фразы разбираются на устройстве, без отправки в интернет.")),
         ("network", Palette.cyan, String(localized: "Что уходит в интернет"), String(localized: "Только запрос курсов валют (без ваших данных) и картинка товара по ссылке из хотелки.")),
         ("hand.raised.fill", Palette.coral, String(localized: "Без рекламы и трекинга"), String(localized: "Никакой аналитики, рекламных идентификаторов и продажи данных."))]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: DS.s16) {
                // Герой: щит со светом и короткое обещание.
                VStack(spacing: DS.s12) {
                    ZStack {
                        Circle().fill(RadialGradient(colors: [Palette.income.opacity(0.35), .clear], center: .center, startRadius: 6, endRadius: 90))
                            .frame(width: 180, height: 180)
                            .scaleEffect(glow ? 1.06 : 0.94)
                        Image(systemName: "lock.shield.fill")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 92, height: 92)
                            .background(Squircle().fill(LinearGradient(colors: [Palette.income.mix(with: .white, by: 0.15), Palette.income.mix(with: .black, by: 0.25)], startPoint: .top, endPoint: .bottom)))
                            .overlay(Squircle().stroke(.white.opacity(0.3), lineWidth: 1))
                            .shadow(color: Palette.income.opacity(0.5), radius: 18, y: 8)
                            .symbolEffect(.bounce, value: glow)
                    }
                    .frame(height: 150)
                    Text(String(localized: "Ваши деньги — только ваши"))
                        .font(.system(.title2, design: .rounded, weight: .bold)).multilineTextAlignment(.center)
                    Text(String(localized: "Embera работает без аккаунта и своих серверов. Вот что это значит."))
                        .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, DS.s4)

                HStack(spacing: DS.s10) {
                    stat("0", String(localized: "серверов"), Palette.income)
                    stat("0", String(localized: "трекеров"), Palette.coral)
                    stat("100%", String(localized: "на устройстве"), Palette.blue)
                }

                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { i, item in
                        if i > 0 { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 58) }
                        HStack(alignment: .top, spacing: DS.s14) {
                            CategoryIcon(symbol: item.0, color: item.1, size: 42)
                            VStack(alignment: .leading, spacing: DS.s4) {
                                Text(item.2).font(.headline)
                                Text(item.3).font(.subheadline).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, DS.s14)
                    }
                }
                .card(padding: 16, radius: 26)
            }
            .padding(DS.s16)
        }
        .backdrop(Palette.income)
        .navigationTitle(String(localized: "Конфиденциальность"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 2.4).repeatCount(3, autoreverses: true)) { glow = true }
        }
    }

    private func stat(_ value: String, _ title: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: value).font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(tint)
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(tint.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(tint.opacity(0.2)))
    }
}
