import XCTest
@testable import MyDay

@MainActor
final class SpendingTests: XCTestCase {
    private var file: URL!

    override func setUp() async throws {
        file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/data.json")
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: file.deletingLastPathComponent())
    }

    private func makeStore(_ text: String) -> AppStore {
        let date = Day(text)!.localDate
        return AppStore(storage: Storage(file: file)) { date }
    }

    private let january = Month(year: 2027, month: 1)

    func testTotalsByCategoryAndDay() {
        let store = makeStore("2027-01-20")
        store.addExpense(amount: 1_000, category: .cafe, comment: " Кофе ", day: store.today)
        store.addExpense(amount: 5_000, category: .food, comment: "", day: store.today - 1)
        store.addExpense(amount: 2_500, category: .cafe, comment: "", day: store.today - 1)
        store.addExpense(amount: 9_000, category: .home, comment: "", day: Day("2026-12-31")!)

        let spending = store.spending(in: january)
        XCTAssertEqual(spending.total, 8_500)
        XCTAssertEqual(spending.categories.map(\.category), [.food, .cafe])
        XCTAssertEqual(spending.categories.map(\.amount), [5_000, 3_500])
        XCTAssertEqual(spending.days.map(\.total), [1_000, 7_500])
        XCTAssertEqual(spending.days[0].expenses[0].comment, "Кофе")
        XCTAssertEqual(store.spending(in: january.adding(-1)).total, 9_000)
    }

    func testEditAndDelete() {
        let store = makeStore("2027-01-20")
        store.addExpense(amount: 1_000, category: .cafe, comment: "", day: store.today)
        var expense = store.data.expenses[0]
        expense.amount = 1_500
        expense.category = .food
        store.updateExpense(expense)
        XCTAssertEqual(store.spending(in: january).total, 1_500)
        XCTAssertEqual(store.spending(in: january).categories.map(\.category), [.food])

        store.deleteExpense(expense.id)
        XCTAssertTrue(store.data.expenses.isEmpty)
        XCTAssertTrue(makeStore("2027-01-20").data.expenses.isEmpty, "Удаление сохраняется")
    }

    func testInvalidExpensesAreNotStored() {
        let store = makeStore("2027-01-20")
        store.addExpense(amount: 0, category: .cafe, comment: "", day: store.today)
        XCTAssertTrue(store.data.expenses.isEmpty)
        store.addExpense(amount: 100, category: .cafe, comment: "", day: store.today + 5)
        XCTAssertEqual(store.data.expenses[0].day, store.today, "Дата не уходит в будущее")
    }

    func testLimitAndRest() {
        let store = makeStore("2027-01-22")
        XCTAssertNil(store.spending(in: january).left)

        store.setLimit(100_000)
        store.addExpense(amount: 40_000, category: .food, comment: "", day: store.today)
        let spending = store.spending(in: january)
        XCTAssertEqual(spending.left, 60_000)
        XCTAssertEqual(spending.perDay(today: store.today), 6_000, "До конца января 10 дней, считая сегодня")

        store.addExpense(amount: 70_000, category: .home, comment: "", day: store.today)
        XCTAssertEqual(store.spending(in: january).left, -10_000)
        XCTAssertNil(store.spending(in: january).perDay(today: store.today))
    }

    func testNewLimitDoesNotChangePastMonths() {
        let store = makeStore("2027-01-22")
        store.setLimit(100_000)
        let later = makeStore("2027-02-05")
        XCTAssertEqual(later.limit(for: later.today.month), 100_000, "Лимит переходит на следующий месяц")
        later.setLimit(150_000)
        XCTAssertEqual(later.limit(for: january), 100_000)
        XCTAssertEqual(later.limit(for: later.today.month), 150_000)
        later.setLimit(nil)
        XCTAssertNil(later.limit(for: later.today.month))
        XCTAssertEqual(later.limit(for: january), 100_000)
        XCTAssertNil(later.limit(for: january.adding(-1)))
    }
}
