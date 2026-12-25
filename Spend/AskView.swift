import Charts
import SwiftUI

// MARK: - «Спросить Spend»: вопрос словами → точный ответ из ваших операций

struct AskView: View {
    @Environment(SpendStore.self) private var store
    var initial: String? = nil

    @State private var text = ""
    @State private var answers: [AskAnswer] = []
    @State private var thinking: String?
    @State private var glow = 0
    @FocusState private var focused: Bool

    var body: some View {
        let d = store.data
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: DS.s16) {
                    intro(d).entrance(0)
                    ForEach(answers) { a in
                        AskAnswerCard(answer: a) { ask($0) }
                            .id(a.id)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                    if let thinking { ThinkingCard(question: thinking).id("thinking") }
                    if !answers.isEmpty { suggestionsRow(d, compact: true) }
                    Color.clear.frame(height: 1).id("end")
                }
                .padding(.horizontal, DS.s16).padding(.bottom, DS.s16)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: answers.count) { _, _ in withAnimation(DS.Motion.move) { proxy.scrollTo("end", anchor: .bottom) } }
            .onChange(of: thinking) { _, t in if t != nil { withAnimation(DS.Motion.move) { proxy.scrollTo("end", anchor: .bottom) } } }
        }
        .backdrop(Palette.violet)
        .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
        .navigationTitle(String(localized: "Спросить Embera"))
        .navigationBarTitleDisplayMode(.inline)
        .haptic(.impact(weight: .light), trigger: glow)
        .task {
            if let initial, answers.isEmpty { ask(initial) }
            #if DEBUG
            if let q = DebugFlags.value("-ask"), answers.isEmpty {
                for part in q.split(separator: "|") { await run(String(part)) }
            }
            #endif
        }
    }

    // MARK: Начало

    @ViewBuilder private func intro(_ d: AppData) -> some View {
        if answers.isEmpty && thinking == nil {
            VStack(alignment: .leading, spacing: DS.s14) {
                ZStack {
                    Circle().fill(Palette.violet.opacity(0.35)).frame(width: 120, height: 120).blur(radius: 36)
                    Image(systemName: "sparkles").font(.system(size: 40, weight: .semibold)).foregroundStyle(Palette.ink)
                        .symbolEffect(.breathe, options: .nonRepeating)
                }
                .frame(maxWidth: .infinity).padding(.top, DS.s12)
                Text(String(localized: "Спросите про свои деньги"))
                    .font(.system(.title2, design: .rounded).weight(.bold)).frame(maxWidth: .infinity)
                Text(String(localized: "Ответ считает Embera по вашим операциям — прямо на iPhone, без интернета. Цифры точные, не догадки."))
                    .font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center).frame(maxWidth: .infinity)
                HStack(spacing: DS.s6) {
                    Image(systemName: AskEngine.modelAvailable ? "apple.intelligence" : "text.magnifyingglass")
                    Text(AskEngine.modelAvailable ? String(localized: "Вопрос понимает нейросеть Apple на iPhone")
                                                  : String(localized: "Понимает вопросы о суммах, категориях, магазинах и периодах"))
                }
                .font(.caption).foregroundStyle(Palette.faint).frame(maxWidth: .infinity)
                suggestionsRow(d, compact: false).padding(.top, DS.s8)
            }
        }
    }

    private func suggestionsRow(_ d: AppData, compact: Bool) -> some View {
        let list = AskEngine.suggestions(d)
        return VStack(alignment: .leading, spacing: DS.s8) {
            if !compact { Eyebrow(String(localized: "Например"), tint: Palette.violet) }
            FlowLayout(spacing: DS.s8) {
                ForEach(compact ? Array(list.prefix(3)) : list, id: \.self) { s in
                    Button { ask(s) } label: {
                        Text(s).font(.subheadline).foregroundStyle(Palette.ink).multilineTextAlignment(.leading)
                            .padding(.horizontal, DS.s14).padding(.vertical, DS.s10)
                            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Palette.ink.opacity(0.07)))
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    // MARK: Ввод

    private var inputBar: some View {
        HStack(spacing: DS.s10) {
            TextField(String(localized: "Сколько я трачу на кафе по выходным?"), text: $text, axis: .vertical)
                .lineLimit(1...3)
                .focused($focused)
                .submitLabel(.send)
                .onSubmit { send() }
                .padding(.horizontal, DS.s16).padding(.vertical, DS.s12)
                .background(Capsule().fill(Palette.ink.opacity(0.08)))
            Button { send() } label: {
                Image(systemName: "arrow.up").font(.system(size: 18, weight: .bold)).foregroundStyle(Palette.onControl)
                    .frame(width: 46, height: 46).background(Circle().fill(Palette.control))
            }
            .buttonStyle(PressStyle())
            .disabled(text.trimmingCharacters(in: .whitespaces).count < 3 || thinking != nil)
            .opacity(text.trimmingCharacters(in: .whitespaces).count < 3 ? 0.4 : 1)
            .accessibilityLabel(String(localized: "Спросить"))
        }
        .padding(.horizontal, DS.s16).padding(.top, DS.s10).padding(.bottom, DS.s8)
        .background(LinearGradient(stops: [.init(color: Palette.bg.opacity(0), location: 0), .init(color: Palette.bg, location: 0.3)], startPoint: .top, endPoint: .bottom))
    }

    private func send() {
        let q = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3, thinking == nil else { return }
        text = ""
        ask(q)
    }

    private func ask(_ q: String) { Task { await run(q) } }

    private func run(_ q: String) async {
        withAnimation(DS.Motion.move) { thinking = q }
        let started = Date()
        let a = await AskEngine.ask(q, data: store.data)
        // Короткая пауза, чтобы ответ не «прыгал» — свет двигается только на событие ответа.
        let wait = 0.45 - Date().timeIntervalSince(started)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        withAnimation(DS.Motion.move) {
            thinking = nil
            answers.append(a)
        }
        glow += 1
    }
}

// MARK: - Карточка ответа

struct AskAnswerCard: View {
    @Environment(SpendStore.self) private var store
    let answer: AskAnswer
    var onAsk: (String) -> Void

    var body: some View {
        let d = store.data
        let a = answer
        let tint = Color(hex: a.tint)
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack(alignment: .top, spacing: DS.s8) {
                Image(systemName: "text.bubble.fill").font(.caption).foregroundStyle(Palette.muted).padding(.top, 2)
                Text(a.question).font(.subheadline).foregroundStyle(Palette.muted)
            }
            if a.understood {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s6) {
                        ForEach(a.chips, id: \.self) { c in
                            Text(c).font(.caption.weight(.medium)).foregroundStyle(Palette.ink.opacity(0.8))
                                .padding(.horizontal, DS.s10).padding(.vertical, DS.s6)
                                .background(Capsule().fill(Palette.ink.opacity(0.07)))
                        }
                    }
                }
                Text(a.headline).font(.system(.headline, design: .rounded)).foregroundStyle(Palette.ink)
                if let amount = a.amount {
                    BigAmount(value: amount, currency: d.base, size: 40).moneyPrivacy(store.hide)
                } else if let c = a.count {
                    Text("\(c)").font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                }
                if let delta = a.delta {
                    HStack(spacing: DS.s8) {
                        StatusPill(text: (delta >= 0 ? "+" : "−") + abs(delta).formatted(.percent.precision(.fractionLength(0))),
                                   tint: delta > 0.05 ? Palette.coral : delta < -0.05 ? Palette.income : Palette.muted)
                        if let l = a.deltaLabel { Text(l).font(.caption).foregroundStyle(Palette.muted).moneyPrivacy(store.hide) }
                    }
                }
                Text(a.detail).font(.subheadline).foregroundStyle(Palette.muted).moneyPrivacy(store.hide)
                if !a.rows.isEmpty { rows(a, d) }
                if let t = a.biggest {
                    NavigationLink { TransactionDetailView(id: t.id) } label: { TxnRow(txn: t) }.buttonStyle(.plain)
                }
                if a.series.count > 1, a.series.contains(where: { $0.1 > 0 }) { chart(a, tint: tint) }
                if a.txns.count > 1 {
                    NavigationLink { AskTxnsView(title: a.question, txns: a.txns) } label: {
                        HStack {
                            Text(String(localized: "Показать операции · \(a.txns.count)")).font(.subheadline.weight(.semibold))
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.weight(.bold))
                        }
                        .foregroundStyle(Palette.ink).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text(a.headline).font(.system(.headline, design: .rounded))
                Text(a.detail).font(.subheadline).foregroundStyle(Palette.muted)
                FlowLayout(spacing: DS.s8) {
                    ForEach(Array(AskEngine.suggestions(d).prefix(3)), id: \.self) { s in
                        Button { onAsk(s) } label: {
                            Text(s).font(.caption).foregroundStyle(Palette.ink)
                                .padding(.horizontal, DS.s10).padding(.vertical, DS.s8)
                                .background(Capsule().fill(Palette.ink.opacity(0.07)))
                        }
                        .buttonStyle(PressStyle())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(tint: a.understood ? tint : nil)
        .accessibilityElement(children: .contain)
    }

    private func rows(_ a: AskAnswer, _ d: AppData) -> some View {
        VStack(spacing: DS.s10) {
            ForEach(a.rows) { r in
                VStack(spacing: DS.s6) {
                    HStack(spacing: DS.s10) {
                        CategoryIcon(symbol: r.symbol, color: Color(hex: r.color), size: 30)
                        Text(r.title).font(.subheadline).lineLimit(1)
                        Spacer(minLength: DS.s8)
                        Text(r.share.formatted(.percent.precision(.fractionLength(0)))).font(.caption).foregroundStyle(Palette.muted).monospacedDigit()
                        Text(Money.format(r.value, d.base)).font(.subheadline.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Palette.ink.opacity(0.07))
                            Capsule().fill(Color(hex: r.color)).frame(width: max(4, geo.size.width * r.share))
                        }
                    }
                    .frame(height: 4).padding(.leading, 40)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func chart(_ a: AskAnswer, tint: Color) -> some View {
        Chart {
            ForEach(a.series, id: \.0) { p in
                BarMark(x: .value("d", p.0, unit: a.seriesByMonth ? .month : .day), y: .value("v", p.1))
                    .foregroundStyle(tint.gradient).cornerRadius(3)
            }
        }
        .chartYAxis(.hidden)
        .chartXAxis {
            if a.seriesByMonth {
                AxisMarks(values: .stride(by: .month, count: 2)) { _ in AxisValueLabel(format: .dateTime.month(.abbreviated)) }
            } else {
                AxisMarks(values: .automatic(desiredCount: 4)) { _ in AxisValueLabel(format: .dateTime.day().month(.abbreviated)) }
            }
        }
        .frame(height: 80)
        .accessibilityHidden(true)
    }
}

struct ThinkingCard: View {
    let question: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = false
    var body: some View {
        VStack(alignment: .leading, spacing: DS.s10) {
            Text(question).font(.subheadline).foregroundStyle(Palette.muted)
            HStack(spacing: DS.s8) {
                Image(systemName: "sparkles").symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
                Text(String(localized: "Считаю по вашим операциям…"))
            }
            .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink)
            RoundedRectangle(cornerRadius: 8).fill(Palette.ink.opacity(phase ? 0.1 : 0.04)).frame(width: 160, height: 28)
                .animation(.easeInOut(duration: 0.8).repeatForever(), value: phase)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card()
        .onAppear { phase = !reduceMotion }
    }
}

struct AskTxnsView: View {
    let title: String
    let txns: [Txn]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.s14) {
                Text(title).font(.subheadline).foregroundStyle(Palette.muted)
                ForEach(DayGroup.make(txns)) { g in
                    VStack(alignment: .leading, spacing: DS.s10) {
                        Text(DayFormat.label(g.day)).font(.subheadline.weight(.semibold))
                        ForEach(g.items) { t in
                            NavigationLink { TransactionDetailView(id: t.id) } label: { TxnRow(txn: t) }.buttonStyle(.plain).txnMenu(t)
                        }
                    }
                }
            }
            .padding(.horizontal, DS.s16).padding(.bottom, DS.s24)
        }
        .backdrop(Palette.violet)
        .navigationTitle(String(localized: "Операции"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
