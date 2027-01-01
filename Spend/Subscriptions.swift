import SwiftUI
import Charts
import PhotosUI

// MARK: - Подписки: данные

extension RepeatInterval {
    /// Шаг назад: для дней месяца, которые уже прошли.
    func previous(before date: Date) -> Date {
        let cal = Cal.current
        switch self {
        case .weekly: return cal.date(byAdding: .day, value: -7, to: date) ?? date
        case .monthly: return cal.date(byAdding: .month, value: -1, to: date) ?? date
        case .quarterly: return cal.date(byAdding: .month, value: -3, to: date) ?? date
        case .yearly: return cal.date(byAdding: .year, value: -1, to: date) ?? date
        case .daily: return cal.date(byAdding: .day, value: -1, to: date) ?? date
        case .biweekly: return cal.date(byAdding: .day, value: -14, to: date) ?? date
        case .bimonthly: return cal.date(byAdding: .month, value: -2, to: date) ?? date
        }
    }
}

extension RecurringPayment {
    var service: ServiceInfo? { serviceID.flatMap { ServiceCatalog.byID[$0] } }
    var isCancelled: Bool { cancelledAt != nil }
    /// Сколько в месяц — для сравнения подписок между собой.
    var perMonth: Double { oneTime == true ? 0 : amount * perMonthRate }
    var category: SubCat {
        if let c = subCat.flatMap(SubCat.init(rawValue:)) { return c }
        if let c = service?.cat { return c }
        // Без сервиса из каталога тему подсказывает категория трат.
        let id = categoryID ?? ""
        if id.hasPrefix("home") || id.hasPrefix("bills.util") { return .housing }
        if id.hasPrefix("bills.phone") || id.hasPrefix("bills.internet") { return .telecom }
        if id.hasPrefix("health.sport") { return .fitness }
        if id.hasPrefix("health") { return .wellness }
        if id.hasPrefix("transport") { return .mobility }
        if id.hasPrefix("edu") { return .education }
        return .other
    }
    var listName: String { list ?? String(localized: "Личное") }
}

extension AppData {
    /// Дни списаний подписки в промежутке: и прошедшие, и будущие.
    func occurrences(_ r: RecurringPayment, in range: DateInterval) -> [Date] {
        guard !r.isCancelled || (r.cancelledAt ?? .distantFuture) > range.start else { return [] }
        if r.oneTime == true { return range.contains(r.nextDate) ? [r.nextDate] : [] }
        var out: [Date] = []
        // Назад от следующего платежа: месяцы, которые уже прошли.
        var d = r.previousBefore(r.nextDate)
        var n = 0
        while d >= range.start && n < 400 {
            if d < range.end, d >= (r.startDate ?? .distantPast) { out.append(d) }
            d = r.previousBefore(d); n += 1
        }
        // Вперёд: только пока подписка активна.
        if r.isActive {
            d = r.nextDate; n = 0
            while d < range.end && n < 400 {
                if let end = r.endDate, d > end { break }
                if d >= range.start { out.append(d) }
                d = r.nextAfter(d); n += 1
            }
        }
        return out.sorted()
    }

    /// Расходные подписки, которые показывает раздел (с фильтром по списку).
    func subscriptionItems(list: String?) -> [RecurringPayment] {
        recurring.filter { $0.kind == .expense && (list == nil || $0.listName == list) }
    }

    /// Списания по дням месяца.
    func subscriptionDays(in month: DateInterval, list: String?) -> [Date: [RecurringPayment]] {
        var out: [Date: [RecurringPayment]] = [:]
        let cal = Cal.current
        for r in subscriptionItems(list: list) {
            for day in occurrences(r, in: month) {
                var copy = r
                copy.nextDate = day
                out[cal.startOfDay(for: day), default: []].append(copy)
            }
        }
        return out
    }

    func subscriptionTotal(in range: DateInterval, list: String?) -> Double {
        subscriptionItems(list: list).reduce(0) { sum, r in
            sum + Double(occurrences(r, in: range).count) * convert(r.amount, from: r.currency, to: base)
        }
    }

    /// Сколько уже записано по подписке: по записям «Повторяющийся платёж» с её названием.
    func spentOnSubscription(_ r: RecurringPayment) -> Double {
        let recorded = txns.filter { $0.source == .recurring && $0.note == r.name }.reduce(0) { $0 + baseAmount($1) }
        // Записей нет, но известна дата начала: считаем по графику с начала подписки.
        guard recorded == 0, let start = r.startDate, start < Date() else { return recorded }
        let n = occurrences(r, in: DateInterval(start: start, end: Date())).count
        return Double(n) * convert(r.amount, from: r.currency, to: base)
    }

    /// Списки подписок: два стандартных и все свои.
    var subscriptionLists: [String] {
        var out = [String(localized: "Личное"), String(localized: "Работа")]
        for r in recurring { if let l = r.list, !out.contains(l) { out.append(l) } }
        return out
    }
}

/// Фото подписки хранится файлом в общей папке приложения.
enum SubPhoto {
    private static let cache = NSCache<NSString, UIImage>()

    static func url(_ id: UUID) -> URL {
        let dir = SharedStore.containerURL.appendingPathComponent("subs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("\(id.uuidString).jpg")
    }

    static func image(_ id: UUID) -> UIImage? {
        if let c = cache.object(forKey: id.uuidString as NSString) { return c }
        guard let img = UIImage(contentsOfFile: url(id).path) else { return nil }
        cache.setObject(img, forKey: id.uuidString as NSString)
        return img
    }

    static func save(_ image: UIImage, for id: UUID) {
        let side: CGFloat = 320
        let scale = side / max(image.size.width, image.size.height, 1)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let small = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        try? small.jpegData(compressionQuality: 0.85)?.write(to: url(id), options: .atomic)
        cache.setObject(small, forKey: id.uuidString as NSString)
    }

    static func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(id))
        cache.removeObject(forKey: id.uuidString as NSString)
    }

    /// Средний цвет картинки — для «цвета по фото».
    static func averageColor(_ image: UIImage) -> UInt32? {
        let r = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1))
        let px = r.image { _ in image.draw(in: CGRect(x: 0, y: 0, width: 1, height: 1)) }
        guard let cg = px.cgImage, let data = cg.dataProvider?.data, let p = CFDataGetBytePtr(data) else { return nil }
        return UInt32(p[0]) << 16 | UInt32(p[1]) << 8 | UInt32(p[2])
    }
}

/// Светлый ли цвет: тогда знак на плашке тёмный.
func isLightHex(_ hex: UInt32) -> Bool {
    let r = Double((hex >> 16) & 0xFF) / 255, g = Double((hex >> 8) & 0xFF) / 255, b = Double(hex & 0xFF) / 255
    return 0.2126 * r + 0.7152 * g + 0.0722 * b > 0.72
}

// MARK: - Значок подписки

/// Круглая плашка в цвете сервиса: своё фото, эмодзи, символ или фирменный знак.
struct SubIcon: View {
    var color: UInt32
    var glyph: String
    var isSymbol: Bool
    var emoji: String? = nil
    var photoID: UUID? = nil
    var photoScale: Double = 1
    var size: CGFloat = DS.iconL
    /// Официальный логотип сервиса из ресурсов («logo-<id сервиса>»), рисуется цветом поверх фирменного круга.
    var logo: String? = nil
    var colorLogo = false

    init(_ r: RecurringPayment, size: CGFloat = DS.iconL) {
        let s = r.service
        if r.iconSymbol == nil, r.iconEmoji == nil, let id = s?.id { (logo, colorLogo) = Self.logo(for: id) }
        color = r.colorHex
        self.size = size
        emoji = r.iconEmoji
        photoID = r.hasPhoto == true ? r.id : nil
        photoScale = r.photoScale ?? 1
        if let sym = r.iconSymbol { glyph = sym; isSymbol = true }
        else if let s { glyph = s.glyph; isSymbol = s.isSymbol }
        else { glyph = String(r.name.prefix(1)).uppercased(); isSymbol = false }
    }

    init(service s: ServiceInfo, size: CGFloat = DS.iconL) {
        color = s.color; glyph = s.glyph; isSymbol = s.isSymbol; self.size = size
        (logo, colorLogo) = Self.logo(for: s.id)
    }

    /// «logo-<id>» — одноцветный знак, рисуется поверх фирменного круга; «logoc-<id>» — цветной, на светлой плашке.
    /// Поиск в ассетах дорогой (UIImage(named:) при каждой отрисовке строки) — запоминаем ответ.
    nonisolated(unsafe) private static var logoCache: [String: (String?, Bool)] = [:]
    static func logo(for id: String) -> (String?, Bool) {
        if let hit = logoCache[id] { return hit }
        let r: (String?, Bool)
        if UIImage(named: "logo-" + id) != nil { r = ("logo-" + id, false) }
        else if UIImage(named: "logoc-" + id) != nil { r = ("logoc-" + id, true) }
        else { r = (nil, false) }
        logoCache[id] = r
        return r
    }

    var body: some View {
        let base = Color(hex: color)
        let ink: Color = isLightHex(color) ? .black.opacity(0.8) : .white
        ZStack {
            if logo != nil, colorLogo, photoID == nil {
                Circle().fill(Color.white)
            } else {
                Circle().fill(LinearGradient(colors: [base.mix(with: .white, by: 0.22), base], startPoint: .top, endPoint: .bottom))
            }
            if let photoID, let img = SubPhoto.image(photoID) {
                Image(uiImage: img).resizable().scaledToFill()
                    .scaleEffect(photoScale)
                    .frame(width: size, height: size).clipShape(Circle())
            } else if let logo {
                Image(logo).resizable().renderingMode(colorLogo ? .original : .template).scaledToFit()
                    .frame(maxWidth: size * 0.64, maxHeight: size * 0.5).foregroundStyle(ink)
            } else if let emoji, !emoji.isEmpty {
                Text(emoji).font(.system(size: size * 0.5))
            } else if isSymbol {
                Image(systemName: glyph).font(.system(size: size * 0.42, weight: .bold)).foregroundStyle(ink)
            } else {
                Text(glyph).font(.system(size: size * (glyph.count >= 3 ? 0.28 : 0.4), weight: .heavy, design: .rounded))
                    .foregroundStyle(ink).minimumScaleFactor(0.5).lineLimit(1).padding(size * 0.1)
            }
            Circle().stroke(.white.opacity(0.18), lineWidth: 1)
        }
        .frame(width: size, height: size)
        .compositingGroup()
        .shadow(color: base.opacity(0.3), radius: size * 0.1, y: size * 0.05)
        .accessibilityHidden(true)
    }
}

// MARK: - Месяц: итог и календарь

struct SubsMonthCard: View {
    @Environment(SpendStore.self) private var store
    @Binding var month: Date
    var list: String?
    var onDay: (Date, [RecurringPayment]) -> Void

    var body: some View {
        let d = store.data
        let cal = Cal.current
        let range = cal.dateInterval(of: .month, for: month) ?? DateInterval(start: month, duration: 30 * 86_400)
        let days = d.subscriptionDays(in: range, list: list)
        let total = days.values.flatMap { $0 }.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
        let usual = d.subscriptionItems(list: list).filter { $0.isActive }.reduce(0) { $0 + d.convert($1.perMonth, from: $1.currency, to: d.base) }
        VStack(spacing: DS.s14) {
            PeriodPill(title: DayFormat.month(month), back: { withAnimation(.snappy) { month = cal.date(byAdding: .month, value: -1, to: month) ?? month } }, forward: { withAnimation(.snappy) { month = cal.date(byAdding: .month, value: 1, to: month) ?? month } })
            BigAmount(value: total, currency: d.base, size: 46).moneyPrivacy(store.hide)
            badge(total: total, usual: usual, base: d.base)
            grid(range: range, days: days)
        }
        .frame(maxWidth: .infinity)
        .card(tint: Color(hex: 0x818CF8))
    }

    @ViewBuilder
    private func badge(total: Double, usual: Double, base: String) -> some View {
        let diff = total - usual
        let (text, tint): (String, Color) = {
            if usual <= 0 || abs(diff) <= max(1, usual * 0.1) { return (String(localized: "Обычный месяц"), Palette.income) }
            if diff > 0 { return (String(localized: "Дороже обычного на \(Money.format(diff, base))"), Palette.amber) }
            return (String(localized: "Легче обычного на \(Money.format(-diff, base))"), Palette.sky)
        }()
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(tint)
            .padding(.horizontal, DS.s14).padding(.vertical, DS.s6)
            .background(Capsule().fill(tint.opacity(0.14)))
            .moneyPrivacy(store.hide)
    }

    private func grid(range: DateInterval, days: [Date: [RecurringPayment]]) -> some View {
        let cal = Cal.current
        let count = cal.range(of: .day, in: .month, for: range.start)?.count ?? 30
        let offset = (cal.component(.weekday, from: range.start) - cal.firstWeekday + 7) % 7
        let symbols = Array(cal.veryShortWeekdaySymbols[(cal.firstWeekday - 1)...] + cal.veryShortWeekdaySymbols[..<(cal.firstWeekday - 1)])
        let cols = Array(repeating: GridItem(.flexible(), spacing: DS.s6), count: 7)
        return VStack(spacing: DS.s8) {
            HStack { ForEach(Array(symbols.enumerated()), id: \.offset) { _, s in Text(s).font(.caption.weight(.semibold)).foregroundStyle(Palette.muted).frame(maxWidth: .infinity) } }
            LazyVGrid(columns: cols, spacing: DS.s6) {
                ForEach((0..<offset).map { -1 - $0 }, id: \.self) { _ in Color.clear.aspectRatio(1, contentMode: .fit) }
                ForEach(1...count, id: \.self) { n in
                    let day = cal.date(byAdding: .day, value: n - 1, to: range.start) ?? range.start
                    dayCell(n: n, day: day, items: days[cal.startOfDay(for: day)] ?? [])
                }
            }
        }
    }

    private func dayCell(n: Int, day: Date, items: [RecurringPayment]) -> some View {
        let today = Cal.current.isDateInToday(day)
        let tint = items.first.map { Color(hex: $0.colorHex) }
        let tint2 = items.count > 1 ? Color(hex: items[1].colorHex) : tint
        // Любой день нажимается: пустой — чтобы сразу добавить платёж на эту дату.
        return Button { onDay(day, items) } label: {
            ZStack(alignment: .bottomTrailing) {
                // Несколько платежей в день — подложка переливается их цветами.
                RoundedRectangle(cornerRadius: DS.rM, style: .continuous)
                    .fill(tint.map { t in AnyShapeStyle(LinearGradient(colors: [t.opacity(0.24), (tint2 ?? t).opacity(0.24)], startPoint: .topLeading, endPoint: .bottomTrailing)) }
                          ?? AnyShapeStyle(Palette.ink.opacity(0.045)))
                if !items.isEmpty {
                    SubStack(items: items, size: 24)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(.bottom, 6)
                }
                Text("\(n)").font(.system(size: DS.fixed(11), weight: today ? .heavy : .semibold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(items.isEmpty ? Palette.muted : Palette.ink.opacity(0.7))
                    .padding(.trailing, 5).padding(.bottom, 3)
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).stroke(Palette.ink.opacity(today ? 0.8 : 0), lineWidth: 2))
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(Text(items.isEmpty ? "\(n)" : "\(n): " + items.map(\.name).joined(separator: ", ")))
    }
}

// MARK: - Строка подписки

struct SubRow: View {
    @Environment(SpendStore.self) private var store
    var r: RecurringPayment

    var body: some View {
        let cal = Cal.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: r.nextDate)).day ?? 0
        let when: String = {
            if r.isCancelled { return String(localized: "отменена") }
            if !r.isActive { return String(localized: "на паузе") }
            if let t = r.trialEnds, t > Date() { return String(localized: "пробный до \(DayFormat.dayMonth(t))") }
            if days <= 0 { return String(localized: "сегодня") }
            if days == 1 { return String(localized: "завтра") }
            return String(localized: "через \(days) \(plural(days, String(localized: "день"), String(localized: "дня"), String(localized: "дней")))")
        }()
        HStack(spacing: DS.s12) {
            SubIcon(r, size: DS.iconL)
            VStack(alignment: .leading, spacing: DS.s2) {
                HStack(spacing: DS.s6) {
                    Text(r.name).font(.body.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                    if let p = r.plan, !p.isEmpty {
                        Text(p).font(.caption2.weight(.semibold)).foregroundStyle(Palette.muted)
                            .padding(.horizontal, 6).padding(.vertical, 2).background(Capsule().fill(Palette.ink.opacity(0.08)))
                    }
                    if let b = r.typeBadge { SubTypeBadge(text: b.0, tint: b.1) }
                }
                Text(when + (r.oneTime == true ? "" : " · " + r.scheduleTitle.lowercased()))
                    .font(.caption).foregroundStyle(days <= 2 && r.isActive ? Palette.amber : Palette.muted).lineLimit(1)
            }
            Spacer(minLength: DS.s8)
            VStack(alignment: .trailing, spacing: DS.s2) {
                Text((r.isVariable ? "~" : "") + Money.format(r.amount, r.currency)).font(.system(.body, design: .rounded).weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Palette.ink).lineLimit(1).minimumScaleFactor(0.7).moneyPrivacy(store.hide)
                if r.isInstallment {
                    Text(String(localized: "\(r.paidCount ?? 0) из \(r.installments ?? 0)")).font(.caption2).foregroundStyle(Palette.violet)
                } else if let people = r.splitWith, !people.isEmpty {
                    // Общая подписка: сразу видно, сколько уже вернули.
                    let st = store.data.splitStatus(r)
                    Label(st.total > 0 ? "\(st.paid)/\(st.total)" : "\(people.count + 1)", systemImage: "person.2.fill")
                        .font(.caption2.weight(.semibold)).labelStyle(.titleAndIcon)
                        .foregroundStyle(st.total > 0 && st.paid < st.total ? Palette.amber : Palette.muted)
                } else if r.oneTime != true {
                    Text("/ \(r.scheduleShort)").font(.caption2).foregroundStyle(Palette.muted)
                }
            }
        }
        .contentShape(Rectangle())
        .opacity(r.isActive ? 1 : 0.55)
    }
}

// MARK: - Карточка подписки

struct SubDetailSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    var onEdit: (RecurringPayment) -> Void
    /// Плавающая сумма для «Записать оплату сейчас».
    @State private var typed = ""

    var body: some View {
        let d = store.data
        if let r = d.recurring.first(where: { $0.id == id }) {
            ScrollView {
                VStack(spacing: DS.s16) {
                    HStack {
                        statusMenu(r)
                        Spacer()
                        Button(String(localized: "Изменить")) { onEdit(r) }
                            .font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                            .padding(.horizontal, DS.s16).padding(.vertical, DS.s8)
                            .background(Capsule().fill(Palette.ink.opacity(0.1)))
                    }
                    VStack(spacing: DS.s8) {
                        SubIcon(r, size: DS.iconXXL + 24)
                        Text(r.name).font(.system(.title, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
                        Text(subtitle(r)).font(.body).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                    }
                    .padding(.vertical, DS.s8)
                    // Общая подписка: кто вернул долю — важнее остальных фактов.
                    if !(r.splitWith?.isEmpty ?? true) { SubSplitCard(r: r) }
                    facts(d, r)
                    VStack(spacing: 0) {
                        line(symbol: "tag", title: String(localized: "Тема"), value: r.category.title, dot: r.category.color)
                        Divider().opacity(0.3)
                        line(symbol: "list.bullet", title: String(localized: "Список"), value: r.listName)
                        if let a = d.accounts.first(where: { $0.id == r.accountID }) {
                            Divider().opacity(0.3)
                            line(symbol: "creditcard", title: String(localized: "Оплата"), value: a.name)
                        }
                    }
                    .card(padding: 16, radius: 24)
                    if let n = r.note, !n.isEmpty {
                        Text(n).font(.subheadline).foregroundStyle(Palette.muted)
                            .frame(maxWidth: .infinity, alignment: .leading).card(padding: 16, radius: 24)
                    }
                    if r.isVariable { variableHistory(d, r) }
                    if r.isActive {
                        if r.isVariable {
                            HStack(spacing: DS.s10) {
                                TextField(Money.format(r.estimate, r.currency), text: $typed)
                                    .keyboardType(.decimalPad)
                                    .font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                                    .padding(.horizontal, DS.s14).frame(height: 52)
                                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Palette.ink.opacity(0.07)))
                                Text(r.currency).font(.headline).foregroundStyle(Palette.muted)
                            }
                        }
                        PrimaryButton(title: String(localized: "Записать оплату сейчас")) { pay(r) }
                    }
                }
                .padding(DS.s16)
            }
            .background(LinearGradient(colors: [Color(hex: r.colorHex).opacity(0.28), Palette.bg], startPoint: .top, endPoint: .center).ignoresSafeArea())
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    /// Плавающий платёж: столбики последних сумм и среднее.
    @ViewBuilder private func variableHistory(_ d: AppData, _ r: RecurringPayment) -> some View {
        let list = (r.paidAmounts ?? []).sorted { $0.date < $1.date }
        VStack(alignment: .leading, spacing: DS.s10) {
            CardHeader(symbol: "waveform.path.ecg", title: String(localized: "Сумма меняется"), tint: Color(hex: r.colorHex)) { EmptyView() }
            if list.count >= 2 {
                Chart {
                    ForEach(list, id: \.date) { p in
                        BarMark(x: .value("d", p.date, unit: .month), y: .value("v", p.amount))
                            .foregroundStyle(Color(hex: r.colorHex).gradient).cornerRadius(4)
                            .annotation(position: .top, spacing: 2) {
                                Text(Money.short(p.amount, r.currency)).font(.caption2).foregroundStyle(Palette.muted).monospacedDigit()
                            }
                    }
                    RuleMark(y: .value("avg", r.estimate)).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4])).foregroundStyle(Palette.muted)
                }
                .chartYAxis(.hidden)
                .chartXAxis { AxisMarks(values: .stride(by: .month)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) } }
                .frame(height: 110)
                .moneyPrivacy(store.hide)
            }
            VariableHint(payment: r)
            Text(String(localized: "В день платежа Embera спросит сумму из квитанции. В прогнозах и бюджетах — среднее последних трёх."))
                .font(.caption).foregroundStyle(Palette.faint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: 16, radius: 24)
    }

    private func subtitle(_ r: RecurringPayment) -> String {
        let price = (r.isVariable ? "~" : "") + Money.format(r.amount, r.currency)
        return r.oneTime == true ? String(localized: "Один раз · \(price)") : "\(r.scheduleTitle) · \(price)"
    }

    private func facts(_ d: AppData, _ r: RecurringPayment) -> some View {
        let cal = Cal.current
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: r.nextDate)).day ?? 0
        let yearCost = d.convert(r.perMonth * 12, from: r.currency, to: d.base)
        let spent = d.spentOnSubscription(r)
        return VStack(spacing: 0) {
            if r.currency != d.base {
                line(symbol: "arrow.left.arrow.right", title: String(localized: "В вашей валюте"), value: Money.format(d.convert(r.amount, from: r.currency, to: d.base), d.base), money: true)
                Divider().opacity(0.3)
            }
            if r.isActive {
                let when = days <= 0 ? String(localized: "сегодня") : String(localized: "через \(days) дн.")
                line(symbol: "calendar", title: String(localized: "Следующий платёж"), value: "\(DayFormat.dayMonth(r.nextDate)) · \(when)")
                Divider().opacity(0.3)
            }
            if yearCost > 0 {
                line(symbol: "chart.line.uptrend.xyaxis", title: String(localized: "За год"), value: Money.format(yearCost, d.base), money: true)
                Divider().opacity(0.3)
            }
            if let rate = d.settings.hourlyRate, rate > 0, r.perMonth > 0 {
                let hours = d.convert(r.perMonth, from: r.currency, to: d.base) / rate
                line(symbol: "hourglass", title: String(localized: "В месяц работы"), value: String(localized: "≈ \(String(format: "%.1f", hours)) ч"))
                Divider().opacity(0.3)
            }
            line(symbol: "sum", title: String(localized: "Уже потрачено"), value: Money.format(spent, d.base), money: true)
            Divider().opacity(0.3)
            if let since = d.subscriptionSince(r), r.oneTime != true {
                line(symbol: "clock.arrow.circlepath", title: String(localized: "Платите уже"), value: subsDuration(since: since))
                Divider().opacity(0.3)
            }
            line(symbol: "bell", title: String(localized: "Напоминание"), value: notifyTitle(r.notifyDays))
            if let end = r.endDate {
                Divider().opacity(0.3)
                line(symbol: "flag.checkered", title: String(localized: "Последний платёж"), value: DayFormat.dayMonth(end))
            }
        }
        .card(padding: 16, radius: 24)
    }

    private func line(symbol: String, title: String, value: String, dot: UInt32? = nil, money: Bool = false) -> some View {
        HStack(spacing: DS.s10) {
            // Спокойная строка: значок и подпись приглушены, значение обычным весом — глаз цепляется только за цифру.
            Image(systemName: symbol).font(.subheadline).foregroundStyle(Palette.faint).frame(width: 22)
            Text(title).foregroundStyle(Palette.muted).lineLimit(1).minimumScaleFactor(0.8)
            Spacer(minLength: DS.s8)
            if let dot { Circle().fill(Color(hex: dot)).frame(width: 8, height: 8) }
            Text(value).font(.body).foregroundStyle(Palette.ink).monospacedDigit().multilineTextAlignment(.trailing)
                .lineLimit(1).minimumScaleFactor(0.75)
                .moneyPrivacy(money && store.hide)
        }
        .padding(.vertical, DS.s10)
    }

    private func statusMenu(_ r: RecurringPayment) -> some View {
        let (title, tint): (String, Color) = r.isCancelled ? (String(localized: "Отменена"), Palette.coral)
            : r.isActive ? (String(localized: "Активна"), Palette.income) : (String(localized: "На паузе"), Palette.amber)
        return Menu {
            Button { setStatus(r, 0) } label: { Label(String(localized: "Активна"), systemImage: "play.circle") }
            Button { setStatus(r, 1) } label: { Label(String(localized: "На паузе"), systemImage: "pause.circle") }
            Button(role: .destructive) { setStatus(r, 2) } label: { Label(String(localized: "Отменена"), systemImage: "xmark.circle") }
        } label: {
            HStack(spacing: DS.s8) {
                Circle().fill(tint).frame(width: 10, height: 10)
                Text(title).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
                Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
            }
            .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
            .background(Capsule().fill(Palette.ink.opacity(0.1)))
        }
    }

    private func setStatus(_ r: RecurringPayment, _ s: Int) {
        store.change { d in
            guard let i = d.recurring.firstIndex(where: { $0.id == r.id }) else { return }
            d.recurring[i].isActive = s == 0
            d.recurring[i].cancelledAt = s == 2 ? Date() : nil
            if s == 0 {
                // Возобновили: ближайший платёж — не в прошлом.
                var next = d.recurring[i].nextDate
                var n = 0
                while next < Cal.current.startOfDay(for: Date()) && n < 400 { next = r.nextAfter(next); n += 1 }
                d.recurring[i].nextDate = next
            }
        }
        Haptic.success()
    }

    private func pay(_ r: RecurringPayment) {
        let value = r.isVariable ? (AmountParser.parse(typed).flatMap { $0 > 0 ? $0 : nil } ?? r.estimate) : r.amount
        store.change { d in
            d.add(Txn(kind: r.kind, amount: value, currency: r.currency, accountID: r.accountID ?? d.defaultAccount?.id,
                      categoryID: r.categoryID, note: r.name, source: .recurring))
            if let i = d.recurring.firstIndex(where: { $0.id == r.id }) {
                if r.isVariable { d.recurring[i].recordPaid(value, on: Date()) }
                d.recurring[i].nextDate = r.nextAfter(d.recurring[i].nextDate)
                if r.oneTime == true { d.recurring[i].isActive = false }
            }
        }
        store.show(String(localized: "Записано: \(r.name)"))
        dismiss()
    }
}

func notifyTitle(_ days: Int?) -> String {
    guard let n = days else { return String(localized: "Как обычно") }
    if n < 0 { return String(localized: "Выключено") }
    if n == 0 { return String(localized: "В день списания") }
    if n == 1 { return String(localized: "За день") }
    return String(localized: "За \(n) дн.")
}

// MARK: - День календаря

struct SubsDaySheet: View {
    @Environment(SpendStore.self) private var store
    let day: Date
    let items: [RecurringPayment]
    var onAdd: (() -> Void)? = nil
    var onOpen: (RecurringPayment) -> Void
    /// Высота листа по содержимому: без пустого стекла под карточкой.
    @State private var fit: CGFloat = 320

    var body: some View {
        let d = store.data
        let total = items.reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
        VStack(alignment: .leading, spacing: DS.s14) {
            HStack(alignment: .center, spacing: DS.s12) {
                VStack(alignment: .leading, spacing: DS.s2) {
                    Text(DayFormat.label(day)).font(.title3.weight(.bold))
                    Text(items.isEmpty ? String(localized: "В этот день платежей нет")
                         : String(localized: "Платежей: \(items.count)"))
                        .foregroundStyle(Palette.muted)
                }
                Spacer()
                if !items.isEmpty { SubStack(items: items, size: 36) }
            }
            if items.isEmpty {
                EmptyIdeas(text: String(localized: "Добавьте подписку или регулярный платёж с первым списанием в этот день."),
                           ideas: [("play.tv.fill", Palette.coral), ("music.note", Palette.magenta), ("icloud.fill", Palette.blue), ("house.fill", Palette.amber)],
                           button: String(localized: "Добавить подписку"), tint: Palette.indigo) { onAdd?() }
            } else {
                VStack(spacing: DS.s14) {
                    ForEach(items) { r in
                        Button { onOpen(r) } label: { SubRow(r: r) }.buttonStyle(.plain)
                    }
                    if let onAdd {
                        Divider().opacity(0.3)
                        Button(action: onAdd) {
                            HStack(spacing: DS.s12) {
                                Image(systemName: "plus").font(.headline).foregroundStyle(Palette.ink)
                                    .frame(width: DS.iconL, height: DS.iconL).glassTrack(Circle())
                                Text(String(localized: "Ещё платёж на этот день")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .card(padding: 16, radius: 24)
                // Итог дня — отдельной плашкой: сколько уйдёт с карты разом.
                HStack {
                    Text(String(localized: "Всего за день")).foregroundStyle(Palette.muted)
                    Spacer()
                    Text(Money.format(total, d.base)).font(.system(.headline, design: .rounded)).monospacedDigit().moneyPrivacy(store.hide)
                }
                .padding(.horizontal, DS.s16).frame(minHeight: 52)
                .glassTrack(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous))
            }
        }
        .padding(DS.s20)
        .padding(.top, DS.s8)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { fit = $0 }
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents(items.count > 3 ? [.height(min(fit, 560)), .large] : [.height(fit)])
        .presentationDragIndicator(.visible)
        .backdrop(Palette.indigo)
        .themedSheet(Palette.indigo)
    }
}

// MARK: - Статистика подписок

struct SubsStatsSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var share: ShareURL?
    @State private var year = Cal.current.component(.year, from: Date())
    @State private var group = 0
    @State private var picked: String?
    @State private var angle: Double?

    struct Slice: Identifiable {
        var id: String { title }
        var title: String
        var color: UInt32
        var total: Double
        var items: [(RecurringPayment, Double)]
    }

    var body: some View {
        let d = store.data
        let slices = makeSlices(d)
        let sum = slices.reduce(0) { $0 + $1.total }
        let active = d.subscriptionItems(list: nil).filter { $0.isActive }.count
        let shown = slices.first { $0.title == picked } ?? slices.first
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    // Срез — сегментами, год — меню рядом с заголовком.
                    Segments(selection: Binding(get: { group }, set: { group = $0; picked = nil }),
                             items: [(0, String(localized: "Тема")), (1, String(localized: "Список")), (2, String(localized: "Способ оплаты"))])
                    if slices.isEmpty {
                        EmptyState(symbol: "chart.pie", title: String(localized: "Пока нечего считать"), subtitle: String(localized: "Добавьте подписки — здесь появится, на что уходят деньги за год."))
                    } else {
                        let monthly = d.subscriptionItems(list: nil).filter(\.isActive).reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) * $1.perMonthRate }
                        HStack(spacing: DS.s8) {
                            stat(String(localized: "За \(String(year))"), Money.short(sum, d.base), Palette.indigo)
                            stat(String(localized: "В месяц"), Money.short(monthly, d.base), Palette.accent)
                            stat(String(localized: "В год"), Money.short(monthly * 12, d.base), Palette.violet)
                        }
                        SubsMonthsChart(year: year)
                        VStack(spacing: DS.s14) {
                            donut(slices, sum: sum, shown: shown, base: d.base)
                            VStack(spacing: DS.s10) {
                                ForEach(slices) { s in
                                    let on = shown?.title == s.title
                                    Button { withAnimation(.snappy) { picked = s.title } } label: {
                                        VStack(spacing: DS.s6) {
                                            HStack(spacing: DS.s10) {
                                                Circle().fill(Color(hex: s.color)).frame(width: 10, height: 10)
                                                Text(s.title).font(.subheadline.weight(on ? .semibold : .regular)).foregroundStyle(Palette.ink).lineLimit(1)
                                                Spacer()
                                                Text(Money.format(s.total, d.base)).font(.subheadline).monospacedDigit().foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                                                Text("\(Int((s.total / max(sum, 1) * 100).rounded()))%").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted).frame(width: 38, alignment: .trailing)
                                            }
                                            GeometryReader { g in
                                                Capsule().fill(Palette.ink.opacity(0.07))
                                                    .overlay(alignment: .leading) {
                                                        Capsule().fill(Color(hex: s.color).opacity(on ? 1 : 0.5)).frame(width: max(4, g.size.width * s.total / max(sum, 1)))
                                                    }
                                            }
                                            .frame(height: 4)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .card(padding: 16, radius: 24)
                        if let shown {
                            VStack(alignment: .leading, spacing: DS.s12) {
                                HStack {
                                    Text(shown.title).font(.headline)
                                    Spacer()
                                    Text(String(localized: "за \(String(year))")).font(.caption).foregroundStyle(Palette.muted)
                                }
                                ForEach(shown.items, id: \.0.id) { pair in
                                    HStack(spacing: DS.s10) {
                                        SubIcon(pair.0, size: 34)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(pair.0.name).font(.subheadline.weight(.semibold)).lineLimit(1)
                                            Text(pair.0.scheduleTitle).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                                        }
                                        Spacer()
                                        Text(Money.format(pair.1, d.base)).font(.subheadline).monospacedDigit().moneyPrivacy(store.hide)
                                    }
                                }
                            }
                            .card(padding: 16, radius: 24)
                        }
                    }
                }
                .padding(DS.s16)
            }
            .backdrop(Palette.indigo)
            .navigationTitle(String(localized: "Статистика подписок"))
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $share) { s in ShareSheet(items: [s.url]) }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) }
                }
                // Год и отчёт — в одном меню: в шапке одна аккуратная кнопка вместо двух разных.
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Picker(selection: $year) {
                            ForEach(((year - 3)...(year + 1)).reversed(), id: \.self) { y in
                                Label(String(y), systemImage: y == Cal.current.component(.year, from: Date()) ? "calendar.circle.fill" : "calendar").tag(y)
                            }
                        } label: { Label(String(localized: "Год"), systemImage: "calendar") }
                        .pickerStyle(.menu)
                        Section(String(localized: "Отчёт PDF за \(String(year))")) {
                            Button { if let u = SubsReport.pdf(store.data, list: nil, year: year) { share = ShareURL(url: u) } } label: {
                                Label(String(localized: "Все подписки"), systemImage: "doc.richtext")
                            }
                            ForEach(store.data.subscriptionLists, id: \.self) { l in
                                Button { if let u = SubsReport.pdf(store.data, list: l, year: year) { share = ShareURL(url: u) } } label: {
                                    Label(l, systemImage: "list.bullet.rectangle")
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis").accessibilityLabel(Text(String(localized: "Ещё")))
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func chip(_ t: String) -> some View {
        HStack(spacing: DS.s6) {
            Text(t).font(.body.weight(.semibold)).foregroundStyle(Palette.ink)
            Image(systemName: "chevron.up.chevron.down").font(.caption.weight(.semibold)).foregroundStyle(Palette.muted)
        }
        .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
        .background(Capsule().fill(Palette.ink.opacity(0.1)))
    }

    private func stat(_ title: String, _ value: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(title).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
            Text(value).font(.system(.headline, design: .rounded).weight(.bold)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6).moneyPrivacy(store.hide)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(DS.s12)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(tint.opacity(0.12)))
        .overlay(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).strokeBorder(tint.opacity(0.22)))
    }

    private func donut(_ slices: [Slice], sum: Double, shown: Slice?, base: String) -> some View {
        Chart(slices) { s in
            SectorMark(angle: .value("sum", s.total), innerRadius: .ratio(0.7), angularInset: 2.5)
                .cornerRadius(8)
                .foregroundStyle(Color(hex: s.color).opacity(shown?.title == s.title ? 1 : 0.35))
        }
        .chartAngleSelection(value: $angle)
        .onChange(of: angle) { _, v in
            guard let v else { return }
            var acc = 0.0
            for s in slices { acc += s.total; if v <= acc { picked = s.title; break } }
        }
        .chartBackground { _ in
            VStack(spacing: DS.s2) {
                Text(shown?.title ?? "").font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                Text("\(Money.format(shown?.total ?? 0, base)) · \(Int(((shown?.total ?? 0) / max(sum, 1) * 100).rounded()))%")
                    .font(.subheadline).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
            }
            .padding(.horizontal, DS.s32)
        }
        .frame(height: 210)
        .sensoryFeedback(.selection, trigger: picked)
        .animation(.snappy, value: picked)
    }

    private func makeSlices(_ d: AppData) -> [Slice] {
        let cal = Cal.current
        guard let start = cal.date(from: DateComponents(year: year, month: 1, day: 1)),
              let end = cal.date(from: DateComponents(year: year + 1, month: 1, day: 1)) else { return [] }
        let range = DateInterval(start: start, end: end)
        var groups: [String: Slice] = [:]
        for r in d.subscriptionItems(list: nil) {
            let n = d.occurrences(r, in: range).count
            guard n > 0 else { continue }
            let v = Double(n) * d.convert(r.amount, from: r.currency, to: d.base)
            let key: String, color: UInt32
            switch group {
            case 1: key = r.listName; color = Palette.swatches[key.unicodeScalars.reduce(0) { $0 + Int($1.value) } % Palette.swatches.count]
            case 2:
                let a = d.accounts.first { $0.id == r.accountID } ?? d.defaultAccount
                key = a?.name ?? String(localized: "Не указано"); color = a?.colorHex ?? 0x94A3B8
            default: key = r.category.title; color = r.category.color
            }
            var s = groups[key] ?? Slice(title: key, color: color, total: 0, items: [])
            s.total += v
            s.items.append((r, v))
            groups[key] = s
        }
        return groups.values.map { s in var s = s; s.items.sort { $0.1 > $1.1 }; return s }.sorted { $0.total > $1.total }
    }
}

// MARK: - Веер подписок


/// Подписки в аналитике: взлётная полоса на две недели — в какой день что спишется.
/// Значки стоят на своих днях, сегодня выделено; снизу — сколько уйдёт за эти 14 дней.
struct SubsFanCard: View {
    @Environment(SpendStore.self) private var store
    @State private var risen = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let d = store.data
        let cal = Cal.current
        let items = d.recurring.filter { $0.isActive && $0.kind == .expense }
        let today = cal.startOfDay(for: Date())
        let days: [Date] = (0..<14).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
        let span = DateInterval(start: today, end: cal.date(byAdding: .day, value: 14, to: today) ?? today)
        // День → платежи этого дня.
        let byDay: [Date: [RecurringPayment]] = items.reduce(into: [:]) { acc, r in
            for date in d.occurrences(r, in: span) { acc[cal.startOfDay(for: date), default: []].append(r) }
        }
        let total = byDay.values.joined().reduce(0) { $0 + d.convert($1.amount, from: $1.currency, to: d.base) }
        let next = byDay.keys.min()
        if !items.isEmpty {
            NavigationLink(value: HubPage.recurring) {
                VStack(alignment: .leading, spacing: DS.s12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(String(localized: "Подписки")).font(.headline).foregroundStyle(Palette.ink)
                        Spacer()
                        if let next {
                            let n = max(0, cal.dateComponents([.day], from: today, to: next).day ?? 0)
                            StatusPill(text: n == 0 ? String(localized: "Сегодня") : String(localized: "через \(n) дн."), tint: n <= 2 ? Palette.coral : Palette.amber, live: n == 0)
                        }
                    }
                    Text(String(localized: "Активных: \(items.count)") + " · " + Money.short(d.subscriptionsMonthly, d.base) + String(localized: "/мес"))
                        .font(.subheadline).foregroundStyle(Palette.muted).monospacedDigit().moneyPrivacy(store.hide)
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(Array(days.enumerated()), id: \.offset) { i, day in
                            cell(day, byDay[day] ?? [], isToday: i == 0, index: i)
                        }
                    }
                    .accessibilityHidden(true)
                    HStack {
                        Text(String(localized: "За 14 дней спишется")).font(.footnote).foregroundStyle(Palette.muted)
                        Spacer()
                        Text(Money.format(total, d.base)).font(.system(.subheadline, design: .rounded).weight(.bold)).monospacedDigit()
                            .foregroundStyle(Palette.ink).moneyPrivacy(store.hide)
                    }
                }
                .card(padding: DS.s16, radius: DS.rCard, tint: Palette.violet)
                .contentShape(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous))
            }
            .buttonStyle(PressStyle())
            .onAppear {
                guard !risen else { return }
                if reduceMotion { risen = true } else { withAnimation(.spring(duration: 0.6, bounce: 0.3).delay(0.15)) { risen = true } }
            }
        }
    }

    private func cell(_ day: Date, _ items: [RecurringPayment], isToday: Bool, index: Int) -> some View {
        let cal = Cal.current
        return VStack(spacing: DS.s4) {
            // Значок платежа «садится» на свой день; если их несколько — счётчик.
            ZStack(alignment: .topTrailing) {
                if let first = items.first {
                    SubIcon(first, size: 22)
                        .scaleEffect(risen ? 1 : 0.3).opacity(risen ? 1 : 0)
                        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.4).delay(0.15 + Double(index) * 0.03), value: risen)
                    if items.count > 1 {
                        Text("+\(items.count - 1)").font(.system(size: DS.fixed(8), weight: .bold, design: .rounded)).foregroundStyle(Palette.onInk)
                            .padding(.horizontal, 3).background(Capsule().fill(Palette.ink)).offset(x: 6, y: -5)
                    }
                }
            }
            .frame(height: 24)
            Capsule().fill(items.isEmpty ? Palette.ink.opacity(0.1) : Palette.violet)
                .frame(width: 3, height: items.isEmpty ? 8 : 16)
            Text("\(cal.component(.day, from: day))")
                .font(.system(.caption2, design: .rounded).weight(isToday ? .bold : .medium)).monospacedDigit()
                .foregroundStyle(isToday ? Palette.onInk : (items.isEmpty ? Palette.faint : Palette.ink))
                .frame(width: 20, height: 20)
                .background(Circle().fill(isToday ? Palette.ink : .clear))
        }
        .frame(maxWidth: .infinity)
    }
}


/// Значки платежей дня: один — один значок, два — оба внахлёст, больше — первый и счётчик «+N».
struct SubStack: View {
    let items: [RecurringPayment]
    var size: CGFloat = 24

    var body: some View {
        HStack(spacing: -size * 0.38) {
            if let first = items.first { SubIcon(first, size: size).zIndex(2) }
            if items.count == 2 {
                SubIcon(items[1], size: size)
                    .overlay(Circle().strokeBorder(.cutout, lineWidth: 1.5).padding(-0.75))
                    .zIndex(1)
            } else if items.count > 2 {
                Text(verbatim: "+\(items.count - 1)")
                    .font(.system(size: size * 0.42, weight: .bold, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Palette.ink)
                    .frame(width: size, height: size)
                    .background(Circle().fill(Palette.cardHi))
                    .overlay(Circle().strokeBorder(.cutout, lineWidth: 1.5).padding(-0.75))
                    .zIndex(1)
            }
        }
        .accessibilityHidden(true)
    }
}
