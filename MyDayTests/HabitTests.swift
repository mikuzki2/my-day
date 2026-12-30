import XCTest
@testable import MyDay

@MainActor
final class HabitTests: XCTestCase {
    private var files: [URL] = []

    override func tearDown() async throws {
        for file in files { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        files = []
    }

    private func makeStorage() -> Storage {
        let file = URL.temporaryDirectory.appending(path: "\(UUID().uuidString)/data.json")
        files.append(file)
        return Storage(file: file)
    }

    private func day(_ text: String) -> Day { Day(text)! }

    private func makeStore(_ text: String, storage: Storage? = nil) -> AppStore {
        let date = day(text).localDate
        return AppStore(storage: storage ?? makeStorage()) { date }
    }

    private func habit(_ weekdays: Set<Int>, start: String) -> Habit {
        Habit(kind: .sport, name: "Спорт", symbol: "star", tint: .orange, start: day(start),
              schedule: [SchedulePeriod(from: day(start), weekdays: weekdays)])
    }

    private func log(_ habits: [Habit], _ marks: [(Habit, String)], today: String) -> HabitLog {
        HabitLog(habits: habits, marks: Set(marks.map { Mark(habit: $0.0.id, day: day($0.1)) }), today: day(today))
    }

    // MARK: Начальные привычки

    func testDefaults() {
        let store = makeStore("2026-12-30")
        XCTAssertEqual(store.activeHabits.map(\.name), ["Учёба", "Спорт", "Чтение"])
        let sport = store.activeHabits[1]
        XCTAssertEqual(sport.start, day("2027-01-04"))
        XCTAssertFalse(sport.isPlanned(on: day("2027-01-01")), "До 4 января зала нет")
        XCTAssertTrue(sport.isPlanned(on: day("2027-01-04")))
        XCTAssertFalse(sport.isPlanned(on: day("2027-01-05")))
        XCTAssertTrue(sport.isPlanned(on: day("2027-01-06")))
        XCTAssertTrue(sport.isPlanned(on: day("2027-01-08")))
        XCTAssertEqual(store.remainingToday.map(\.name), ["Учёба", "Чтение"])
    }

    // MARK: Серии

    func testRestDaysKeepStreak() {
        let sport = habit([1, 3, 5], start: "2027-01-04")
        let log = log([sport], [(sport, "2027-01-04"), (sport, "2027-01-06"), (sport, "2027-01-08")], today: "2027-01-10")
        XCTAssertEqual(log.streak(of: sport), Streak(current: 3, best: 3))
        XCTAssertEqual(log.streak, Streak(current: 3, best: 3))
        XCTAssertEqual(log.status(of: day("2027-01-05")), .rest)
    }

    func testTodayIsNotMissedYet() {
        let sport = habit([1, 3, 5], start: "2027-01-04")
        let log = log([sport], [(sport, "2027-01-04")], today: "2027-01-06")
        XCTAssertEqual(log.streak(of: sport).current, 1)
        XCTAssertEqual(log.status(of: day("2027-01-06")), .waiting)
    }

    func testMissedDayResetsStreakButKeepsRecord() {
        let sport = habit([1, 3, 5], start: "2027-01-04")
        let log = log([sport], [(sport, "2027-01-04"), (sport, "2027-01-06"), (sport, "2027-01-11")], today: "2027-01-12")
        XCTAssertEqual(log.streak(of: sport), Streak(current: 1, best: 2))
        XCTAssertEqual(log.status(of: day("2027-01-08")), .empty)
    }

    func testExtraWorkoutOnRestDayCounts() {
        let sport = habit([1, 3, 5], start: "2027-01-04")
        let log = log([sport], [(sport, "2027-01-04"), (sport, "2027-01-05")], today: "2027-01-05")
        XCTAssertEqual(log.streak(of: sport).current, 2)
        XCTAssertEqual(log.status(of: day("2027-01-05")), .full)
    }

    func testOneHabitIsEnoughForDayStreak() {
        let study = habit(Set(1...7), start: "2027-01-04")
        let reading = habit(Set(1...7), start: "2027-01-04")
        let log = log([study, reading],
                      [(study, "2027-01-04"), (reading, "2027-01-05"), (study, "2027-01-06"), (reading, "2027-01-06")],
                      today: "2027-01-06")
        XCTAssertEqual(log.streak, Streak(current: 3, best: 3))
        XCTAssertEqual(log.streak(of: study).current, 1)
        XCTAssertEqual(log.status(of: day("2027-01-04")), .partial)
        XCTAssertEqual(log.status(of: day("2027-01-06")), .full)
        XCTAssertEqual(log.fullDays, 1)
        XCTAssertEqual(log.points, 4 * 10 + 10)
    }

    func testChangingDaysDoesNotRewriteHistory() {
        var sport = habit([1, 3, 5], start: "2027-01-04")
        sport.setWeekdays([2, 4], from: day("2027-01-11"))
        XCTAssertTrue(sport.isPlanned(on: day("2027-01-08")), "Прошлая пятница остаётся тренировкой")
        XCTAssertFalse(sport.isPlanned(on: day("2027-01-15")))
        XCTAssertTrue(sport.isPlanned(on: day("2027-01-14")))

        let marks = ["2027-01-04", "2027-01-06", "2027-01-08", "2027-01-12"].map { (sport, $0) }
        XCTAssertEqual(log([sport], marks, today: "2027-01-13").streak(of: sport).current, 4)
    }

    func testChangingDaysBeforeStart() {
        var sport = habit([1, 3, 5], start: "2027-01-04")
        sport.setWeekdays([2, 4, 6], from: day("2026-12-30"))
        XCTAssertEqual(sport.schedule.count, 1)
        XCTAssertEqual(sport.nextPlannedDay(after: day("2026-12-30")), day("2027-01-05"))
    }

    func testComeback() {
        let study = habit(Set(1...7), start: "2027-01-01")
        XCTAssertFalse(log([study], [(study, "2027-01-01"), (study, "2027-01-03")], today: "2027-01-03").hasComeback)
        XCTAssertTrue(log([study], [(study, "2027-01-01"), (study, "2027-01-04")], today: "2027-01-04").hasComeback)
    }

    // MARK: Изменения

    func testToggleAndUndo() {
        let store = makeStore("2027-01-04")
        let study = store.activeHabits[0]
        store.toggle(study, on: store.today)
        XCTAssertTrue(store.log.isDone(study, on: store.today))
        XCTAssertEqual(store.log.points, 10)
        store.toggle(study, on: store.today)
        XCTAssertFalse(store.log.isDone(study, on: store.today))
        XCTAssertEqual(store.log.points, 0)
        store.toggle(study, on: store.today + 1)
        XCTAssertTrue(store.data.marks.isEmpty, "Будущее отметить нельзя")
    }

    func testRenameKeepsHistory() {
        let store = makeStore("2027-01-04")
        let reading = store.activeHabits[2]
        store.toggle(reading, on: store.today)
        var draft = store.draft(for: reading)
        draft.name = "  Английский "
        store.save(draft, for: reading.id)
        XCTAssertEqual(store.activeHabits[2].name, "Английский")
        XCTAssertTrue(store.log.isDone(store.activeHabits[2], on: store.today))
    }

    func testReplaceKeepsPoints() {
        let store = makeStore("2027-01-04")
        let reading = store.activeHabits[2]
        store.toggle(reading, on: store.today)
        store.replaceHabit(reading.id, with: HabitDraft(name: "Прогулка", start: store.today))
        XCTAssertEqual(store.activeHabits.map(\.name), ["Учёба", "Спорт", "Прогулка"])
        XCTAssertEqual(store.log.points, 10)
        XCTAssertFalse(store.log.isDone(store.activeHabits[2], on: store.today))
    }

    func testEmptyDraftIsIgnored() {
        let store = makeStore("2027-01-04")
        var draft = store.draft(for: store.activeHabits[0])
        draft.weekdays = []
        XCTAssertFalse(draft.isValid)
        store.save(draft, for: store.activeHabits[0].id)
        XCTAssertEqual(store.activeHabits[0].weekdays(on: store.today).count, 7)
    }

    // MARK: Хранение

    func testDataSurvivesRestart() {
        let storage = makeStorage()
        let first = makeStore("2027-01-04", storage: storage)
        first.toggle(first.activeHabits[0], on: first.today)
        let second = makeStore("2027-01-05", storage: storage)
        XCTAssertEqual(second.data, first.data)
        XCTAssertEqual(second.log.streak.current, 1)
    }

    func testDamagedFileFallsBackToPreviousVersion() throws {
        let storage = makeStorage()
        let store = makeStore("2027-01-04", storage: storage)
        // Отметка с наградой сохраняется в два приёма, поэтому сравниваем с точным предыдущим состоянием.
        store.toggle(store.activeHabits[0], on: store.today)
        let previous = store.data
        store.setLimit(100_000)
        XCTAssertNotEqual(store.data, previous)
        try Data("не json".utf8).write(to: storage.file)

        let restored = makeStore("2027-01-04", storage: storage)
        XCTAssertEqual(restored.data, previous, "Берём предыдущее сохранение")
        XCTAssertEqual(restored.data.marks.count, 1)
        let folder = try FileManager.default.contentsOfDirectory(atPath: storage.file.deletingLastPathComponent().path)
        XCTAssertTrue(folder.contains { $0.hasPrefix("my-day-damaged") }, "Повреждённый файл не удаляем")
    }

    func testOldFileWithoutNewFieldsOpens() throws {
        let data = AppData.initial(today: day("2027-01-04"))
        let object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(data)) as! [String: Any]
        let old = try JSONSerialization.data(withJSONObject: ["habits": object["habits"]!])
        XCTAssertEqual(try JSONDecoder().decode(AppData.self, from: old), data)
    }
}
