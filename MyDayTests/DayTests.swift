import XCTest
@testable import MyDay

final class DayTests: XCTestCase {
    func testMatchesSystemCalendar() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        for ordinal in stride(from: -800, through: 40_000, by: 7) {
            let date = Date(timeIntervalSince1970: TimeInterval(ordinal) * 86_400 + 3_600)
            let expected = calendar.dateComponents([.year, .month, .day, .weekday], from: date)
            let day = Day(ordinal: ordinal)
            XCTAssertEqual(day.components.year, expected.year)
            XCTAssertEqual(day.components.month, expected.month)
            XCTAssertEqual(day.components.day, expected.day)
            XCTAssertEqual(day.weekday, (expected.weekday! + 5) % 7 + 1)
            XCTAssertEqual(Day(date, timeZone: calendar.timeZone), day)
            XCTAssertEqual(Day(day.description), day)
        }
    }

    func testGymStartIsMonday() {
        XCTAssertEqual(AppData.gymStart.weekday, 1)
        XCTAssertEqual(AppData.gymStart.description, "2027-01-04")
    }

    func testDayDependsOnTimeZone() {
        let date = Date(timeIntervalSince1970: 1_798_750_800) // 2026-12-31 21:00 UTC
        XCTAssertEqual(Day(date, timeZone: TimeZone(identifier: "UTC")!).description, "2026-12-31")
        XCTAssertEqual(Day(date, timeZone: TimeZone(secondsFromGMT: 5 * 3600)!).description, "2027-01-01")
    }

    func testRejectsBrokenDates() {
        XCTAssertNil(Day("2027-02-30"))
        XCTAssertNil(Day("2027-13-01"))
        XCTAssertNil(Day("завтра"))
    }

    func testMonths() {
        let december = Month(year: 2026, month: 12)
        XCTAssertEqual(december.adding(1), Month(year: 2027, month: 1))
        XCTAssertEqual(december.adding(-12), Month(year: 2025, month: 12))
        XCTAssertEqual(december.days.count, 31)
        XCTAssertEqual(Month(year: 2028, month: 2).days.count, 29)
    }

    func testRussianText() {
        XCTAssertEqual([1, 2, 5, 11, 21, 22, 111].map(Russian.days),
                       ["1 день", "2 дня", "5 дней", "11 дней", "21 день", "22 дня", "111 дней"])
        XCTAssertEqual(Russian.fullDay(AppData.gymStart), "Понедельник, 4 января")
        XCTAssertEqual(Russian.month(Month(year: 2027, month: 1)), "Январь 2027")
        XCTAssertEqual(Russian.schedule([5, 1, 3]), "Пн, Ср, Пт")
        XCTAssertEqual(Russian.schedule(Set(1...7)), "Каждый день")
    }

    func testAmounts() {
        XCTAssertEqual(Russian.tenge(1_250_000), "1\u{A0}250\u{A0}000\u{A0}₸")
        XCTAssertEqual(Russian.amount(from: "12\u{A0}500"), 12_500)
        XCTAssertEqual(Russian.amountInput("0012500 тг"), "12\u{A0}500")
        XCTAssertNil(Russian.amount(from: "0"))
        XCTAssertNil(Russian.amount(from: ""))
        XCTAssertEqual(Russian.amount(from: "1234567890123"), 123_456_789)
    }
}
