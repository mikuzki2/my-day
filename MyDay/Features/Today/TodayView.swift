import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var isAddingExpense = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(Russian.fullDay(store.today))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    habits
                    expenses
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle("Сегодня")
            .sheet(isPresented: $isAddingExpense) { ExpenseEditor() }
        }
    }

    private var habits: some View {
        VStack(spacing: 10) {
            ForEach(store.activeHabits) { habit in
                HabitRow(habit: habit, day: store.today)
            }
        }
    }

    private var expenses: some View {
        let spending = store.spending(in: store.today.month)
        let spentToday = spending.days.first { $0.day == store.today }?.total ?? 0
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Траты сегодня: \(Russian.tenge(spentToday))")
                    .font(.headline)
                Text(monthLine(spending))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button {
                isAddingExpense = true
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.onTint)
                    .frame(width: 48, height: 48)
                    .background(Color.brand, in: .circle)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Добавить трату")
            .accessibilityIdentifier("today-add-expense")
        }
        .cardStyle()
    }

    private func monthLine(_ spending: MonthSpending) -> String {
        guard let left = spending.left else { return "За месяц \(Russian.tenge(spending.total))" }
        return left >= 0
            ? "До лимита осталось \(Russian.tenge(left))"
            : "Сверх лимита \(Russian.tenge(-left))"
    }
}
