import SwiftUI

struct ExpensesView: View {
    @Environment(AppStore.self) private var store
    /// `nil` означает текущий месяц, поэтому первого числа экран переключится сам.
    @State private var selectedMonth: Month?
    @State private var isAdding = false
    @State private var isEditingLimit = false
    @State private var editedExpense: Expense?

    private var month: Month { selectedMonth ?? store.today.month }

    var body: some View {
        let spending = store.spending(in: month)

        NavigationStack {
            List {
                Section {
                    summary(spending)
                } header: {
                    MonthSwitcher(month: month, latest: store.today.month) { selectedMonth = $0 }
                        .padding(.bottom, 8)
                }
                .textCase(nil)

                if spending.categories.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "Трат пока нет",
                            systemImage: "tengesign.circle",
                            description: Text("Нажми «Добавить трату», это займёт пару секунд.")
                        )
                    }
                } else {
                    Section("Куда ушли деньги") {
                        CategoryBars(spending: spending)
                    }
                    ForEach(spending.days) { group in
                        daySection(group)
                    }
                }
            }
            .navigationTitle("Расходы")
            .safeAreaInset(edge: .bottom) { addButton }
            .sheet(isPresented: $isAdding) { ExpenseEditor() }
            .sheet(isPresented: $isEditingLimit) { LimitEditor() }
            .sheet(item: $editedExpense) { ExpenseEditor(expense: $0) }
        }
        .sensoryFeedback(.success, trigger: store.data.expenses.count) { old, new in new > old }
    }

    private func summary(_ spending: MonthSpending) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Потрачено")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(Russian.tenge(spending.total))
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .contentTransition(.numericText())
                    .accessibilityIdentifier("month-total")
            }
            if let limit = spending.limit {
                LimitStatus(spending: spending, limit: limit, today: store.today)
            }
            if month == store.today.month {
                Button(spending.limit == nil ? "Задать лимит на месяц" : "Изменить лимит") {
                    isEditingLimit = true
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(.borderless)
                .accessibilityIdentifier("edit-limit")
            }
        }
        .padding(.vertical, 6)
    }

    private func daySection(_ group: MonthSpending.DayGroup) -> some View {
        Section {
            ForEach(group.expenses) { expense in
                Button {
                    editedExpense = expense
                } label: {
                    ExpenseRow(expense: expense)
                }
                .buttonStyle(.plain)
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Удалить", role: .destructive) {
                        withAnimation { store.deleteExpense(expense.id) }
                    }
                }
            }
        } header: {
            HStack {
                Text(title(of: group.day))
                Spacer()
                Text(Russian.tenge(group.total)).monospacedDigit()
            }
        }
        .textCase(nil)
    }

    private func title(of day: Day) -> String {
        switch store.today - day {
        case 0: "Сегодня"
        case 1: "Вчера"
        default: Russian.fullDay(day)
        }
    }

    private var addButton: some View {
        Button {
            isAdding = true
        } label: {
            Label("Добавить трату", systemImage: "plus")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.glassProminent)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .accessibilityIdentifier("add-expense")
    }
}

struct LimitStatus: View {
    let spending: MonthSpending
    let limit: Int
    let today: Day

    private var left: Int { spending.left ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Meter(value: spending.usedShare, tint: spending.usedShare >= 0.8 ? .flame : .brand)
            HStack(alignment: .firstTextBaseline) {
                Text(left >= 0 ? "Осталось \(Russian.tenge(left))" : "Сверх лимита \(Russian.tenge(-left))")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text("из \(Russian.tenge(limit))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let perDay = spending.perDay(today: today) {
                Text("Примерно \(Russian.tenge(perDay)) в день до конца месяца")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: expense.category.symbol)
                .foregroundStyle(Color.brand)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.category.title)
                if !expense.comment.isEmpty {
                    Text(expense.comment)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 12)
            Text(Russian.tenge(expense.amount))
                .fontWeight(.semibold)
                .monospacedDigit()
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

/// Диаграмма по категориям: длина полосы показывает сумму.
struct CategoryBars: View {
    let spending: MonthSpending

    var body: some View {
        let largest = max(spending.categories.first?.amount ?? 1, 1)
        VStack(spacing: 14) {
            ForEach(spending.categories) { item in
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: item.category.symbol)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                        Text(item.category.title)
                        Text(spending.share(of: item), format: .percent.precision(.fractionLength(0)))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(Russian.tenge(item.amount))
                            .fontWeight(.semibold)
                            .monospacedDigit()
                    }
                    .font(.subheadline)
                    GeometryReader { proxy in
                        UnevenRoundedRectangle(bottomTrailingRadius: 4, topTrailingRadius: 4)
                            .fill(Color.brand)
                            .frame(width: max(4, proxy.size.width * Double(item.amount) / Double(largest)))
                    }
                    .frame(height: 10)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 6)
    }
}

/// «‹ Январь 2027 ›»
struct MonthSwitcher: View {
    let month: Month
    let latest: Month
    let select: (Month) -> Void

    var body: some View {
        HStack {
            arrow("chevron.left", label: "Предыдущий месяц", target: month.adding(-1))
            Spacer()
            Text(Russian.month(month))
                .font(.headline)
                .foregroundStyle(Color.primary)
            Spacer()
            arrow("chevron.right", label: "Следующий месяц", target: month.adding(1))
                .disabled(month >= latest)
        }
    }

    private func arrow(_ symbol: String, label: String, target: Month) -> some View {
        Button {
            select(target)
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(label)
    }
}
