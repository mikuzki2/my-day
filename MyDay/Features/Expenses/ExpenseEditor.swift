import SwiftUI

/// Новая трата или правка существующей: сумма, категория, «Сохранить».
struct ExpenseEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    private enum Field { case amount, comment }

    let expense: Expense?
    @FocusState private var focus: Field?
    @State private var amountText: String
    @State private var category: ExpenseCategory?
    @State private var comment: String
    @State private var date: Date?
    @State private var asksToDelete = false

    init(expense: Expense? = nil) {
        self.expense = expense
        _amountText = State(initialValue: expense.map { Russian.grouped($0.amount) } ?? "")
        _category = State(initialValue: expense?.category)
        _comment = State(initialValue: expense?.comment ?? "")
        _date = State(initialValue: expense?.day.localDate)
    }

    private var amount: Int? { Russian.amount(from: amountText) }
    private var canSave: Bool { amount != nil && category != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    AmountField(text: $amountText)
                        .focused($focus, equals: .amount)
                    categories
                    TextField("Комментарий, если нужен", text: $comment)
                        .focused($focus, equals: .comment)
                        .submitLabel(.done)
                        .padding(14)
                        .background(Color.card, in: .rect(cornerRadius: 14))
                        .accessibilityIdentifier("comment")
                    DatePicker("Дата", selection: day, in: ...store.today.localDate, displayedComponents: .date)
                    if expense != nil {
                        Button("Удалить трату", role: .destructive) { asksToDelete = true }
                            .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.page)
            .safeAreaInset(edge: .bottom) { saveButton }
            .navigationTitle(expense == nil ? "Новая трата" : "Трата")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
            .confirmationDialog("Удалить эту трату?", isPresented: $asksToDelete, titleVisibility: .visible) {
                Button("Удалить", role: .destructive) {
                    if let expense { store.deleteExpense(expense.id) }
                    dismiss()
                }
                Button("Отмена", role: .cancel) {}
            }
            .onAppear {
                if expense == nil { focus = .amount }
            }
        }
    }

    private var day: Binding<Date> {
        Binding(get: { date ?? store.today.localDate }, set: { date = $0 })
    }

    private var categories: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
            ForEach(ExpenseCategory.allCases) { item in
                let isSelected = category == item
                Button {
                    category = item
                } label: {
                    VStack(spacing: 6) {
                        Image(systemName: item.symbol)
                            .font(.body.weight(.semibold))
                            .frame(height: 22)
                        Text(item.title)
                            .font(.caption)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(isSelected ? Color.onTint : Color.primary)
                    .padding(.horizontal, 4)
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .background(isSelected ? Color.brand : Color.card, in: .rect(cornerRadius: 16))
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("category-\(item.rawValue)")
            }
        }
        .sensoryFeedback(.selection, trigger: category)
    }

    private var saveButton: some View {
        Button(action: save) {
            Text("Сохранить")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.glassProminent)
        .disabled(!canSave)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .accessibilityIdentifier("save-expense")
    }

    private func save() {
        guard let amount, let category else { return }
        let day = date.map { Day($0) } ?? store.today
        if var edited = expense {
            edited.amount = amount
            edited.category = category
            edited.comment = comment.trimmed
            edited.day = min(day, store.today)
            store.updateExpense(edited)
        } else {
            store.addExpense(amount: amount, category: category, comment: comment, day: day)
        }
        dismiss()
    }
}
