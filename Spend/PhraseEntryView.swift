import SwiftUI

/// Ввод фразой: «кофе 4,50 и такси 12» → две траты.
/// На iOS 26 с Apple Intelligence фразу разбирает нейросеть на iPhone, иначе — правила.
struct PhraseEntryView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var startVoice = false
    @State private var text = ""
    @State private var voice = VoiceInput()
    @State private var smart: [PhraseItem]?
    @State private var smartFor = ""
    @State private var thinking = false
    @FocusState private var focused: Bool
    @State private var personal: Set<Int> = []
    @State private var edits: [Int: PhraseItem] = [:]
    @State private var editing: EditRef?
    @State private var repeatOff = false

    struct EditRef: Identifiable { let id: Int; var item: PhraseItem }

    /// «каждый месяц», «ежемесячно», «monthly»… → интервал повтора.
    static func stripRepeat(_ s: String) -> String {
        var r = s
        for w in ["каждый день", "ежедневно", "каждую неделю", "еженедельно", "каждый год", "ежегодно", "каждый месяц", "ежемесячно",
                  "every day", "every week", "every month", "every year", "monthly", "weekly", "yearly", "daily", "lunar"] {
            r = r.replacingOccurrences(of: w, with: "", options: .caseInsensitive)
        }
        return r.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    static func detectRepeat(_ s: String) -> RepeatInterval? {
        let t = s.lowercased()
        let table: [(RepeatInterval, [String])] = [
            (.daily, ["каждый день", "ежедневно", "every day", "daily", "щодня", "chaque jour", "cada día", "zilnic", "күн сайын"]),
            (.weekly, ["каждую неделю", "еженедельно", "every week", "weekly", "щотижня", "chaque semaine", "cada semana", "săptămânal", "апта сайын"]),
            (.yearly, ["каждый год", "ежегодно", "every year", "yearly", "annually", "щороку", "chaque année", "cada año", "anual", "жыл сайын"]),
            (.monthly, ["каждый месяц", "ежемесячно", "every month", "monthly", "щомісяця", "chaque mois", "mensuel", "cada mes", "mensual", "lunar", "ай сайын"]),
        ]
        for (i, words) in table where words.contains(where: { t.contains($0) }) { return i }
        return nil
    }

    struct PhraseItem: Hashable {
        var text: String
        var amount: Double
        var currency: String?
        var categoryID: String?
    }

    private var examples: [String] {
        [String(localized: "кофе 4,50"), String(localized: "такси 12 и обед 18"), String(localized: "продукты 63,20 RON"), String(localized: "аптека 9.90")]
    }

    /// Правила дают ответ мгновенно; ответ нейросети заменяет его, когда готов.
    private func items(_ d: AppData) -> [PhraseItem] {
        let base: [PhraseItem]
        if let smart, smartFor == text { base = smart }
        else { base = PhraseParser.parse(text).map { PhraseItem(text: $0.text, amount: $0.amount, currency: $0.currency, categoryID: d.matchCategory($0.text)?.id) } }
        return base.enumerated().map { i, p in
            var x = edits[i] ?? p
            x.text = Self.stripRepeat(x.text)
            return x
        }
    }

    var body: some View {
        let d = store.data
        let items = items(d)
        let usedAI = smart != nil && smartFor == text
        NavigationStack {
            VStack(alignment: .leading, spacing: DS.s16) {
                HStack(alignment: .center, spacing: DS.s12) {
                    TextField("", text: $text, axis: .vertical)
                        .font(.system(.title3, design: .rounded))
                        .overlay(alignment: .leading) {
                            if text.isEmpty {
                                Group {
                                    if voice.isRecording { Text(String(localized: "Говорите…")) }
                                    else { TypingPlaceholder(phrases: examples.map { String(localized: "Например: \($0)") }) }
                                }
                                .font(.system(.title3, design: .rounded))
                                .foregroundStyle(Palette.faint)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                            }
                        }
                        .accessibilityLabel(String(localized: "Например: кофе 4,50 и такси 12"))
                        .lineLimit(1...4)
                        .focused($focused)
                        .submitLabel(.done)
                        .onSubmit { if !items.isEmpty { save(items) } }
                    Button {
                        focused = false
                        voice.toggle()
                    } label: {
                        Image(systemName: voice.isRecording ? "stop.fill" : "mic.fill")
                            .font(.system(.body, weight: .bold))
                            .foregroundStyle(voice.isRecording ? .white : Palette.onControl)
                            .frame(width: DS.iconL, height: DS.iconL)
                            .background(Circle().fill(voice.isRecording ? Palette.coral : Palette.control))
                            .scaleEffect(1 + voice.level * 0.25)
                            .animation(.easeOut(duration: 0.1), value: voice.level)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(voice.isRecording ? String(localized: "Остановить запись") : String(localized: "Сказать голосом"))
                }
                .padding(.leading, DS.s20).padding(.trailing, DS.s8).padding(.vertical, DS.s8)
                .background(RoundedRectangle(cornerRadius: DS.rCard, style: .continuous).fill(Palette.card))

                if let e = voice.error {
                    Label(e, systemImage: "mic.slash.fill").font(.caption).foregroundStyle(Palette.amber)
                }

                if items.isEmpty && thinking {
                    VStack(spacing: DS.s12) {
                        ForEach(0..<2, id: \.self) { _ in SkeletonRow() }
                    }
                    .card(padding: 14, radius: 22)
                    .transition(.opacity)
                } else if items.isEmpty {
                    Text(String(localized: "Напишите или нажмите 🎙 и скажите как другу. Несколько трат — через «и» или запятую. Голос распознаётся на iPhone."))
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    ScrollView(.horizontal) {
                        HStack(spacing: DS.s8) {
                            ForEach(examples, id: \.self) { e in
                                Button { text = e } label: { Chip(title: e) }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    if SmartParser.isAvailable {
                        Label(String(localized: "Фразу понимает Apple Intelligence прямо на iPhone — можно говорить свободно."), systemImage: "sparkles")
                            .font(.caption).foregroundStyle(Palette.violet)
                    }
                } else {
                    VStack(spacing: DS.s10) {
                        ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                            let c = d.category(item.categoryID)
                            let cur = item.currency ?? d.defaultAccount?.currency ?? d.base
                            HStack(spacing: DS.s12) {
                                CategoryIcon(symbol: c?.symbol ?? "questionmark", color: Color(hex: c?.colorHex ?? 0x6B7280), size: DS.iconML)
                                VStack(alignment: .leading, spacing: DS.s2) {
                                    Text(item.text.isEmpty ? String(localized: "Трата") : item.text.capitalizedFirst)
                                    Text(c?.name ?? String(localized: "Без категории")).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(Money.format(item.amount, cur)).font(.system(.body, design: .rounded).weight(.semibold))
                                if d.family.enabled {
                                    Button {
                                        if personal.contains(idx) { personal.remove(idx) } else { personal.insert(idx) }
                                    } label: {
                                        Image(systemName: personal.contains(idx) ? "person.fill" : "person.2.fill")
                                            .font(.footnote.weight(.bold))
                                            .foregroundStyle(personal.contains(idx) ? Palette.muted : Palette.violet)
                                            .frame(width: DS.iconS, height: DS.iconS).background(Circle().fill(Palette.ink.opacity(0.06)))
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(personal.contains(idx) ? String(localized: "Личная") : String(localized: "Общая с семьёй"))
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { editing = EditRef(id: idx, item: item) }
                            .shimmer(thinking)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        if let every = Self.detectRepeat(text) {
                            Button { repeatOff.toggle() } label: {
                                Chip(title: repeatOff ? String(localized: "Без повтора") : String(localized: "Повторять: \(every.title.lowercased())"),
                                     symbol: "repeat", active: !repeatOff, tint: Palette.violet)
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if thinking || usedAI {
                            HStack(spacing: DS.s6) {
                                if thinking { ProgressView().controlSize(.mini) } else { Image(systemName: "sparkles") }
                                Text(thinking ? String(localized: "Уточняю…") : String(localized: "Разобрано Apple Intelligence на iPhone"))
                            }
                            .font(.caption2.weight(.semibold)).foregroundStyle(Palette.violet)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        }
                    }
                    .card(padding: 14, radius: 22)
                }
                Spacer(minLength: 0)
                PrimaryButton(title: items.count > 1 ? String(localized: "Записать \(items.count) \(plural(items.count, String(localized: "трату"), String(localized: "траты"), String(localized: "трат")))") : String(localized: "Записать")) { save(items) }
                    .disabled(items.isEmpty)
                    .opacity(items.isEmpty ? 0.4 : 1)
            }
            .padding(DS.s20)
            .animation(.snappy, value: items)
            .background(Palette.bg)
            .navigationTitle(String(localized: "Запись фразой"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } } }
            .onAppear {
                if startVoice { voice.toggle() } else { focused = true }
            }
            .onChange(of: voice.text) { _, t in if !t.isEmpty { text = t } }
            .onDisappear { voice.stop() }
            .task(id: text) { await refine(d) }
            .onChange(of: text) { _, _ in edits = [:]; personal = []; repeatOff = false }
            .sheet(item: $editing) { ref in
                PhraseItemEditor(item: ref.item) { edits[ref.id] = $0 }
                    .environment(store)
                    .presentationDetents([.medium])
            }
        }
        .overlay { EdgeGlow(active: voice.isRecording, level: voice.level) }
        .haptic(.start, trigger: voice.isRecording)
    }

    /// Через паузу в наборе отдаём фразу нейросети на iPhone.
    private func refine(_ d: AppData) async {
        let phrase = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard SmartParser.isAvailable, phrase.count >= 3, phrase.contains(where: { $0.isNumber || $0.isLetter }) else { return }
        try? await Task.sleep(for: .milliseconds(voice.isRecording ? 1200 : 700))
        guard !Task.isCancelled else { return }
        thinking = true
        defer { thinking = false }
        let names = d.categories.filter { $0.kind == .expense }.map(\.name)
        guard let result = await SmartParser.parse(phrase, categories: names, baseCurrency: d.base), !Task.isCancelled else { return }
        smart = result.map { r in
            let byName = r.categoryName.flatMap { n in d.categories.first { $0.name.lowercased() == n.lowercased() }?.id }
            return PhraseItem(text: r.text, amount: r.amount, currency: r.currency, categoryID: byName ?? d.matchCategory(r.text)?.id)
        }
        smartFor = text
    }

    private func save(_ items: [PhraseItem]) {
        guard !items.isEmpty else { return }
        voice.stop()
        let every = repeatOff ? nil : Self.detectRepeat(text)
        store.change { data in
            for (i, p) in items.enumerated() {
                let acc = data.defaultAccount
                let cur = p.currency ?? acc?.currency ?? data.base
                let cat = p.categoryID ?? data.matchCategory(p.text)?.id
                var t = Txn(kind: .expense, amount: p.amount, currency: cur, accountID: acc?.id, categoryID: cat,
                            note: p.text.capitalizedFirst, source: .text)
                if data.family.enabled { t.shared = !personal.contains(i) }
                data.add(t)
                if let every {
                    data.recurring.append(RecurringPayment(name: p.text.capitalizedFirst, kind: .expense, amount: p.amount, currency: cur,
                                                           categoryID: cat, accountID: acc?.id, interval: every,
                                                           nextDate: every.next(after: Date()), isSubscription: false, autoRecord: true,
                                                           colorHex: data.category(cat)?.colorHex ?? 0x818CF8))
                }
            }
        }
        store.show(items.count > 1 ? String(localized: "Записано \(items.count) \(plural(items.count, String(localized: "трата"), String(localized: "траты"), String(localized: "трат")))") : String(localized: "Записано"))
        dismiss()
    }
}

/// Правка одной позиции из фразы.
private struct PhraseItemEditor: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State var item: PhraseEntryView.PhraseItem
    var onDone: (PhraseEntryView.PhraseItem) -> Void
    @State private var amount: Double?
    @State private var picking = false

    var body: some View {
        let d = store.data
        let c = d.category(item.categoryID)
        NavigationStack {
            SpendForm {
                Section {
                    TextField(String(localized: "Название"), text: $item.text)
                    AmountField(placeholder: "0", value: $amount, currency: item.currency ?? d.base)
                    Button { picking = true } label: {
                        HStack {
                            CategoryIcon(symbol: c?.symbol ?? "questionmark", color: Color(hex: c?.colorHex ?? 0x6B7280), size: DS.iconS)
                            Text(c?.name ?? String(localized: "Без категории")).foregroundStyle(Palette.ink)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(Palette.faint)
                        }
                    }
                }
            }
            .navigationTitle(String(localized: "Позиция"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(String(localized: "Отмена")) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(String(localized: "Готово")) { item.amount = amount ?? item.amount; onDone(item); dismiss() }.bold()
                }
            }
            .onAppear { amount = item.amount }
            .confirmationDialog(String(localized: "Категория"), isPresented: $picking) {
                ForEach(d.categories.filter { $0.kind == .expense && $0.parentID == nil }.prefix(12)) { cat in
                    Button(cat.name) { item.categoryID = cat.id }
                }
            }
        }
    }
}
