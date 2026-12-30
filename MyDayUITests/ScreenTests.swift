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
        XCTAssertTrue(button("habit-study").isSelected)
        shot("02-marked")

        button("habit-study").tap()
        XCTAssertFalse(button("habit-study").isSelected)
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
