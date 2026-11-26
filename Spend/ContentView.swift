import SwiftUI

struct ContentView: View {
    @Environment(ExpenseStore.self) private var store
    @State private var month = Date()
    @State private var tab: Tab = .list
    @State private var showAdd = false

    enum Tab: String, CaseIterable {
        case list = "Траты"
        case stats = "Категории"
    }

    private var monthExpenses: [Expense] { Stats.month(store.expenses, of: month) }
    private var total: Double { monthExpenses.reduce(0) { $0 + $1.amount } }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Palette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                header

                Picker("Вид", selection: $tab) {
                    ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 4)

                if monthExpenses.isEmpty {
                    ContentUnavailableView(
                        "Трат пока нет",
                        systemImage: "creditcard",
                        description: Text("Нажми «+», скажи Siri «Добавь трату в Spend» или добавь виджет на экран.")
                    )
                } else if tab == .list {
                    ExpenseListView(expenses: monthExpenses)
                } else {
                    CategoryStatsView(expenses: monthExpenses, total: total)
                }
            }

            Button { showAdd = true } label: {
                Image(systemName: "plus")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(.black)
                    .frame(width: 64, height: 64)
                    .background(Palette.accent, in: Circle())
            }
            .padding(24)
            .accessibilityLabel("Добавить трату")
        }
        .sheet(isPresented: $showAdd) { AddExpenseView() }
        .onOpenURL { url in
            if url.host == "add" { showAdd = true }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            HStack(spacing: 24) {
                Button { shift(-1) } label: { Image(systemName: "chevron.left") }
                Text(DayFormat.month(month)).frame(minWidth: 150)
                Button { shift(1) } label: { Image(systemName: "chevron.right") }
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(Palette.muted)

            Text(Money.format(total, store.currency))
                .font(.system(size: 40, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .contentTransition(.numericText())
                .animation(.snappy, value: total)

            Menu {
                ForEach(SharedStore.currencies, id: \.self) { c in
                    Button(c) { store.setCurrency(c) }
                }
            } label: {
                Text("\(store.currency) ⇄")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Palette.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(Palette.card, in: Capsule())
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 16)
    }

    private func shift(_ delta: Int) {
        month = Calendar.current.date(byAdding: .month, value: delta, to: month) ?? month
    }
}

struct ExpenseListView: View {
    @Environment(ExpenseStore.self) private var store
    let expenses: [Expense]

    private struct DayGroup: Identifiable {
        let day: Date
        let items: [Expense]
        var id: Date { day }
        var sum: Double { items.reduce(0) { $0 + $1.amount } }
    }

    private var groups: [DayGroup] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: expenses) { cal.startOfDay(for: $0.date) }
        return dict.keys.sorted(by: >).map { key in
            DayGroup(day: key, items: (dict[key] ?? []).sorted { $0.date > $1.date })
        }
    }

    var body: some View {
        List {
            ForEach(groups) { group in
                Section {
                    ForEach(group.items) { e in
                        ExpenseRow(expense: e, currency: store.currency)
                            .listRowBackground(Palette.card)
                    }
                    .onDelete { offsets in
                        for i in offsets { store.delete(group.items[i]) }
                    }
                } header: {
                    HStack {
                        Text(DayFormat.label(group.day)).foregroundStyle(.white)
                        Spacer()
                        Text(Money.format(group.sum, store.currency)).foregroundStyle(Palette.muted)
                    }
                    .font(.subheadline.weight(.semibold))
                    .textCase(nil)
                }
            }
            Color.clear.frame(height: 70).listRowBackground(Color.clear)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }
}

struct ExpenseRow: View {
    let expense: Expense
    let currency: String

    var body: some View {
        HStack(spacing: 12) {
            Text(expense.category.emoji)
                .font(.title3)
                .frame(width: 42, height: 42)
                .background(expense.category.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title).font(.body.weight(.semibold))
                if !expense.note.isEmpty {
                    Text(expense.note).font(.footnote).foregroundStyle(Palette.muted).lineLimit(1)
                }
            }
            Spacer()
            Text("−" + Money.format(expense.amount, currency))
                .font(.body.weight(.semibold))
                .monospacedDigit()
        }
        .padding(.vertical, 2)
    }
}

struct CategoryStatsView: View {
    @Environment(ExpenseStore.self) private var store
    let expenses: [Expense]
    let total: Double

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                ForEach(Stats.byCategory(expenses), id: \.category) { item in
                    let pct = total > 0 ? item.sum / total : 0
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("\(item.category.emoji) \(item.category.title)").font(.body.weight(.semibold))
                            Spacer()
                            Text("\(Money.format(item.sum, store.currency)) · \(Int((pct * 100).rounded()))%")
                                .font(.footnote)
                                .foregroundStyle(Palette.muted)
                        }
                        ProgressView(value: pct).tint(item.category.color)
                    }
                    .padding(14)
                    .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 100)
        }
    }
}
