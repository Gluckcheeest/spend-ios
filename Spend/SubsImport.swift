import SwiftUI
import PhotosUI
import Vision
import UniformTypeIdentifiers

// MARK: - Импорт подписок

enum SubImportSource: String, CaseIterable, Identifiable {
    case appStore, file, sheets, notion
    var id: String { rawValue }

    var title: String {
        switch self {
        case .appStore: return String(localized: "Скриншот App Store")
        case .file: return String(localized: "Из файла")
        case .sheets: return String(localized: "Google Таблица")
        case .notion: return String(localized: "Из Notion")
        }
    }

    var symbol: String {
        switch self {
        case .appStore: return "camera.viewfinder"
        case .file: return "doc.text"
        case .sheets: return "tablecells"
        case .notion: return "square.stack.3d.up"
        }
    }

    var tint: UInt32 {
        switch self {
        case .appStore: return 0x0A84FF
        case .file: return 0x60A5FA
        case .sheets: return 0x34A853
        case .notion: return 0x52525B
        }
    }

    var headline: String {
        switch self {
        case .appStore: return String(localized: "Подписки App Store")
        case .file: return String(localized: "Подготовьте файл")
        case .sheets: return String(localized: "Подготовьте Google Таблицу")
        case .notion: return String(localized: "Подготовьте таблицу Notion")
        }
    }

    /// Короткие шаги вместо абзаца.
    var steps: [String] {
        switch self {
        case .appStore: return [String(localized: "Откройте Настройки → ваше имя → Подписки"), String(localized: "Сделайте скриншот списка подписок"), String(localized: "Выберите его здесь — сервисы и цены распознаются сами")]
        case .file: return [String(localized: "Подойдёт Excel, Word, ODT, ODS, RTF, PDF, CSV или TXT"), String(localized: "Нужны название сервиса и сумма"), String(localized: "Дата, валюта и период — если есть")]
        case .sheets: return [String(localized: "Откройте доступ «Все, у кого есть ссылка»"), String(localized: "Скопируйте ссылку на таблицу"), String(localized: "Столбцы: название и сумма; дата, валюта и период — по желанию")]
        case .notion: return [String(localized: "Share → Publish → Publish to web"), String(localized: "Скопируйте ссылку на базу"), String(localized: "Закрытую базу выгрузите: ⋯ → Export → CSV")]
        }
    }

    var hint: String {
        switch self {
        case .appStore: return String(localized: "Откройте Настройки → ваше имя → Подписки и сделайте скриншот. Embera распознает сервисы и цены прямо на телефоне — картинка никуда не отправляется.")
        case .file: return String(localized: "Excel, Word, ODT, ODS, RTF, PDF, CSV или TXT. Embera найдёт таблицу: название сервиса и сумму, а если есть — дату, валюту и период.")
        case .sheets: return String(localized: "Откройте доступ «Все, у кого есть ссылка» и скопируйте ссылку на таблицу. Нужны столбцы: название и сумма; дата, валюта и период — по желанию.")
        case .notion: return String(localized: "Опубликуйте базу: Share → Publish → Publish to web, и вставьте ссылку. Закрытую базу можно выгрузить (⋯ → Export → CSV) или скопировать строки.")
        }
    }
}

/// Строка, распознанная из любого источника.
struct ImportedSub: Identifiable, Hashable {
    var id = UUID()
    var name: String
    var amount: Double
    var currency: String?
    var interval: RepeatInterval = .monthly
    var date: Date?
    var include = true
    var service: ServiceInfo? { ServiceCatalog.match(name) }
}

enum SubImportParser {
    /// Таблица из CSV/TSV/вставки: ищет столбцы по заголовкам, а без них — по смыслу ячеек.
    static func table(_ text: String) -> [ImportedSub] {
        let lines = text.replacingOccurrences(of: "\r", with: "").split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return [] }
        let sep: Character = lines[0].contains("\t") ? "\t" : (lines[0].filter { $0 == ";" }.count > lines[0].filter { $0 == "," }.count ? ";" : ",")
        let rows = lines.prefix(201).map { split($0, sep) }
        let head = rows[0].map { $0.lowercased() }
        func col(_ keys: [String]) -> Int? { head.firstIndex { h in keys.contains { h.contains($0) } } }
        let nameC = col(["name", "service", "назв", "сервис", "подпис", "subscription", "назва", "nume", "nom"])
        let amountC = col(["amount", "price", "cost", "сум", "цен", "стоим", "preț", "pret", "suma", "prix", "montant", "importe", "precio"])
        let dateC = col(["date", "дат", "next", "billing", "списан", "data", "fecha"])
        let curC = col(["currency", "валют", "moned", "monnaie", "divisa"])
        let perC = col(["period", "cycle", "interval", "период", "цикл", "frequency", "частот"])
        let hasHeader = nameC != nil || amountC != nil
        var out: [ImportedSub] = []
        for r in rows.dropFirst(hasHeader ? 1 : 0) {
            var name: String?
            var amount: Double?
            var currency: String?
            var date: Date?
            if hasHeader {
                if let c = nameC, c < r.count { name = r[c] }
                if let c = amountC, c < r.count { (amount, currency) = money(r[c]) }
                if let c = dateC, c < r.count { date = parseDate(r[c]) }
                if let c = curC, c < r.count, let cur = currencyCode(r[c]) { currency = cur }
            }
            // Без заголовков (или если столбец не нашёлся) — по содержимому ячеек.
            for cell in r {
                if amount == nil, let m = money(cell).0, cell.rangeOfCharacter(from: .letters) == nil || currencyCode(cell) != nil { amount = m; currency = currency ?? money(cell).1; continue }
                if date == nil, let d = parseDate(cell) { date = d; continue }
                if name == nil, cell.rangeOfCharacter(from: .letters) != nil, currencyCode(cell) == nil { name = cell }
            }
            guard let n = name?.trimmingCharacters(in: .whitespaces), !n.isEmpty, let a = amount, a > 0 else { continue }
            var item = ImportedSub(name: ServiceCatalog.match(n)?.name ?? n, amount: a, currency: currency, date: date)
            let periodText = (perC.flatMap { $0 < r.count ? r[$0] : nil } ?? r.joined(separator: " ")).lowercased()
            item.interval = interval(periodText)
            out.append(item)
        }
        return out
    }

    /// Строки текста со скриншота: название сервиса и цена рядом.
    static func screenshot(_ lines: [String]) -> [ImportedSub] {
        var out: [ImportedSub] = []
        var lastName: String?
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let (m, cur) = money(line)
            if let m, m > 0, line.rangeOfCharacter(from: .decimalDigits) != nil, cur != nil || line.contains(",") || line.contains(".") {
                if let n = lastName ?? ServiceCatalog.match(line)?.name, !out.contains(where: { $0.name == n }) {
                    out.append(ImportedSub(name: n, amount: m, currency: cur, interval: interval(line.lowercased())))
                    lastName = nil
                }
                continue
            }
            if let s = ServiceCatalog.match(line) { lastName = s.name }
            else if line.count >= 3, line.count <= 40, line.first?.isUppercase == true, !line.contains(":") { lastName = line }
        }
        return out
    }

    static func interval(_ t: String) -> RepeatInterval {
        if ["year", "annual", "год", "рік", "an", "año", "anual", "jahr", "жыл"].contains(where: { t.contains($0) }) { return .yearly }
        if ["week", "недел", "тижд", "săpt", "semana", "semaine", "апта"].contains(where: { t.contains($0) }) { return .weekly }
        if ["quarter", "квартал", "trimest"].contains(where: { t.contains($0) }) { return .quarterly }
        return .monthly
    }

    static func currencyCode(_ t: String) -> String? {
        let s = t.uppercased()
        let symbols: [(String, String)] = [("€", "EUR"), ("$", "USD"), ("£", "GBP"), ("₴", "UAH"), ("₽", "RUB"), ("₸", "KZT"), ("¥", "JPY"), ("LEI", "RON"), ("ГРН", "UAH"), ("ZŁ", "PLN")]
        for (sym, code) in symbols where s.contains(sym) { return code }
        for code in Currencies.all where s.range(of: "\\b\(code)\\b", options: .regularExpression) != nil { return code }
        return nil
    }

    /// Сумма из «9,99 €», «$12.50», «1 299,00 грн».
    static func money(_ t: String) -> (Double?, String?) {
        let cur = currencyCode(t)
        guard let r = t.range(of: "[0-9][0-9 \u{00A0}.,]*", options: .regularExpression) else { return (nil, cur) }
        var num = String(t[r]).replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "\u{00A0}", with: "")
        if num.hasSuffix(",") || num.hasSuffix(".") { num.removeLast() }
        return (AmountParser.parse(num), cur)
    }

    static func parseDate(_ t: String) -> Date? {
        let s = t.trimmingCharacters(in: .whitespaces)
        guard s.count >= 6, s.rangeOfCharacter(from: .decimalDigits) != nil, s.range(of: "[./-]", options: .regularExpression) != nil else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for p in ["yyyy-MM-dd", "dd.MM.yyyy", "dd/MM/yyyy", "MM/dd/yyyy", "d.M.yyyy", "dd.MM.yy", "yyyy/MM/dd"] {
            f.dateFormat = p
            if let d = f.date(from: s) { return d }
        }
        return nil
    }

    private static func split(_ line: String, _ sep: Character) -> [String] {
        var out: [String] = []
        var cur = ""
        var quoted = false
        for ch in line {
            if ch == "\"" { quoted.toggle(); continue }
            if ch == sep && !quoted { out.append(cur.trimmingCharacters(in: .whitespaces)); cur = "" } else { cur.append(ch) }
        }
        out.append(cur.trimmingCharacters(in: .whitespaces))
        return out
    }

    /// Ссылка на Google Таблицу → ссылка на CSV-выгрузку.
    static func sheetsCSV(_ link: String) -> URL? {
        guard let r = link.range(of: "/spreadsheets/d/([a-zA-Z0-9-_]+)", options: .regularExpression) else { return nil }
        let id = link[r].replacingOccurrences(of: "/spreadsheets/d/", with: "")
        var gid = "0"
        if let g = link.range(of: "gid=([0-9]+)", options: .regularExpression) { gid = String(link[g].dropFirst(4)) }
        return URL(string: "https://docs.google.com/spreadsheets/d/\(id)/export?format=csv&gid=\(gid)")
    }
}

// MARK: - Экран импорта

struct SubImportFlow: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let source: SubImportSource
    var onDone: () -> Void
    @State private var photo: PhotosPickerItem?
    @State private var pickingFile = false
    @State private var link = ""
    @State private var found: [ImportedSub]?
    @State private var busy = false
    @State private var error: String?
    @State private var fit: CGFloat = 460

    var body: some View {
        NavigationStack {
            Group {
                if let found { review(found) } else { intro }
            }
            .backdrop(Color(hex: source.tint))
            .navigationTitle(source.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) }
                }
            }
            .fileImporter(isPresented: $pickingFile, allowedContentTypes: SubDocReader.types) { result in
                guard case .success(let url) = result else { return }
                busy = true
                Task {
                    let text: String? = await Task.detached(priority: .userInitiated) {
                        let ok = url.startAccessingSecurityScopedResource()
                        defer { if ok { url.stopAccessingSecurityScopedResource() } }
                        return SubDocReader.read(url)
                    }.value
                    busy = false
                    guard let text else { error = String(localized: "Не удалось прочитать файл. Сохраните его как CSV или вставьте таблицу из буфера."); return }
                    show(SubImportParser.table(text))
                }
            }
            .onChange(of: photo) { _, p in
                guard let p else { return }
                busy = true
                Task {
                    let data = try? await p.loadTransferable(type: Data.self)
                    let lines = await recognize(data)
                    await MainActor.run { busy = false; show(SubImportParser.screenshot(lines)) }
                }
            }
            .task {
                #if DEBUG
                if DebugFlags.args.contains("-subs-review") {
                    show(SubImportParser.table("Service,Price,Next billing,Currency\nNetflix,13.99,2026-12-05,EUR\nSpotify Premium,10.99,2026-12-12,EUR\nNotion,10,2026-12-20,USD\nMy gym,35,2026-12-01,EUR"))
                }
                #endif
            }
        }
        // Вступление — лист по высоте содержимого, разбор найденного — на весь экран.
        .presentationDetents(found == nil ? [.height(fit)] : [.large])
    }

    private var intro: some View {
        ScrollView {
            VStack(spacing: DS.s16) {
                HStack(spacing: DS.s14) {
                    Image(systemName: source.symbol).font(.system(size: 28, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Squircle().fill(LinearGradient(colors: [Color(hex: source.tint).mix(with: .white, by: 0.2), Color(hex: source.tint)], startPoint: .top, endPoint: .bottom)))
                        .shadow(color: Color(hex: source.tint).opacity(0.4), radius: 12, y: 5)
                    VStack(alignment: .leading, spacing: DS.s2) {
                        Text(source.headline).font(.system(.title3, design: .rounded).weight(.bold)).fixedSize(horizontal: false, vertical: true)
                        Label(String(localized: "Данные не покидают телефон"), systemImage: "lock.fill")
                            .font(.caption.weight(.semibold)).foregroundStyle(Palette.income)
                    }
                    Spacer(minLength: 0)
                }
                // Шаги — нумерованным списком, а не сплошным абзацем.
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(source.steps.enumerated()), id: \.offset) { i, step in
                        if i > 0 { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 44) }
                        HStack(alignment: .firstTextBaseline, spacing: DS.s12) {
                            Text(verbatim: "\(i + 1)").font(.system(.subheadline, design: .rounded).weight(.bold))
                                .foregroundStyle(Color(hex: source.tint).mix(with: .white, by: 0.25))
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color(hex: source.tint).opacity(0.18)))
                                .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }
                            Text(step).font(.subheadline).foregroundStyle(Palette.ink).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, DS.s10)
                    }
                }
                .padding(.horizontal, DS.s14).padding(.vertical, DS.s4)
                .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.surface))
                // Ошибка — компактной плашкой прямо над действием: видно, что исправить, и кнопка рядом.
                if let error {
                    HStack(alignment: .top, spacing: DS.s10) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Palette.coral)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(localized: "Не получилось")).font(.subheadline.weight(.semibold))
                            Text(error).font(.caption).foregroundStyle(Palette.muted).fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 0)
                        Button { withAnimation(.snappy) { self.error = nil } } label: {
                            Image(systemName: "xmark").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
                                .frame(width: 28, height: 28).background(Circle().fill(Palette.ink.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(String(localized: "Закрыть"))
                    }
                    .padding(DS.s12)
                    .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(Palette.coral.opacity(0.12)))
                    .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(Palette.coral.opacity(0.25)))
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
                if busy { ProgressView().padding(.vertical, DS.s4) }
                switch source {
                case .appStore:
                    PhotosPicker(selection: $photo, matching: .screenshots) { mainLabel(String(localized: "Выбрать скриншот")) }
                case .file:
                    PrimaryButton(title: String(localized: "Выбрать файл")) { pickingFile = true }
                case .sheets:
                    linkField("https://docs.google.com/spreadsheets/…")
                    PrimaryButton(title: link.isEmpty ? String(localized: "Вставить из буфера") : String(localized: "Загрузить таблицу")) {
                        if link.isEmpty { link = UIPasteboard.general.string ?? "" }
                        Task { await loadSheet() }
                    }
                case .notion:
                    linkField("https://www.notion.so/…")
                    PrimaryButton(title: link.isEmpty ? String(localized: "Вставить ссылку") : String(localized: "Загрузить базу")) {
                        if link.isEmpty { link = UIPasteboard.general.string ?? "" }
                        if !link.isEmpty { Task { await loadNotion() } }
                    }
                    HStack(spacing: DS.s10) {
                        secondary(String(localized: "Файл экспорта"), "doc") { pickingFile = true }
                        secondary(String(localized: "Строки из буфера"), "doc.on.clipboard") { show(SubImportParser.table(UIPasteboard.general.string ?? "")) }
                    }
                }
            }
            .padding(.horizontal, DS.s20).padding(.top, DS.s8).padding(.bottom, DS.s20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit = min(max($0 + 70, 300), 720) }
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func linkField(_ placeholder: String) -> some View {
        HStack(spacing: DS.s10) {
            Image(systemName: "link").foregroundStyle(Palette.muted)
            TextField(placeholder, text: $link)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
            if !link.isEmpty {
                Button { link = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Palette.faint) }.buttonStyle(.plain)
            }
        }
        .padding(DS.s14).background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
    }

    private func secondary(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                .lineLimit(1).minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(Palette.ink.opacity(0.07)))
        }
        .buttonStyle(PressStyle())
    }

    private func mainLabel(_ t: String) -> some View {
        Text(t).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onControl)
            .frame(maxWidth: .infinity, minHeight: DS.controlL).background(Capsule().fill(Palette.control))
    }

    private func review(_ items: [ImportedSub]) -> some View {
        let d = store.data
        let chosen = items.filter(\.include)
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s14) {
                    Text(String(localized: "Нашли \(items.count). Снимите отметку с лишнего — цену и дату можно поправить потом.")).foregroundStyle(Palette.muted)
                    VStack(spacing: DS.s14) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { i, s in
                            Button { found?[i].include.toggle() } label: {
                                HStack(spacing: DS.s12) {
                                    Image(systemName: s.include ? "checkmark.circle.fill" : "circle").font(.title3)
                                        .foregroundStyle(s.include ? Palette.income : Palette.faint)
                                    if let svc = s.service { SubIcon(service: svc, size: DS.iconM) }
                                    else { Text(String(s.name.prefix(1))).font(.headline).frame(width: DS.iconM, height: DS.iconM).background(Circle().fill(Palette.ink.opacity(0.1))) }
                                    VStack(alignment: .leading, spacing: DS.s2) {
                                        Text(s.name).foregroundStyle(Palette.ink).lineLimit(1)
                                        Text(s.interval.title + (s.date.map { " · " + DayFormat.dayMonth($0) } ?? "")).font(.caption).foregroundStyle(Palette.muted)
                                    }
                                    Spacer()
                                    Text(Money.format(s.amount, s.currency ?? d.base)).monospacedDigit().foregroundStyle(Palette.ink)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .card(padding: 16, radius: 24)
                }
                .padding(DS.s16)
            }
            PrimaryButton(title: String(localized: "Добавить \(chosen.count)")) { add(chosen) }
                .disabled(chosen.isEmpty)
                .padding(DS.s16)
        }
    }

    private func show(_ items: [ImportedSub]) {
        if items.isEmpty {
            error = String(localized: "Не нашли ни одной подписки. Проверьте, что есть название и сумма.")
            Haptic.warning()
        } else {
            withAnimation(.snappy) { found = items }
        }
    }

    private func loadSheet() async {
        guard let url = SubImportParser.sheetsCSV(link) else { error = String(localized: "Это не похоже на ссылку на Google Таблицу."); return }
        busy = true
        defer { busy = false }
        do {
            let (data, resp) = try await URLSession.shared.data(from: url)
            guard (resp as? HTTPURLResponse)?.statusCode == 200, let text = String(data: data, encoding: .utf8), !text.contains("<html") else {
                error = String(localized: "Таблица закрыта. Откройте доступ «Все, у кого есть ссылка».")
                return
            }
            show(SubImportParser.table(text))
        } catch {
            self.error = String(localized: "Нет связи. Попробуйте ещё раз.")
        }
    }

    private func loadNotion() async {
        busy = true
        defer { busy = false }
        do {
            show(SubImportParser.table(try await NotionPublic.load(link)))
        } catch NotionPublic.Failure.badLink {
            error = String(localized: "Это не похоже на ссылку на страницу Notion.")
        } catch NotionPublic.Failure.closed {
            error = String(localized: "Страница закрыта. В Notion: Share → Publish → Publish to web, и скопируйте ссылку ещё раз.")
        } catch NotionPublic.Failure.noTable {
            error = String(localized: "На странице нет базы данных. Откройте саму базу и скопируйте её ссылку.")
        } catch {
            self.error = String(localized: "Нет связи. Попробуйте ещё раз.")
        }
    }

    private func recognize(_ data: Data?) async -> [String] {
        guard let data, let img = UIImage(data: data), let cg = img.cgImage else { return [] }
        return await Task.detached(priority: .userInitiated) {
            let req = VNRecognizeTextRequest()
            req.recognitionLevel = .accurate
            req.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: cg).perform([req])
            return (req.results ?? [])
                .sorted { $0.boundingBox.minY > $1.boundingBox.minY }
                .compactMap { $0.topCandidates(1).first?.string }
        }.value
    }

    private func add(_ items: [ImportedSub]) {
        let cal = Cal.current
        store.change { d in
            for s in items {
                let svc = s.service
                var next = s.date ?? cal.startOfDay(for: Date())
                var n = 0
                while next < cal.startOfDay(for: Date()) && n < 400 { next = s.interval.next(after: next); n += 1 }
                var r = RecurringPayment(name: s.name, amount: s.amount, currency: s.currency ?? d.base, categoryID: "bills.subs",
                                         accountID: d.defaultAccount?.id, interval: s.interval,
                                         nextDate: next.addingTimeInterval(9 * 3600), colorHex: svc?.color ?? (Palette.swatches.randomElement() ?? 0x818CF8))
                r.serviceID = svc?.id
                r.subCat = svc?.cat.rawValue
                r.autoRecord = true
                d.recurring.append(r)
            }
        }
        Haptic.success()
        store.show(String(localized: "Добавлено подписок: \(items.count)"))
        dismiss()
        onDone()
    }
}
