import SwiftUI
import PhotosUI
import Vision
import VisionKit

// MARK: - Данные: какие покупки относятся к карте и сколько она сэкономила

struct LoyaltyGain {
    var exact = 0.0
    var estimated = 0.0
    var total: Double { exact + estimated }
    /// Есть примерная часть — показываем со знаком «≈».
    func text(_ cur: String) -> String { (estimated > 0.005 ? "≈ " : "") + Money.format(total, cur) }
}

extension LoyaltyCard {
    /// Примерная скидка по обычному проценту карты: цена была amount / (1 − p).
    func estimate(_ t: Txn) -> Double? {
        guard let p = percent, p > 0, p < 100 else { return nil }
        return t.amount / (1 - p / 100) - t.amount
    }

    /// Покупка сделана в магазине этой карты.
    func matches(_ t: Txn) -> Bool {
        guard t.kind == .expense, !t.merchant.isEmpty else { return false }
        let m = t.merchant.lowercased()
        let keys = merchants.isEmpty ? [name] : merchants
        return keys.contains { k in
            let k = k.lowercased().trimmingCharacters(in: .whitespaces)
            return !k.isEmpty && (m.contains(k) || k.contains(m))
        }
    }
}

extension AppData {
    func loyaltyTxns(_ c: LoyaltyCard, in range: DateInterval? = nil) -> [Txn] {
        txns.filter { c.matches($0) && (range?.contains($0.date) ?? true) }.sorted { $0.date > $1.date }
    }

    /// Выгода: точная (из чека или отмеченная) плюс примерная по обычному проценту карты.
    func loyaltyGain(_ c: LoyaltyCard? = nil, in range: DateInterval) -> LoyaltyGain {
        var g = LoyaltyGain()
        for t in txns where range.contains(t.date) {
            guard let card = c.flatMap({ $0.matches(t) ? $0 : nil }) ?? (c == nil ? loyaltyCard(for: t) : nil) else { continue }
            if let s = t.loyaltySaved { g.exact += convert(s, from: t.currency, to: base) }
            else if let e = card.estimate(t) { g.estimated += convert(e, from: t.currency, to: base) }
        }
        return g
    }

    func loyaltyCard(for t: Txn) -> LoyaltyCard? { loyaltyCards.first { $0.matches(t) } }

    /// Магазин, где вы часто тратите, а карты нет: за последние 3 месяца, от трёх покупок.
    var loyaltySuggestion: MerchantSum? {
        let from = Cal.current.date(byAdding: .month, value: -3, to: Date()) ?? Date()
        return merchants(in: DateInterval(start: from, end: Date()))
            // Только магазины: у кафе и такси карт обычно нет.
            .filter { m in ["food", "shop", "home", "health", "kids", "beauty"].contains { (m.categoryID ?? "").hasPrefix($0) } }
            .filter { m in m.count >= 3 && !loyaltyCards.contains { $0.matches(Txn(kind: .expense, amount: 0, currency: base, accountID: nil, merchant: m.name)) } }
            .filter { m in !(recurring.contains { $0.name.lowercased() == m.name.lowercased() }) }
            .max { $0.total < $1.total }
    }
}

// MARK: - Карта как в кошельке

struct LoyaltyCardFace: View {
    var card: LoyaltyCard
    var saved: LoyaltyGain?
    var currency: String
    var compact = false

    var body: some View {
        let tint = Color(hex: card.colorHex)
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: compact ? DS.rXL : DS.r2XL, style: .continuous)
                .fill(LinearGradient(colors: [tint.mix(with: .white, by: 0.18), tint, tint.mix(with: .black, by: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing))
            // Мягкий блик и крупная буква — узнаётся издалека.
            Text(String(card.name.prefix(1)).uppercased())
                .font(.system(size: compact ? 90 : 170, weight: .black, design: .rounded))
                .foregroundStyle(.white.opacity(0.12))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .offset(x: compact ? 8 : 16, y: compact ? 22 : 40)
                .clipped()
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(card.name).font(.system(compact ? .headline : .title2, design: .rounded).weight(.bold)).lineLimit(1)
                Spacer(minLength: 0)
                if let saved, saved.total > 0.005 {
                    Text(String(localized: "Сэкономлено")).font(.caption2.weight(.semibold)).opacity(0.75)
                    Text(saved.text(currency)).font(.system(compact ? .subheadline : .title3, design: .rounded).weight(.semibold)).monospacedDigit()
                } else {
                    Text("•••• " + String(card.code.suffix(4))).font(.caption.monospaced()).opacity(0.8)
                }
            }
            .foregroundStyle(.white)
            .padding(compact ? DS.s14 : DS.s20)
        }
        .aspectRatio(1.586, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: compact ? DS.rXL : DS.r2XL, style: .continuous))
        .shadow(color: tint.opacity(0.35), radius: compact ? 10 : 20, y: compact ? 6 : 12)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Раздел

struct LoyaltyView: View {
    @Environment(SpendStore.self) private var store
    @State private var open: LoyaltyCard?
    @State private var editing: LoyaltyCard?
    @State private var isNew = false
    @State private var txnPreview: Txn?

    var body: some View {
        let d = store.data
        let year = Period.year.interval(containing: Date())
        let month = DateInterval(start: Cal.current.date(byAdding: .day, value: -30, to: Date()) ?? Date(), end: Date())
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s16) {
                if !d.loyaltyCards.isEmpty {
                    hero(d, year: d.loyaltyGain(in: year), month: d.loyaltyGain(in: month))
                }
                if let s = d.loyaltySuggestion { suggestion(d, s) }
                if d.loyaltyCards.isEmpty {
                    EmptyState(symbol: "creditcard.and.123", title: String(localized: "Карты лояльности"),
                               subtitle: String(localized: "Штрихкод под рукой на кассе, а Embera посчитает, сколько каждая карта экономит."),
                               button: String(localized: "Добавить карту")) { new(nil) }
                } else {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.s12), GridItem(.flexible(), spacing: DS.s12)], spacing: DS.s12) {
                        ForEach(sorted(d)) { c in
                            Button { open = c } label: { LoyaltyCardFace(card: c, saved: d.loyaltyGain(c, in: month), currency: d.base, compact: true) }
                                .buttonStyle(PressStyle())
                                .contextMenu {
                                    Button { editing = c; isNew = false } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                                }
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s16)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !d.loyaltyCards.isEmpty {
                FloatBar {
                    Button { new(nil) } label: {
                        Label(String(localized: "Добавить карту"), systemImage: "plus")
                            .font(.system(.headline, design: .rounded)).foregroundStyle(Palette.onControl)
                            .padding(.horizontal, DS.s24).frame(minHeight: DS.controlL)
                            .background(Palette.control, in: Capsule())
                            .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                    }
                    .buttonStyle(PressStyle())
                    }
            }
        }
        .backdrop(Palette.magenta)
        .navigationTitle(String(localized: "Карты лояльности"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $open) { c in
            LoyaltyDetailSheet(id: c.id) { card in
                open = nil
                Task { try? await Task.sleep(for: .milliseconds(350)); isNew = false; editing = card }
            }
            .environment(store)
        }
        .sheet(item: $editing) { c in LoyaltyEditor(card: c, isNew: isNew).environment(store) }
        .sheet(item: $txnPreview) { t in TxnDetailSheet(id: t.id).environment(store) }
        .task {
            #if DEBUG
            switch DebugFlags.value("-loyalty") {
            case "detail": try? await Task.sleep(for: .milliseconds(700)); open = d.loyaltyCards.first
            case "edit": try? await Task.sleep(for: .milliseconds(700)); isNew = false; editing = d.loyaltyCards.first
            case "new": try? await Task.sleep(for: .milliseconds(700)); new(d.loyaltySuggestion?.name)
            case "txn": try? await Task.sleep(for: .milliseconds(700)); txnPreview = d.txns.filter { t in t.loyaltySaved != nil }.max { $0.date < $1.date }
            default: break
            }
            #endif
        }
    }

    /// Недавно показанные — первыми: у кассы нужная карта сверху.
    private func sorted(_ d: AppData) -> [LoyaltyCard] {
        d.loyaltyCards.sorted { ($0.lastShown ?? .distantPast) > ($1.lastShown ?? .distantPast) }
    }

    private func new(_ merchant: String?) {
        isNew = true
        editing = LoyaltyCard(name: merchant ?? "", code: "", colorHex: Palette.swatches.randomElement() ?? 0xF97316,
                              merchants: merchant.map { [$0] } ?? [])
    }

    private func hero(_ d: AppData, year: LoyaltyGain, month: LoyaltyGain) -> some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            Text(String(localized: "Сэкономлено по картам в этом году")).font(.subheadline).foregroundStyle(Palette.muted)
            Text(year.text(d.base))
                .font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                .foregroundStyle(Palette.income)
                .contentTransition(.numericText())
            HStack(spacing: DS.s12) {
                chip(String(localized: "За 30 дней"), month.text(d.base))
                chip(String(localized: "Карт"), "\(d.loyaltyCards.count)")
            }
            if year.estimated > 0.005 {
                Text(String(localized: "≈ — примерно: где скидка не отмечена, считаем по обычному проценту карты."))
                    .font(.caption).foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: Palette.amber)
    }

    private func chip(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(Palette.muted)
            Text(value).font(.subheadline.weight(.semibold)).monospacedDigit()
        }
        .padding(.horizontal, DS.s12).padding(.vertical, DS.s8)
        .background(RoundedRectangle(cornerRadius: DS.rM, style: .continuous).fill(Palette.ink.opacity(0.06)))
    }

    private func suggestion(_ d: AppData, _ s: MerchantSum) -> some View {
        HStack(alignment: .top, spacing: DS.s12) {
            Image(systemName: "sparkles").font(.title3).foregroundStyle(Palette.amber)
            VStack(alignment: .leading, spacing: DS.s6) {
                Text(String(localized: "Часто бываете в «\(s.name)»")).font(.headline)
                Text(String(localized: "\(Money.format(s.total, d.base)) за 3 месяца, покупок: \(s.count). Если у магазина есть карта, добавьте её — Embera начнёт считать выгоду."))
                    .font(.subheadline).foregroundStyle(Palette.muted)
                Button(String(localized: "Добавить карту «\(s.name)»")) { new(s.name) }
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
                    .padding(.top, DS.s2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Карта на кассе

struct LoyaltyDetailSheet: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    var onEdit: (LoyaltyCard) -> Void
    @State private var brightness: CGFloat?

    private var screen: UIScreen? { (UIApplication.shared.connectedScenes.first as? UIWindowScene)?.screen }

    var body: some View {
        let d = store.data
        if let c = d.loyaltyCards.first(where: { $0.id == id }) {
            let year = Period.year.interval(containing: Date())
            let month = DateInterval(start: Cal.current.date(byAdding: .day, value: -30, to: Date()) ?? Date(), end: Date())
            let recent = d.loyaltyTxns(c).prefix(5)
            NavigationStack {
                ScrollView {
                    VStack(spacing: DS.s16) {
                        LoyaltyCardFace(card: c, saved: nil, currency: d.base)
                        // Белая плашка: сканер на кассе читает код при любой теме.
                        VStack(spacing: DS.s10) {
                            BarcodeView(code: c.code, format: c.format)
                            Text(spaced(c.code)).font(.system(.body, design: .monospaced).weight(.semibold)).foregroundStyle(.black)
                                .textSelection(.enabled)
                        }
                        .padding(DS.s20)
                        .frame(maxWidth: .infinity)
                        .background(RoundedRectangle(cornerRadius: DS.r2XL, style: .continuous).fill(.white))
                        .accessibilityLabel(Text(String(localized: "Код карты \(c.code)")))

                        HStack(spacing: DS.s12) {
                            stat(String(localized: "За 30 дней"), d.loyaltyGain(c, in: month), d.base)
                            stat(String(localized: "За год"), d.loyaltyGain(c, in: year), d.base)
                        }
                        if !recent.isEmpty {
                            VStack(alignment: .leading, spacing: DS.s12) {
                                Text(String(localized: "Покупки по карте")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                                ForEach(Array(recent)) { t in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(t.merchant).lineLimit(1)
                                            Text(DayFormat.dayMonth(t.date)).font(.caption).foregroundStyle(Palette.muted)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(Money.format(t.amount, t.currency)).monospacedDigit()
                                            if let s = t.loyaltySaved, s > 0 {
                                                Text("−" + Money.format(s, t.currency)).font(.caption.weight(.semibold)).foregroundStyle(Palette.income).monospacedDigit()
                                            } else if let e = c.estimate(t) {
                                                Text("≈ −" + Money.format(e, t.currency)).font(.caption).foregroundStyle(Palette.muted).monospacedDigit()
                                            }
                                        }
                                    }
                                }
                            }
                            .card()
                        }
                        if let n = c.note, !n.isEmpty {
                            Text(n).font(.subheadline).foregroundStyle(Palette.muted).frame(maxWidth: .infinity, alignment: .leading).card()
                        }
                    }
                    .padding(DS.s16)
                }
                .backdrop(Color(hex: c.colorHex))
                .navigationTitle(c.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text(String(localized: "Закрыть"))) }
                    }
                    ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Изменить")) { onEdit(c) } }
                }
            }
            .onAppear {
                // На кассе экран должен быть ярким; после — вернём как было.
                if let s = screen { brightness = s.brightness; s.brightness = 1 }
                store.change { d in if let i = d.loyaltyCards.firstIndex(where: { $0.id == id }) { d.loyaltyCards[i].lastShown = Date() } }
            }
            .onDisappear { if let b = brightness { screen?.brightness = b } }
        }
    }

    private func spaced(_ code: String) -> String {
        guard code.count > 8, code.allSatisfy(\.isNumber) else { return code }
        return stride(from: 0, to: code.count, by: 4).map { i in
            let a = code.index(code.startIndex, offsetBy: i)
            let b = code.index(a, offsetBy: min(4, code.count - i))
            return String(code[a..<b])
        }.joined(separator: " ")
    }

    private func stat(_ title: String, _ v: LoyaltyGain, _ cur: String) -> some View {
        VStack(alignment: .leading, spacing: DS.s4) {
            Text(title).font(.caption).foregroundStyle(Palette.muted)
            Text(v.text(cur)).font(.system(.title3, design: .rounded).weight(.semibold)).monospacedDigit()
                .foregroundStyle(v.total > 0.005 ? Palette.income : Palette.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
    }
}

// MARK: - Редактор

struct LoyaltyEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var card: LoyaltyCard
    var isNew: Bool
    @State private var photo: PhotosPickerItem?
    @State private var scanning = false
    @State private var note: String?
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            SpendForm {
                Section {
                    LoyaltyCardFace(card: card.name.isEmpty ? LoyaltyCard(name: String(localized: "Новая карта"), code: card.code, colorHex: card.colorHex) : card,
                                    saved: nil, currency: store.data.base)
                        .padding(.horizontal, DS.s24).padding(.vertical, DS.s8)
                }
                .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                Section {
                    HStack(spacing: DS.s12) {
                        if DataScannerViewController.isSupported {
                            scanTile(String(localized: "Камерой"), "camera.viewfinder") { scanning = true }
                        }
                        PhotosPicker(selection: $photo, matching: .images) {
                            tileLabel(String(localized: "Из фото"), "photo.on.rectangle")
                        }
                        .buttonStyle(PressStyle())
                    }
                    .listRowBackground(Color.clear).listRowInsets(EdgeInsets())
                } footer: {
                    Text(note ?? String(localized: "Наведите камеру на штрихкод или выберите снимок карты — код и формат заполнятся сами."))
                }
                Section {
                    IconField(symbol: "storefront.fill") { TextField(String(localized: "Магазин"), text: $card.name) }
                    IconField(symbol: "barcode") { TextField(String(localized: "Номер карты"), text: $card.code) }
                        .keyboardType(.asciiCapable).textInputAutocapitalization(.never).autocorrectionDisabled()
                        // Моноширинный шрифт только у самого номера: подсказка «Номер карты» в нём шла с дырами между словами.
                        .font(card.code.isEmpty ? .body : .body.monospaced())
                        .onChange(of: card.code) { _, v in if isNew { card.format = Barcode.guess(v) } }
                    IconField(symbol: "qrcode") {
                        Picker(String(localized: "Формат"), selection: $card.format) {
                            ForEach(Barcode.formats, id: \.id) { f in Text(f.title).tag(f.id) }
                        }
                    }
                }
                Section {
                    IconField(symbol: "percent") {
                        Text(String(localized: "Обычная скидка"))
                        Spacer()
                        TextField("0", value: Binding(get: { card.percent }, set: { card.percent = ($0 ?? 0) > 0 ? min($0 ?? 0, 90) : nil }), format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 70).monospacedDigit()
                        Text(verbatim: "%").foregroundStyle(Palette.muted)
                    }
                } footer: {
                    Text(String(localized: "Для покупок, где скидка не отмечена и не найдена в чеке, выгода посчитается примерно — со знаком «≈»."))
                }
                Section {
                    // Все цвета сразу — сеткой в два ряда, без обрезанного кружка у края.
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.s8), count: 7), spacing: DS.s12) {
                        ForEach(Palette.swatches, id: \.self) { h in
                            let on = card.colorHex == h
                            Circle().fill(Color(hex: h))
                                .frame(width: 34, height: 34)
                                .overlay { if on { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(.white) } }
                                .padding(3)
                                .overlay(Circle().strokeBorder(Color(hex: h).opacity(on ? 0.9 : 0), lineWidth: 2))
                                .contentShape(Circle())
                                .onTapGesture { withAnimation(.snappy) { card.colorHex = h } }
                                .accessibilityLabel(Text(String(localized: "Цвет")))
                                .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, DS.s6)
                    .sensoryFeedback(.selection, trigger: card.colorHex)
                } header: { Text(String(localized: "Цвет")) }
                Section {
                    TextField(String(localized: "Например: Kaufland, KAUFLAND 1234"), text: Binding(
                        get: { card.merchants.joined(separator: ", ") },
                        set: { card.merchants = $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty } }))
                } header: { Text(String(localized: "Как магазин пишется в тратах")) } footer: {
                    let n = store.data.txns.filter { card.matches($0) }.count
                    Text(n > 0 ? String(localized: "Нашли покупок: \(n). По ним Embera посчитает выгоду и покажет карту в нужной трате.")
                               : String(localized: "Покупки с таким магазином Embera свяжет с картой: покажет её в трате и посчитает выгоду."))
                }
                Section(String(localized: "Заметка")) {
                    TextField(String(localized: "Например, скидки по средам"), text: Binding(get: { card.note ?? "" }, set: { card.note = $0.isEmpty ? nil : $0 }), axis: .vertical)
                }
                if !isNew {
                    Section { Button(String(localized: "Удалить карту"), role: .destructive) { confirmDelete = true } }
                }
            }
            .navigationTitle(isNew ? String(localized: "Новая карта") : card.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { save() }.fontWeight(.semibold)
                        .disabled(card.name.trimmingCharacters(in: .whitespaces).isEmpty || card.code.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: photo) { _, p in
                guard let p else { return }
                Task {
                    let data = try? await p.loadTransferable(type: Data.self)
                    let found = await LoyaltyEditor.detect(data)
                    await MainActor.run {
                        if let found { card.code = found.code; card.format = found.format; note = nil; Haptic.success() }
                        else { note = String(localized: "Не нашли штрихкод на снимке. Попробуйте фото поближе или введите номер."); Haptic.warning() }
                    }
                }
            }
            .fullScreenCover(isPresented: $scanning) {
                CardScanner { code, format in
                    card.code = code; card.format = format; scanning = false; Haptic.success()
                }
                .ignoresSafeArea()
                .overlay(alignment: .topTrailing) {
                    GlassButton(symbol: "xmark") { scanning = false }.padding(DS.s20)
                }
            }
            .confirmationDialog(String(localized: "Удалить «\(card.name)»?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(String(localized: "Удалить"), role: .destructive) {
                    let id = card.id
                    store.change { d in d.loyaltyCards.removeAll { $0.id == id } }
                    dismiss()
                }
            }
        }
    }

    private func tileLabel(_ t: String, _ symbol: String) -> some View {
        VStack(spacing: DS.s8) {
            Image(systemName: symbol).font(.title2)
            Text(t).font(.subheadline.weight(.semibold))
        }
        .foregroundStyle(Palette.ink)
        .frame(maxWidth: .infinity, minHeight: 84)
        .background(RoundedRectangle(cornerRadius: DS.rXL, style: .continuous).fill(.surface))
    }

    private func scanTile(_ t: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { tileLabel(t, symbol) }.buttonStyle(PressStyle())
    }

    private func save() {
        var c = card
        c.name = c.name.trimmingCharacters(in: .whitespaces)
        c.code = c.code.trimmingCharacters(in: .whitespaces)
        if c.merchants.isEmpty { c.merchants = [c.name] }
        store.change { d in
            if let i = d.loyaltyCards.firstIndex(where: { $0.id == c.id }) { d.loyaltyCards[i] = c } else { d.loyaltyCards.append(c) }
        }
        Haptic.success()
        store.show(isNew ? String(localized: "Карта добавлена") : String(localized: "Сохранено"))
        dismiss()
    }

    static func format(_ s: VNBarcodeSymbology) -> String {
        switch s {
        case .ean13, .upce, .ean8: return "ean13"
        case .qr: return "qr"
        case .pdf417: return "pdf417"
        case .aztec: return "aztec"
        default: return "code128"
        }
    }

    /// Штрихкод на снимке — на телефоне, без сети.
    static func detect(_ data: Data?) async -> (code: String, format: String)? {
        guard let data, let cg = UIImage(data: data)?.cgImage else { return nil }
        return await Task.detached(priority: .userInitiated) {
            let req = VNDetectBarcodesRequest()
            try? VNImageRequestHandler(cgImage: cg).perform([req])
            guard let b = req.results?.first, let s = b.payloadStringValue else { return nil }
            return (s, format(b.symbology))
        }.value
    }
}

/// Живой сканер камерой (VisionKit). На симуляторе недоступен — кнопка тогда скрыта.
struct CardScanner: UIViewControllerRepresentable {
    var onFound: (String, String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode()], qualityLevel: .balanced, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }

    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFound: onFound) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onFound: (String, String) -> Void
        var done = false
        init(onFound: @escaping (String, String) -> Void) { self.onFound = onFound }

        func dataScanner(_ scanner: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            guard !done else { return }
            for item in items {
                if case .barcode(let b) = item, let s = b.payloadStringValue {
                    done = true
                    scanner.stopScanning()
                    onFound(s, LoyaltyEditor.format(b.observation.symbology))
                    return
                }
            }
        }
    }
}
