import SwiftUI

// MARK: - Найденные операции: выписка, снимок банка, несколько чеков

struct ScanRow: Identifiable, Equatable {
    var id = UUID()
    var merchant: String
    var amount: Double
    var currency: String
    var date: Date?
    var income: Bool
    var categoryID: String?
    var on: Bool
    /// Похожая операция уже записана (та же сумма в тот же день).
    var duplicate: Bool
    var hint: String = ""
    var discount: Double? = nil
}

enum ScanRows {
    /// Строки выписки → операции с категорией и меткой «уже записано».
    static func make(_ parsed: [StatementParser.Row], _ d: AppData) -> [ScanRow] {
        // Подписи-категории не путаем с названием: см. StatementParser.parse(categories:).
        parsed.map { r in
            let currency = r.currency ?? d.defaultAccount?.currency ?? d.base
            let kind: TxKind = r.income ? .income : .expense
            let cat = d.rule(for: r.merchant)?.categoryID ?? d.matchCategory(r.merchant + " " + r.hint, kind: kind)?.id
            let dup = isDuplicate(d, amount: r.amount, date: r.date, kind: kind)
            return ScanRow(merchant: r.merchant, amount: r.amount, currency: currency, date: r.date, income: r.income,
                           categoryID: cat, on: !dup, duplicate: dup, hint: r.hint)
        }
    }

    /// Чек одной строкой: магазин, итог, дата, скидка.
    static func make(receipt r: ReceiptParser.Result, _ d: AppData) -> ScanRow? {
        guard let total = r.total else { return nil }
        let currency = r.currency ?? d.defaultAccount?.currency ?? d.base
        let name = r.merchant ?? String(localized: "Чек")
        let cat = r.merchant.flatMap { d.rule(for: $0)?.categoryID ?? d.matchCategory($0)?.id }
        let dup = isDuplicate(d, amount: total, date: r.date, kind: .expense)
        return ScanRow(merchant: name, amount: total, currency: currency, date: r.date, income: false, categoryID: cat, on: !dup, duplicate: dup, discount: r.discount)
    }

    static func isDuplicate(_ d: AppData, amount: Double, date: Date?, kind: TxKind) -> Bool {
        guard let date else { return false }
        return d.txns.contains { t in t.kind == kind && abs(t.amount - amount) < 0.01 && Cal.current.isDate(t.date, inSameDayAs: date) }
    }
}

/// Список найденного: по дням, галочки, категория меняется касанием, «уже записано» снято заранее.
struct ScanRowsView: View {
    @Environment(SpendStore.self) private var store
    @Binding var rows: [ScanRow]
    var sources: Int
    var onSave: () -> Void
    @State private var picking: UUID?

    private var chosen: [ScanRow] { rows.filter(\.on) }

    var body: some View {
        let d = store.data
        let groups = Dictionary(grouping: rows.indices) { i in rows[i].date.map { Cal.current.startOfDay(for: $0) } }
        let days = groups.keys.sorted { ($0 ?? .distantFuture) > ($1 ?? .distantFuture) }
        VStack(alignment: .leading, spacing: DS.s14) {
            VStack(alignment: .leading, spacing: DS.s4) {
                Text(String(localized: "Нашёл операций: \(rows.count)")).font(.system(.title3, design: .rounded, weight: .bold))
                Text(sources > 1 ? String(localized: "Из \(sources) файлов. Снимите галочку с лишнего, коснитесь категории, чтобы сменить.")
                                 : String(localized: "Снимите галочку с лишнего, коснитесь категории, чтобы сменить."))
                    .font(.subheadline).foregroundStyle(Palette.muted)
                if rows.contains(where: \.duplicate) {
                    Label(String(localized: "Уже записанные операции отмечены и сняты"), systemImage: "doc.on.doc")
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.amber)
                }
            }
            ForEach(days, id: \.self) { day in
                VStack(alignment: .leading, spacing: DS.s8) {
                    HStack {
                        Text(day.map { DayFormat.label($0) } ?? String(localized: "Без даты")).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                        Spacer()
                        let sum = (groups[day] ?? []).filter { rows[$0].on }.reduce(0.0) { $0 + (rows[$1].income ? rows[$1].amount : -rows[$1].amount) }
                        if sum != 0 { Text(Money.format(sum, rows[(groups[day] ?? [0])[0]].currency)).font(.caption.weight(.semibold)).monospacedDigit().foregroundStyle(Palette.muted) }
                    }
                    ForEach(groups[day] ?? [], id: \.self) { i in row(d, i) }
                }
                .card()
            }
            PrimaryButton(title: String(localized: "Записать \(chosen.count) · \(Money.format(chosen.reduce(0) { $0 + ($1.income ? $1.amount : -$1.amount) }, chosen.first?.currency ?? d.base))")) { onSave() }
                .disabled(chosen.isEmpty).opacity(chosen.isEmpty ? 0.5 : 1)
        }
        .sheet(item: Binding(get: { picking.map { PickID(id: $0) } }, set: { picking = $0?.id })) { p in
            if let i = rows.firstIndex(where: { $0.id == p.id }) {
                CategoryPickerSheet(kind: rows[i].income ? .income : .expense, selection: $rows[i].categoryID)
                    .presentationDetents([.medium, .large])
            }
        }
    }

    private struct PickID: Identifiable { var id: UUID }

    private func row(_ d: AppData, _ i: Int) -> some View {
        let r = rows[i]
        let cat = d.category(r.categoryID)
        return HStack(spacing: DS.s12) {
            Button { rows[i].on.toggle() } label: {
                Image(systemName: r.on ? "checkmark.circle.fill" : "circle").font(.title3)
                    .foregroundStyle(r.on ? Palette.control : Palette.faint)
                    .frame(width: 30, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(r.on ? String(localized: "Записать") : String(localized: "Пропустить")))
            Button { picking = r.id } label: {
                HStack(spacing: DS.s10) {
                    CategoryIcon(symbol: cat?.symbol ?? "questionmark", color: Color(hex: cat?.colorHex ?? 0x94A3B8), size: DS.iconM)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.merchant).font(.subheadline.weight(.semibold)).foregroundStyle(Palette.ink).lineLimit(1)
                        Text(cat?.name ?? String(localized: "Выбрать категорию")).foregroundStyle(cat == nil ? Palette.amber : Palette.muted)
                            .font(.caption).lineLimit(1)
                    }
                    Spacer(minLength: DS.s6)
                    VStack(alignment: .trailing, spacing: 2) {
                        Text((r.income ? "+" : "−") + Money.format(r.amount, r.currency))
                            .font(.system(.subheadline, design: .rounded).weight(.semibold)).monospacedDigit()
                            .foregroundStyle(r.income ? Palette.income : Palette.ink)
                        if r.duplicate { Text(String(localized: "уже записано")).font(.caption2.weight(.semibold)).foregroundStyle(Palette.amber) }
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .opacity(r.on ? 1 : 0.55)
        .animation(.snappy, value: r.on)
    }
}

// MARK: - Пока читаем

/// Превью снимка в рамке, по которой бежит свет; под ним — что сейчас делаем.
struct ScanProcessing: View {
    var image: UIImage?
    var count: Int
    @State private var step = 0
    @State private var spin = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var steps: [String] {
        [String(localized: "Читаю текст…"), String(localized: "Ищу суммы и даты…"), String(localized: "Раскладываю по категориям…")]
    }

    var body: some View {
        VStack(spacing: DS.s20) {
            ZStack {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .fill(AngularGradient(colors: [Palette.accent, Palette.sky, Palette.violet, Palette.accent], center: .center))
                    .frame(width: 176, height: 176)
                    .blur(radius: 22).opacity(0.6)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                Group {
                    if let image { Image(uiImage: image).resizable().scaledToFill() } else { Palette.card }
                }
                .frame(width: 150, height: 150)
                .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 30, style: .continuous)
                        .strokeBorder(AngularGradient(colors: [.white, Palette.sky, .clear, .clear, .white], center: .center, angle: .degrees(spin ? 360 : 0)), lineWidth: 3)
                )
                if count > 1 {
                    Text("\(count)").font(.caption.weight(.bold)).foregroundStyle(Palette.onControl)
                        .frame(width: 28, height: 28).background(Circle().fill(Palette.control))
                        .offset(x: 70, y: -70)
                }
            }
            .frame(height: 220)
            Text(steps[step]).font(.headline).contentTransition(.opacity).id(step)
                .transition(.opacity.combined(with: .move(edge: .bottom)))
            Text(String(localized: "Распознавание идёт на телефоне — фото никуда не отправляется.")).font(.caption).foregroundStyle(Palette.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, DS.s24)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 2.4).repeatForever(autoreverses: false)) { spin = true }
        }
        .task {
            while !Task.isCancelled && step < steps.count - 1 {
                try? await Task.sleep(for: .seconds(1.1))
                withAnimation(.snappy) { step += 1 }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
