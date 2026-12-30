import UserNotifications
import XCTest
@testable import MyDay

@MainActor
final class RewardTests: XCTestCase {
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

    private func earned(_ store: AppStore) -> Set<String> {
        Set(store.badges.filter(\.isEarned).map(\.id))
    }

    // MARK: Уровни

    func testLevels() {
        XCTAssertEqual((1...5).map(Level.threshold), [0, 50, 125, 225, 350])
        XCTAssertEqual(Level(points: 0).number, 1)
        XCTAssertEqual(Level(points: 49).number, 1)
        XCTAssertEqual(Level(points: 50).number, 2)
        XCTAssertEqual(Level(points: 125).number, 3)
        XCTAssertEqual(Level(points: 80).pointsLeft, 45)
        XCTAssertEqual(Level(points: 80).progress, 0.4, accuracy: 0.001)
    }

    // MARK: Значки

    func testFirstDayAndFirstWorkout() {
        let store = makeStore("2027-01-04")
        XCTAssertTrue(earned(store).isEmpty)

        store.toggle(store.activeHabits[0], on: store.today)
        XCTAssertEqual(store.celebration?.badges.map(\.id), ["first-day"])
        XCTAssertNotNil(store.cheer)
        store.celebration = nil

        store.toggle(store.activeHabits[1], on: store.today)
        XCTAssertEqual(store.celebration?.badges.map(\.id), ["first-workout"])
        store.celebration = nil

        let confetti = store.confetti
        store.toggle(store.activeHabits[2], on: store.today)
        XCTAssertEqual(store.celebration?.badges.map(\.id), ["full-day"])
        XCTAssertGreaterThan(store.confetti, confetti)
        XCTAssertEqual(store.log.points, 40)
    }

    func testUndoTakesBadgeBackAndDoesNotRepeatCelebration() {
        let store = makeStore("2027-01-05")
        let study = store.activeHabits[0]
        store.toggle(study, on: store.today)
        store.celebration = nil
        store.toggle(study, on: store.today)
        XCTAssertFalse(earned(store).contains("first-day"))
        store.toggle(study, on: store.today)
        XCTAssertTrue(earned(store).contains("first-day"))
        XCTAssertNil(store.celebration, "Второй раз не поздравляем")
    }

    func testStreakBadges() {
        let first = makeStore("2027-01-01")
        first.toggle(first.activeHabits[0], on: first.today)
        let store = makeStore("2027-01-30")
        for offset in 1...29 { store.toggle(store.activeHabits[0], on: Day("2027-01-01")! + offset) }
        XCTAssertEqual(store.log.streak, Streak(current: 30, best: 30))
        XCTAssertTrue(earned(store).isSuperset(of: ["first-day", "streak-3", "streak-7", "streak-14", "streak-30", "study-20"]))
        XCTAssertFalse(earned(store).contains("streak-100"))
        XCTAssertGreaterThan(store.level.number, 1)
    }

    // MARK: Таймер

    func testTimerSurvivesRestartAndGivesBadge() {
        let store = makeStore("2027-01-05")
        store.startTimer(for: store.activeHabits[0], step: "Открой тетрадь")
        XCTAssertEqual(store.data.timer!.end.timeIntervalSince(store.data.timer!.start), 300)

        let reopened = makeStore("2027-01-05")
        XCTAssertEqual(reopened.data.timer?.step, "Открой тетрадь")
        reopened.finishTimer()
        reopened.finishTimer()
        XCTAssertEqual(reopened.data.finishedTimers, 1, "Один таймер засчитывается один раз")
        XCTAssertTrue(earned(reopened).contains("timer"))
        reopened.clearTimer()
        XCTAssertNil(reopened.data.timer)
    }

    func testOldTimerIsDropped() {
        let store = makeStore("2027-01-05")
        store.startTimer(for: store.activeHabits[0], step: "Шаг")
        let end = store.data.timer!.end
        store.dropStaleTimer(at: end.addingTimeInterval(60))
        XCTAssertNotNil(store.data.timer)
        store.dropStaleTimer(at: end.addingTimeInterval(4 * 3600))
        XCTAssertNil(store.data.timer)
    }

    // MARK: Фразы и напоминания

    func testEveryHabitHasTinySteps() {
        let store = makeStore("2027-01-05")
        for habit in store.activeHabits { XCTAssertGreaterThan(habit.tinySteps.count, 1) }

        var draft = store.draft(for: store.activeHabits[2])
        draft.name = "Английский"
        draft.firstStep = "Открой словарь"
        store.save(draft, for: store.activeHabits[2].id)
        let steps = store.activeHabits[2].tinySteps
        XCTAssertEqual(steps.first, "Открой словарь")
        XCTAssertFalse(steps.contains { $0.contains("книгу") }, "Шаги про книгу для другой привычки не подходят")
    }

    func testGreetingAfterBreakIsKind() {
        let first = makeStore("2027-01-01")
        first.toggle(first.activeHabits[0], on: first.today)
        let later = makeStore("2027-01-05")
        XCTAssertTrue(Phrases.comeback.contains(Phrases.greeting(log: later.log, hour: 10)))
    }

    func testReminderComesOncePerDay() {
        let settings = ReminderSettings(isOn: true, hour: 21, minute: 30)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        XCTAssertEqual(Phrases.reminders.count, 7)

        let monday = Day("2027-01-04")!
        for weekday in 1...7 {
            let parts = Reminders.dateParts(weekday, settings)
            XCTAssertEqual(parts.hour, 21)
            XCTAssertEqual(parts.minute, 30)
            let system = calendar.component(.weekday, from: (monday + (weekday - 1)).localDate)
            XCTAssertEqual(parts.weekday, system)
        }
    }

    func testReminderSettingsAreSaved() {
        let store = makeStore("2027-01-05")
        XCTAssertEqual(store.data.reminder, ReminderSettings(isOn: true, hour: 20, minute: 0))
        store.setReminder(ReminderSettings(isOn: false, hour: 8, minute: 15))
        XCTAssertEqual(makeStore("2027-01-05").data.reminder, ReminderSettings(isOn: false, hour: 8, minute: 15))
    }
}
