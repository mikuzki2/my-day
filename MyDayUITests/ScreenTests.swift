import XCTest

/// Проходит главные сценарии на симуляторе и сохраняет снимки экранов.
@MainActor
final class ScreenTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() async throws {
        continueAfterFailure = false
    }

    private func launch(day: String, history: Bool = false, dark: Bool = false, extra: [String] = []) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        app = XCUIApplication()
        app.launchArguments = ["-demoDay", day, "-demoHistory", history ? "YES" : "NO"] + extra
        app.launch()
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func button(_ identifier: String) -> XCUIElement {
        app.buttons[identifier].firstMatch
    }

    func testFirstDayAndMark() {
        launch(day: "2026-12-30")
        XCTAssertTrue(button("habit-study").waitForExistence(timeout: 20))
        XCTAssertFalse(button("habit-sport").isEnabled, "До 4 января спорт отметить нельзя")
        shot("01-first-day")

        button("habit-study").tap()
        XCTAssertTrue(button("celebration-close").waitForExistence(timeout: 5), "Поздравляем с первым днём")
        shot("02-first-badge")
        button("celebration-close").tap()

        XCTAssertTrue(button("habit-study").isSelected)
        XCTAssertEqual(app.staticTexts["streak"].label, "1 день подряд")
        shot("03-marked")

        button("habit-study").tap()
        XCTAssertFalse(button("habit-study").isSelected)
        XCTAssertEqual(app.staticTexts["streak"].label, "Серия впереди")
    }

    func testTodayWithHistory() {
        launch(day: "2027-01-20", history: true)
        XCTAssertTrue(button("habit-study").waitForExistence(timeout: 20))
        shot("04-today-history")
        button("habit-study").tap()
        button("habit-sport").tap()
        button("habit-reading").tap()
        XCTAssertTrue(button("habit-reading").isSelected)
        shot("05-full-day")
        XCTAssertFalse(button("lazy").exists, "Всё отмечено, кнопка «Мне лень» не нужна")
    }

    func testLazyTimer() {
        launch(day: "2027-01-20", extra: ["-lazySeconds", "4"])
        XCTAssertTrue(button("lazy").waitForExistence(timeout: 20))
        button("lazy").tap()
        XCTAssertTrue(app.staticTexts["lazy-step"].waitForExistence(timeout: 5))
        let firstStep = app.staticTexts["lazy-step"].label
        app.buttons["Другой шаг"].tap()
        XCTAssertNotEqual(app.staticTexts["lazy-step"].label, firstStep)
        shot("30-lazy-step")

        button("lazy-start").tap()
        XCTAssertTrue(app.buttons["Остановить"].waitForExistence(timeout: 3))
        shot("31-lazy-timer")

        XCTAssertTrue(button("lazy-mark").waitForExistence(timeout: 15))
        shot("32-lazy-finish")
        button("lazy-mark").tap()

        XCTAssertTrue(button("celebration-close").waitForExistence(timeout: 5))
        button("celebration-close").tap()
        XCTAssertTrue(button("habit-study").isSelected)
    }

    func testProgressAndForgottenMark() {
        launch(day: "2027-01-20", history: true)
        app.tabBars.buttons["Прогресс"].tap()
        XCTAssertTrue(button("day-2027-01-19").waitForExistence(timeout: 20))
        shot("40-progress")

        button("day-2027-01-19").tap()
        let reading = app.buttons.matching(identifier: "habit-reading").element(boundBy: 0)
        XCTAssertTrue(app.navigationBars["Вторник, 19 января"].waitForExistence(timeout: 5))
        shot("41-day")
        XCTAssertTrue(reading.exists)
        app.buttons["Готово"].tap()

        app.swipeUp()
        shot("42-badges")
    }

    func testDarkMode() {
        launch(day: "2027-01-20", history: true, dark: true)
        XCTAssertTrue(button("habit-study").waitForExistence(timeout: 20))
        button("habit-study").tap()
        shot("50-dark-today")
        app.tabBars.buttons["Прогресс"].tap()
        shot("51-dark-progress")
        app.tabBars.buttons["Расходы"].tap()
        shot("52-dark-expenses")
        app.tabBars.buttons["Настройки"].tap()
        shot("53-dark-settings")
        XCUIDevice.shared.appearance = .light
    }

    func testAddEditAndDeleteExpense() {
        launch(day: "2027-01-20")
        XCTAssertTrue(button("today-add-expense").waitForExistence(timeout: 20))
        button("today-add-expense").tap()

        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        XCTAssertFalse(button("save-expense").isEnabled)
        amount.typeText("12500")
        button("category-cafe").tap()
        shot("20-new-expense")
        button("save-expense").tap()

        app.tabBars.buttons["Расходы"].tap()
        let total = app.staticTexts["month-total"]
        XCTAssertTrue(total.waitForExistence(timeout: 5))
        XCTAssertEqual(total.label, "12\u{A0}500\u{A0}₸")

        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Кафе'")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.tap()
        XCTAssertTrue(app.buttons["Удалить трату"].waitForExistence(timeout: 5))
        button("category-food").tap()
        button("save-expense").tap()

        let edited = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Продукты'")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 5))
        edited.tap()
        app.buttons["Удалить трату"].tap()
        app.buttons["Удалить"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Трат пока нет"].waitForExistence(timeout: 5))
    }

    func testExpensesOverview() {
        launch(day: "2027-01-20", history: true)
        app.tabBars.buttons["Расходы"].tap()
        XCTAssertTrue(app.staticTexts["month-total"].waitForExistence(timeout: 20))
        shot("21-expenses")
        app.swipeUp()
        shot("22-expenses-list")
        app.swipeDown()

        button("edit-limit").tap()
        let amount = app.textFields["amount"]
        XCTAssertTrue(amount.waitForExistence(timeout: 5))
        shot("23-limit")
        amount.typeText("0")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '1\u{A0}500\u{A0}000'")).firstMatch
            .waitForExistence(timeout: 5))
    }

    func testRenameHabit() {
        launch(day: "2027-01-20", history: true)
        app.tabBars.buttons["Настройки"].tap()
        shot("10-settings")
        button("edit-reading").tap()

        let name = app.textFields["habit-name"]
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        shot("11-habit-editor")
        name.tap()
        name.typeText(" вечером")
        app.buttons["Сохранить"].tap()
        XCTAssertTrue(app.staticTexts["Чтение вечером"].waitForExistence(timeout: 5))
    }
}
