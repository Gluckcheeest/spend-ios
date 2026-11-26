import SwiftUI

/// Ввод фразой: «кофе 4,50 и такси 12» → две траты. Работает и с диктовкой клавиатуры.
struct PhraseEntryView: View {
    @Environment(SpendStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    var startVoice = false
    @State private var text = ""
    @State private var voice = VoiceInput()
    @FocusState private var focused: Bool

    private let examples = ["кофе 4,50", "такси 12 и обед 18", "продукты 63,20 RON", "аптека 9.90"]

    var body: some View {
        let d = store.data
        let items = PhraseParser.parse(text)
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    TextField(voice.isRecording ? "Говорите…" : "Например: кофе 4,50 и такси 12", text: $text, axis: .vertical)
                        .font(.system(.title3, design: .rounded))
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
                    .accessibilityLabel(voice.isRecording ? "Остановить запись" : "Сказать голосом")
                }
                .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Palette.card))

                if let e = voice.error {
                    Label(e, systemImage: "mic.slash.fill").font(.caption).foregroundStyle(Palette.amber)
                }

                if items.isEmpty {
                    Text("Напишите или нажмите 🎙 и скажите как другу. Несколько трат — через «и» или запятую. Голос распознаётся на iPhone.")
                        .font(.subheadline).foregroundStyle(Palette.muted)
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(examples, id: \.self) { e in
                                Button { text = e } label: { Chip(title: e) }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                } else {
                    VStack(spacing: 10) {
                        ForEach(items, id: \.self) { item in
                            let c = d.matchCategory(item.text)
                            let cur = item.currency ?? d.defaultAccount?.currency ?? d.base
                            HStack(spacing: 12) {
                                CategoryIcon(symbol: c?.symbol ?? "questionmark", color: Color(hex: c?.colorHex ?? 0x6B7280), size: 40)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.text.isEmpty ? "Трата" : item.text.capitalizedFirst)
                                    Text(c?.name ?? "Без категории").font(.caption).foregroundStyle(Palette.muted)
                                }
                                Spacer()
                                Text(Money.format(item.amount, cur)).font(.system(.body, design: .rounded).weight(.semibold))
                            }
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                    }
                    .card(padding: 14, radius: 22)
                }
                Spacer(minLength: 0)
                PrimaryButton(title: items.count > 1 ? "Записать \(items.count) \(plural(items.count, "трату", "траты", "трат"))" : "Записать") { save(items) }
                    .disabled(items.isEmpty)
                    .opacity(items.isEmpty ? 0.4 : 1)
            }
            .padding(20)
            .animation(.snappy, value: items)
            .background(Palette.bg)
            .navigationTitle("Запись фразой")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") } } }
            .onAppear {
                if startVoice { voice.toggle() } else { focused = true }
            }
            .onChange(of: voice.text) { _, t in if !t.isEmpty { text = t } }
            .onDisappear { voice.stop() }
        }
        .overlay { EdgeGlow(active: voice.isRecording, level: voice.level) }
        .sensoryFeedback(.start, trigger: voice.isRecording)
    }

    private func save(_ items: [PhraseParser.Item]) {
        guard !items.isEmpty else { return }
        voice.stop()
        store.change { data in
            for p in items {
                let acc = data.defaultAccount
                let cur = p.currency ?? acc?.currency ?? data.base
                data.add(Txn(kind: .expense, amount: p.amount, currency: cur, accountID: acc?.id, categoryID: data.matchCategory(p.text)?.id,
                             note: p.text.capitalizedFirst, source: .text))
            }
        }
        store.show(items.count > 1 ? "Записано \(items.count) \(plural(items.count, "трата", "траты", "трат"))" : "Записано")
        dismiss()
    }
}
