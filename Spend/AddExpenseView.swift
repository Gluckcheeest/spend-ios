import SwiftUI

struct AddExpenseView: View {
    @Environment(ExpenseStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var amountText = ""
    @State private var category: ExpenseCategory = .food
    @State private var note = ""
    @State private var date = Date()
    @FocusState private var amountFocused: Bool

    private var amount: Double? { Double(amountText.replacingOccurrences(of: ",", with: ".")) }
    private var isValid: Bool { (amount ?? 0) > 0 }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        TextField("0", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .multilineTextAlignment(.center)
                            .focused($amountFocused)
                            .fixedSize()
                        Text(store.currency)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)

                    sectionTitle("Категория")
                    LazyVGrid(columns: columns, spacing: 8) {
                        ForEach(ExpenseCategory.allCases) { c in
                            Button { category = c } label: {
                                VStack(spacing: 4) {
                                    Text(c.emoji).font(.title2)
                                    Text(c.title).font(.caption).lineLimit(1).minimumScaleFactor(0.8)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(category == c ? c.color.opacity(0.15) : Palette.card,
                                            in: RoundedRectangle(cornerRadius: 14))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14)
                                        .stroke(category == c ? c.color : Palette.border, lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    sectionTitle("Когда")
                    DatePicker("Дата", selection: $date, in: ...Date(), displayedComponents: .date)
                        .labelsHidden()

                    sectionTitle("Заметка")
                    TextField("Lidl, такси домой", text: $note)
                        .padding(12)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: 12))
                        .submitLabel(.done)
                        .onSubmit(save)
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Palette.bg)
            .navigationTitle("Новая трата")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово", action: save).disabled(!isValid).fontWeight(.semibold)
                }
            }
            .onAppear { amountFocused = true }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.medium))
            .foregroundStyle(Palette.muted)
            .padding(.top, 12)
    }

    private func save() {
        guard let value = amount, value > 0 else { return }
        store.add(Expense(
            amount: (value * 100).rounded() / 100,
            category: category,
            note: note.trimmingCharacters(in: .whitespaces),
            date: date
        ))
        dismiss()
    }
}
