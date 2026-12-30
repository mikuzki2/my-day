import Foundation

/// Итоги расходов за один месяц.
struct MonthSpending {
    struct CategoryTotal: Identifiable {
        let category: ExpenseCategory
        let amount: Int
        var id: ExpenseCategory { category }
    }

    struct DayGroup: Identifiable {
        let day: Day
        let expenses: [Expense]
        var id: Day { day }
        var total: Int { expenses.reduce(0) { $0 + $1.amount } }
    }

    let month: Month
    let limit: Int?
    let total: Int
    /// От самой крупной категории к самой мелкой.
    let categories: [CategoryTotal]
    /// Сначала новые дни.
    let days: [DayGroup]

    init(month: Month, expenses: [Expense], limit: Int?) {
        let current = expenses.filter { $0.day.month == month }
        self.month = month
        self.limit = limit
        total = current.reduce(0) { $0 + $1.amount }
        categories = Dictionary(grouping: current, by: \.category)
            .map { CategoryTotal(category: $0.key, amount: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { ($0.amount, $1.category.rawValue) > ($1.amount, $0.category.rawValue) }
        days = Dictionary(grouping: current, by: \.day)
            .map { DayGroup(day: $0.key, expenses: $0.value.sorted { $0.createdAt > $1.createdAt }) }
            .sorted { $0.day > $1.day }
    }

    /// Остаток, может быть отрицательным.
    var left: Int? { limit.map { $0 - total } }

    var usedShare: Double {
        guard let limit, limit > 0 else { return 0 }
        return Double(total) / Double(limit)
    }

    /// Сколько можно тратить в день до конца месяца, считая сегодня.
    func perDay(today: Day) -> Int? {
        guard let left, left > 0, today.month == month else { return nil }
        return left / (month.lastDay - today + 1)
    }

    func share(of item: CategoryTotal) -> Double {
        total > 0 ? Double(item.amount) / Double(total) : 0
    }
}

extension AppStore {
    func limit(for month: Month) -> Int? {
        data.limits.last { $0.from <= month }?.amount
    }

    /// Новый лимит действует с текущего месяца и не меняет итоги прошлых.
    func setLimit(_ amount: Int?) {
        change { data in
            data.limits.removeAll { $0.from >= today.month }
            data.limits.append(LimitPeriod(from: today.month, amount: amount))
        }
    }

    func spending(in month: Month) -> MonthSpending {
        MonthSpending(month: month, expenses: data.expenses, limit: limit(for: month))
    }

    func addExpense(amount: Int, category: ExpenseCategory, comment: String, day: Day) {
        guard amount > 0 else { return }
        let expense = Expense(
            amount: amount, category: category, comment: comment.trimmed, day: min(day, today), createdAt: now
        )
        change { $0.expenses.append(expense) }
    }

    func updateExpense(_ expense: Expense) {
        guard expense.amount > 0 else { return }
        change { data in
            guard let index = data.expenses.firstIndex(where: { $0.id == expense.id }) else { return }
            data.expenses[index] = expense
        }
    }

    func deleteExpense(_ id: UUID) {
        change { $0.expenses.removeAll { $0.id == id } }
    }
}
