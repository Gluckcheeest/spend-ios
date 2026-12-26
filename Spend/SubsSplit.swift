import SwiftUI

// MARK: - Делю подписку: в редакторе

/// Раздел редактора: с кем делите подписку и чья какая доля.
struct SubSplitSection: View {
    @Environment(SpendStore.self) private var store
    @Binding var item: RecurringPayment
    @State private var adding = false
    @State private var draft = ""

    private var people: [SubShare] { item.splitWith ?? [] }

    /// Имена из долгов и других общих подписок — чтобы не набирать заново.
    private var suggestions: [String] {
        let d = store.data
        var out: [String] = []
        for n in d.recurring.flatMap({ $0.splitWith ?? [] }).map(\.name) + d.debts.map(\.person)
        where !out.contains(n) && !people.contains(where: { $0.name == n }) { out.append(n) }
        return Array(out.prefix(6))
    }

    var body: some View {
        let d = store.data
        Section {
            ForEach(people) { p in
                HStack(spacing: DS.s12) {
                    Avatar(name: p.name, size: 32)
                    Text(p.name).lineLimit(1)
                    Spacer()
                    TextField(Money.format(d.splitShare(item, SubShare(name: p.name)), item.currency),
                              value: Binding(get: { people.first { $0.id == p.id }?.amount },
                                             set: { v in update(p.id) { $0.amount = (v ?? 0) > 0 ? v : nil } }),
                              format: .number)
                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 110).monospacedDigit()
                }
                .swipeActions { Button(role: .destructive) { remove(p.id) } label: { Label(String(localized: "Удалить"), systemImage: "trash") }.tint(Palette.coral) }
            }
            if !suggestions.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.s8) {
                        ForEach(suggestions, id: \.self) { n in
                            Button { add(n) } label: {
                                // Плашка-человек: буква в кружке и имя рядом; Label в форме растягивал значок и текст.
                                HStack(spacing: DS.s6) {
                                    Text(verbatim: String(n.prefix(1)).uppercased())
                                        .font(.caption.weight(.bold)).foregroundStyle(.white)
                                        .frame(width: 24, height: 24)
                                        .background(Circle().fill(Palette.violet))
                                    Text(n).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Image(systemName: "plus").font(.caption.weight(.bold)).foregroundStyle(Palette.muted)
                                }
                                .padding(.leading, DS.s4).padding(.trailing, DS.s12).frame(minHeight: 34)
                                .background(Capsule().fill(Palette.ink.opacity(0.08))).foregroundStyle(Palette.ink)
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
            Button { draft = ""; adding = true } label: { Label(String(localized: "Добавить человека"), systemImage: "person.badge.plus") }
        } header: {
            Text(String(localized: "Делю с"))
        } footer: {
            if people.isEmpty {
                Text(String(localized: "Семейный тариф на нескольких? Добавьте людей — после каждого списания Embera сам запишет, кто сколько вам должен."))
            } else {
                Text(String(localized: "Ваша доля: \(Money.format(d.myShare(item), item.currency)). Пустая сумма — поровну на всех. Долги появятся в «Кто кому должен» после списания."))
            }
        }
        .alert(String(localized: "С кем делите"), isPresented: $adding) {
            TextField(String(localized: "Имя"), text: $draft)
            Button(String(localized: "Добавить")) { add(draft) }
            Button(String(localized: "Отмена"), role: .cancel) {}
        }
    }

    private func add(_ name: String) {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, !people.contains(where: { $0.name == n }) else { return }
        withAnimation(.snappy) { item.splitWith = people + [SubShare(name: n)] }
    }

    private func remove(_ id: UUID) {
        let left = people.filter { $0.id != id }
        withAnimation(.snappy) { item.splitWith = left.isEmpty ? nil : left }
    }

    private func update(_ id: UUID, _ f: (inout SubShare) -> Void) {
        var list = people
        if let i = list.firstIndex(where: { $0.id == id }) { f(&list[i]); item.splitWith = list }
    }
}

// MARK: - Делю подписку: в карточке

/// Кто уже отдал свою долю за последнее списание. Нажатие на человека — отметить оплату.
struct SubSplitCard: View {
    @Environment(SpendStore.self) private var store
    var r: RecurringPayment

    var body: some View {
        let d = store.data
        let st = d.splitStatus(r)
        VStack(alignment: .leading, spacing: DS.s12) {
            HStack {
                Label(String(localized: "Общая подписка"), systemImage: "person.2.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Palette.muted)
                Spacer()
                if st.total > 0 {
                    Text(String(localized: "\(st.paid) из \(st.total) оплатили"))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, DS.s8).padding(.vertical, DS.s4)
                        .background(Capsule().fill((st.paid == st.total ? Palette.income : Palette.amber).opacity(0.18)))
                        .foregroundStyle(st.paid == st.total ? Palette.income : Palette.amber)
                }
            }
            ForEach(r.splitWith ?? []) { p in
                let debt = st.debts.first { $0.person == p.name }
                let paid = debt.map { $0.closed || $0.left <= 0.005 } ?? false
                Button { toggle(debt) } label: {
                    HStack(spacing: DS.s12) {
                        Avatar(name: p.name, size: 34)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).foregroundStyle(Palette.ink)
                            Text(debt == nil ? String(localized: "после списания") : paid ? String(localized: "оплатил(а)") : String(localized: "ждём"))
                                .font(.caption).foregroundStyle(paid ? Palette.income : Palette.muted)
                        }
                        Spacer()
                        Text(Money.format(d.splitShare(r, p), r.currency)).monospacedDigit().foregroundStyle(Palette.ink)
                            .moneyPrivacy(store.hide)
                        Image(systemName: paid ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(paid ? Palette.income : Palette.faint)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(debt == nil)
                .accessibilityAddTraits(paid ? .isSelected : [])
            }
            Divider().opacity(0.3)
            HStack {
                Text(String(localized: "Ваша доля")).foregroundStyle(Palette.muted)
                Spacer()
                Text(Money.format(d.myShare(r), r.currency)).font(.body.weight(.semibold)).monospacedDigit().moneyPrivacy(store.hide)
            }
        }
        .card(padding: 16, radius: 24)
        .sensoryFeedback(.success, trigger: st.paid)
    }

    private func toggle(_ debt: Debt?) {
        guard let debt else { return }
        store.change { d in
            guard let i = d.debts.firstIndex(where: { $0.id == debt.id }) else { return }
            let paid = d.debts[i].closed || d.debts[i].left <= 0.005
            d.debts[i].repaid = paid ? 0 : d.debts[i].amount
            d.debts[i].closed = !paid
        }
    }
}

/// Кружок с инициалами — цвет стабилен для имени.
struct Avatar: View {
    var name: String
    var size: CGFloat = 32

    var body: some View {
        let palette: [UInt32] = [0x34D399, 0x60A5FA, 0xF472B6, 0xFBBF24, 0xA78BFA, 0xF87171, 0x2DD4BF]
        let h = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFF_FFFF }
        let c = Color(hex: palette[h % palette.count])
        let initials = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
        Text(initials.isEmpty ? "?" : initials)
            .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
            .foregroundStyle(c)
            .frame(width: size, height: size)
            .background(Circle().fill(c.opacity(0.18)))
            .accessibilityHidden(true)
    }
}
