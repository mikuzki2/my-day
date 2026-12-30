import SwiftUI

/// Крупное поле суммы в тенге. Разряды разделяются по мере ввода.
struct AmountField: View {
    @Binding var text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            TextField("0", text: $text)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .fixedSize()
                .accessibilityLabel("Сумма в тенге")
                .accessibilityIdentifier("amount")
            Text("₸").foregroundStyle(.secondary)
        }
        .font(.system(size: 48, weight: .bold, design: .rounded))
        .frame(maxWidth: .infinity)
        .onChange(of: text) { _, new in
            let formatted = Russian.amountInput(new)
            if formatted != new { text = formatted }
        }
    }
}

/// Месячный лимит: ввести новый или убрать.
struct LimitEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isFocused: Bool
    @State private var text = ""

    private var currentLimit: Int? { store.limit(for: store.today.month) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                AmountField(text: $text).focused($isFocused)
                Text("Лимит действует с этого месяца, пока ты его не изменишь.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if currentLimit != nil {
                    Button("Убрать лимит", role: .destructive) {
                        store.setLimit(nil)
                        dismiss()
                    }
                    .padding(.top, 8)
                }
                Spacer()
            }
            .padding(20)
            .navigationTitle("Лимит на месяц")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        store.setLimit(Russian.amount(from: text))
                        dismiss()
                    }
                    .disabled(Russian.amount(from: text) == nil)
                }
            }
            .onAppear {
                text = currentLimit.map(Russian.grouped) ?? ""
                isFocused = true
            }
        }
        .presentationDetents([.medium, .large])
    }
}
