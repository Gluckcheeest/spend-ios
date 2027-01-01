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
    @State private var history: [ChatTurn] = []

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
            VStack(spacing: 0) {
                // Подсказка дня закреплена под шапкой: не уезжает под неё и не мылится.
                todayChip(d).padding(.horizontal, DS.s20).padding(.top, DS.s4).padding(.bottom, DS.s8)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: DS.s16) {
                            // Чат: что вы написали и что записалось.
                            ForEach(history) { turn in
                                ChatTurnView(turn: turn) { undo(turn) }
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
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
                                if history.isEmpty {
                        // Подсказка одинаковая с клавиатурой и без; примеры при нехватке места прокручиваются.
                        PhraseHint()
                        // Примеры уходят за край экрана целиком, а не обрезаются посреди слова.
                        FlowLayout(spacing: DS.s8) {
                            ForEach(examples, id: \.self) { e in
                                Button { text = e } label: { Chip(title: e, symbol: "text.bubble") }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        if SmartParser.isAvailable {
                            Label(String(localized: "Фразу понимает Apple Intelligence прямо на iPhone — можно говорить свободно."), systemImage: "sparkles")
                                .font(.caption).foregroundStyle(Palette.violet)
                        }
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
                                // Касание строки записывает сразу, без кнопки «Отправить»; поправить — долгим нажатием.
                                .onTapGesture { if !thinking { save(items) } }
                                .contextMenu {
                                    Button { editing = EditRef(id: idx, item: item) } label: { Label(String(localized: "Изменить"), systemImage: "pencil") }
                                }
                                .accessibilityHint(Text(String(localized: "Записать")))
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
                                .id("draft")
                            }
                            // Якорь в самом низу: после записи лента доезжает до него сама.
                            Color.clear.frame(height: 1).id("end")
                        }
                        .padding(DS.s20)
                        .animation(.snappy, value: items)
                        .animation(.snappy, value: history.count)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    // Пока чата нет — подсказка стоит сверху и не прыгает вниз при записи голоса.
                    .defaultScrollAnchor(history.isEmpty ? .top : .bottom)
                    // Прокрутка после того, как новая карточка встала на место (иначе доезжали не до конца).
                    .onChange(of: history.count) { _, _ in scrollToEnd(proxy) }
                    .onChange(of: items.count) { _, _ in scrollToEnd(proxy) }
                    .onChange(of: focused) { _, on in if on { scrollToEnd(proxy) } }
                }
                inputBar(items)
            }
            .backdrop(Palette.violet)
            .navigationTitle(String(localized: "Запись фразой"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark").accessibilityLabel(Text("Закрыть")) } }
                if !history.isEmpty {
                    ToolbarItem(placement: .confirmationAction) { Button(String(localized: "Готово")) { dismiss() }.fontWeight(.semibold) }
                }
            }
            .onAppear {
                if startVoice { voice.toggle() } else { focused = true }
                #if DEBUG
                if DebugFlags.args.contains("-chat-demo") { seedDemo(d) }
                #endif
            }
            .onChange(of: voice.text) { _, t in if !t.isEmpty { text = t } }
            .onDisappear { voice.stop() }
            .task(id: text) { await refine(d) }
            .onChange(of: text) { _, _ in edits = [:]; personal = []; repeatOff = false }
            .sheet(item: $editing) { ref in
                PhraseItemEditor(item: ref.item) { edits[ref.id] = $0 }
                    .environment(store)
                    .presentationDetents([.medium])
                    .themedSheet(Palette.violet)
            }
        }
        .overlay { EdgeGlow(active: voice.isRecording, level: voice.level).ignoresSafeArea() }
        .haptic(.start, trigger: voice.isRecording)
    }

    /// Сверху — сколько уже потрачено сегодня и сколько можно ещё.
    private func todayChip(_ d: AppData) -> some View {
        let today = d.spent(in: Period.day.interval(containing: Date()))
        return HStack(spacing: DS.s8) {
            if let per = d.perDayAllowance {
                let left = per - today
                ProgressRing(progress: per > 0 ? min(1, today / per) : 0, lineWidth: 3, tint: left < 0 ? Palette.coral : Palette.income)
                    .frame(width: 18, height: 18)
                Text(left >= 0 ? String(localized: "Можно ещё \(Money.format(left, d.base)) сегодня") : String(localized: "Сверх дня на \(Money.format(-left, d.base))"))
            } else {
                Image(systemName: "sun.max.fill").foregroundStyle(Palette.amber)
                Text(String(localized: "Сегодня: \(Money.format(today, d.base))"))
            }
        }
        .font(.subheadline.weight(.semibold)).monospacedDigit()
        .contentTransition(.numericText())
        .padding(.horizontal, DS.s14).padding(.vertical, DS.s8)
        .background(Capsule().fill(.surface))
        .frame(maxWidth: .infinity)
        .moneyPrivacy(store.hide)
    }

    /// Строка ввода внизу, как в мессенджере: текст, голос, отправить.
    private func inputBar(_ items: [PhraseItem]) -> some View {
        HStack(alignment: .bottom, spacing: DS.s10) {
            TextField("", text: $text, axis: .vertical)
                .font(.system(.body, design: .rounded))
                .overlay(alignment: .leading) {
                    if text.isEmpty {
                        Group {
                            if voice.isRecording { Text(String(localized: "Говорите…")) }
                            else { TypingPlaceholder(phrases: examples.map { String(localized: "Например: \($0)") }) }
                        }
                        .foregroundStyle(Palette.faint)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
                .accessibilityLabel(String(localized: "Например: кофе 4,50 и такси 12"))
                .lineLimit(1...5)
                .focused($focused)
                .submitLabel(.send)
                .onSubmit { if !items.isEmpty { save(items) } }
                .padding(.horizontal, DS.s16).padding(.vertical, DS.s12)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(.surface))
            Button {
                if items.isEmpty { focused = false; voice.toggle() } else { save(items) }
            } label: {
                Image(systemName: !items.isEmpty ? "arrow.up" : voice.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(.body, weight: .bold))
                    .foregroundStyle(voice.isRecording ? .white : Palette.onControl)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(voice.isRecording ? Palette.coral : Palette.control))
                    .scaleEffect(1 + voice.level * 0.25)
                    .animation(.easeOut(duration: 0.1), value: voice.level)
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(!items.isEmpty ? String(localized: "Записать") : voice.isRecording ? String(localized: "Остановить запись") : String(localized: "Сказать голосом"))
        }
        .padding(.horizontal, DS.s16).padding(.top, DS.s10).padding(.bottom, DS.s20)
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

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            withAnimation(.snappy) { proxy.scrollTo("end", anchor: .bottom) }
        }
    }

    private func save(_ items: [PhraseItem]) {
        guard !items.isEmpty else { return }
        voice.stop()
        let every = repeatOff ? nil : Self.detectRepeat(text)
        var ids: [UUID] = []
        var lines: [ChatTurn.Line] = []
        store.change { data in
            for (i, p) in items.enumerated() {
                let acc = data.defaultAccount
                let cur = p.currency ?? acc?.currency ?? data.base
                let cat = p.categoryID ?? data.matchCategory(p.text)?.id
                var t = Txn(kind: .expense, amount: p.amount, currency: cur, accountID: acc?.id, categoryID: cat,
                            note: p.text.capitalizedFirst, source: .text)
                if data.family.enabled { t.shared = !personal.contains(i) }
                data.add(t)
                ids.append(t.id)
                let c = data.category(cat)
                lines.append(.init(title: p.text.isEmpty ? String(localized: "Трата") : p.text.capitalizedFirst, amount: p.amount, currency: cur,
                                   category: c?.name ?? String(localized: "Без категории"), symbol: c?.symbol ?? "questionmark", color: c?.colorHex ?? 0x6B7280))
                if let every {
                    data.recurring.append(RecurringPayment(name: p.text.capitalizedFirst, kind: .expense, amount: p.amount, currency: cur,
                                                           categoryID: cat, accountID: acc?.id, interval: every,
                                                           nextDate: every.next(after: Date()), isSubscription: false, autoRecord: true,
                                                           colorHex: data.category(cat)?.colorHex ?? 0x818CF8))
                }
            }
        }
        Haptic.success()
        // Остаёмся в чате: можно сразу написать следующую трату.
        withAnimation(.snappy) { history.append(ChatTurn(phrase: text, lines: lines, ids: ids, repeats: every != nil)) }
        text = ""
        smart = nil
        focused = true
    }

    private func undo(_ turn: ChatTurn) {
        store.change { d in d.txns.removeAll { turn.ids.contains($0.id) } }
        withAnimation(.snappy) { history.removeAll { $0.id == turn.id } }
        store.show(String(localized: "Отменено"))
    }

    #if DEBUG
    private func seedDemo(_ d: AppData) {
        let cafe = d.categories.first { $0.symbol.contains("cup") }
        history = [ChatTurn(phrase: String(localized: "кофе 4,50 и круассан 3"), lines: [
            .init(title: String(localized: "Кофе"), amount: 4.5, currency: d.base, category: cafe?.name ?? "", symbol: cafe?.symbol ?? "cup.and.saucer.fill", color: cafe?.colorHex ?? 0xF59E0B),
            .init(title: String(localized: "Круассан"), amount: 3, currency: d.base, category: cafe?.name ?? "", symbol: cafe?.symbol ?? "cup.and.saucer.fill", color: cafe?.colorHex ?? 0xF59E0B),
        ], ids: [], repeats: false)]
        text = String(localized: "такси 12 и обед 18")
    }
    #endif
}

/// Один обмен в чате: фраза и записанные траты.
struct ChatTurn: Identifiable {
    struct Line: Hashable { var title: String; var amount: Double; var currency: String; var category: String; var symbol: String; var color: UInt32 }
    let id = UUID()
    var phrase: String
    var lines: [Line]
    var ids: [UUID]
    var repeats: Bool
}

struct ChatTurnView: View {
    @Environment(SpendStore.self) private var store
    var turn: ChatTurn
    var onUndo: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DS.s8) {
            // Ваша фраза — справа, тёмный пузырь.
            Text(turn.phrase)
                .font(.body)
                .foregroundStyle(Palette.onControl)
                .padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                .background(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20, style: .continuous).fill(Palette.control))
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
            // Ответ — карточки записанных трат сеткой.
            VStack(alignment: .leading, spacing: DS.s10) {
                HStack {
                    Label(turn.lines.count > 1 ? String(localized: "Записал \(turn.lines.count)") : String(localized: "Записал"), systemImage: "checkmark.circle.fill")
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.income)
                    Spacer()
                    if !turn.ids.isEmpty {
                        Button(String(localized: "Отменить"), action: onUndo).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                    }
                }
                // Записанные траты — ровными строками: значок, что и категория, сумма справа.
                VStack(spacing: 0) {
                    ForEach(Array(turn.lines.enumerated()), id: \.offset) { i, l in
                        if i > 0 { Divider().overlay(Palette.ink.opacity(0.06)).padding(.leading, 48) }
                        HStack(spacing: DS.s12) {
                            CategoryIcon(symbol: l.symbol, color: Color(hex: l.color), size: 36)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                Text(l.category).font(.caption).foregroundStyle(Palette.muted).lineLimit(1)
                            }
                            Spacer(minLength: DS.s8)
                            Text(Money.format(l.amount, l.currency)).font(.system(.headline, design: .rounded)).monospacedDigit()
                                .moneyPrivacy(store.hide)
                        }
                        .padding(.vertical, DS.s8)
                    }
                }
                if turn.repeats {
                    Label(String(localized: "Добавил в регулярные платежи"), systemImage: "repeat").font(.caption).foregroundStyle(Palette.violet)
                }
            }
            .padding(DS.s14)
            .background(UnevenRoundedRectangle(topLeadingRadius: 6, bottomLeadingRadius: 22, bottomTrailingRadius: 22, topTrailingRadius: 22, style: .continuous).fill(.surface))
            .padding(.trailing, 24)
        }
        .id(turn.id)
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


/// Пустое состояние «Записи фразой»: живой значок и подсказка карточкой в стиле приложения.
private struct PhraseHint: View {
    var compact = false
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: compact ? DS.s6 : DS.s14) {
            if !compact {
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    Circle().stroke(Palette.violet.opacity(0.35 - Double(i) * 0.1), lineWidth: 1.5)
                        .frame(width: 64 + CGFloat(i) * 22, height: 64 + CGFloat(i) * 22)
                        .scaleEffect(on && !reduceMotion ? 1.08 : 0.94)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 1.6).repeatForever().delay(Double(i) * 0.25), value: on)
                }
                Circle()
                    .fill(LinearGradient(colors: [Palette.violet, Palette.magenta], startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 60, height: 60)
                    .shadow(color: Palette.violet.opacity(0.5), radius: 18, y: 6)
                Image(systemName: "waveform").font(.title2.weight(.bold)).foregroundStyle(.white)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: !reduceMotion)
            }
            .frame(height: 120)
            .accessibilityHidden(true)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            Text(String(localized: "Скажите как другу"))
                .font(.title3.weight(.bold)).foregroundStyle(Palette.ink)
            if !compact {
            Text(String(localized: "Напишите или нажмите 🎙 и скажите как другу. Несколько трат — через «и» или запятую. Голос распознаётся на iPhone."))
                .font(.subheadline).foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, compact ? DS.s2 : DS.s8)
        .onAppear { on = true }
    }
}
