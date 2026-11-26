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
        if let smart, smartFor == text { return smart }
        return PhraseParser.parse(text).map { PhraseItem(text: $0.text, amount: $0.amount, currency: $0.currency, categoryID: d.matchCategory($0.text)?.id) }
    }

    var body: some View {
        let d = store.data
        let items = items(d)
        let usedAI = smart != nil && smartFor == text
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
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
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(voice.isRecording ? .white : .black)
                            .frame(width: 46, height: 46)
                            .background(Circle().fill(voice.isRecording ? Palette.coral : Palette.accent))
                            .scaleEffect(1 + voice.level * 0.25)
                            .animation(.easeOut(duration: 0.1), value: voice.level)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel(voice.isRecording ? String(localized: "Остановить запись") : String(localized: "Сказать голосом"))
                }
                .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.card))

                if let e = voice.error {
                    Label(e, systemImage: "mic.slash.fill").font(.caption).foregroundStyle(Palette.amber)
                }

                if items.isEmpty && thinking {
                    VStack(spacing: 12) {
                        ForEach(0..<2, id: \.self) { _ in SkeletonRow() }
                    }
                    .card(padding: 14, radius: 22)
                    .transition(.opacity)
                } else if items.isEmpty {
                    Text(String(localized: "Напишите или нажмите 🎙 и скажите как другу. Несколько трат — через «и» или запятую. Голос распознаётся на iPhone."))
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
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
                    VStack(spacing: 10) {
                        ForEach(items, id: \.self) { item in
                            let c = d.category(item.categoryID)
                            let cur = item.currency ?? d.defaultAccount?.currency ?? d.base
                            HStack(spacing: 12) {
                                CategoryIcon(symbol: c?.symbol ?? "questionmark", color: Color(hex: c?.colorHex ?? 0x6B7280), size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.text.isEmpty ? String(localized: "Трата") : item.text.capitalizedFirst)
                                    Text(c?.name ?? String(localized: "Без категории")).font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(Money.format(item.amount, cur)).font(.system(.body, design: .rounded).weight(.semibold))
                            }
                            .shimmer(thinking)
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        if thinking || usedAI {
                            HStack(spacing: 6) {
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
            .padding(20)
            .animation(.snappy, value: items)
            .background(Palette.bg)
            .navigationTitle(String(localized: "Запись фразой"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") } } }
            .onAppear {
                if startVoice { voice.toggle() } else { focused = true }
            }
            .onChange(of: voice.text) { _, t in if !t.isEmpty { text = t } }
            .onDisappear { voice.stop() }
            .task(id: text) { await refine(d) }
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
        store.change { data in
            for p in items {
                let acc = data.defaultAccount
                let cur = p.currency ?? acc?.currency ?? data.base
                data.add(Txn(kind: .expense, amount: p.amount, currency: cur, accountID: acc?.id, categoryID: p.categoryID ?? data.matchCategory(p.text)?.id,
                             note: p.text.capitalizedFirst, source: .text))
            }
        }
        store.show(items.count > 1 ? String(localized: "Записано \(items.count) \(plural(items.count, String(localized: "трата"), String(localized: "траты"), String(localized: "трат")))") : String(localized: "Записано"))
        dismiss()
    }
}
