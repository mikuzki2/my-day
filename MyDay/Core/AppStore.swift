import Foundation
import Observation

/// Единственное место, где меняются данные. Каждое изменение сразу пишется на диск.
@MainActor
@Observable
final class AppStore {
    private(set) var data: AppData
    private(set) var today: Day
    private(set) var log: HabitLog
    var saveFailed = false
    /// Фраза после отметки, до конца дня или до следующей.
    var cheer: String?
    /// Карточка с новыми значками или уровнем.
    var celebration: Celebration?
    /// Каждое увеличение запускает залп конфетти.
    var confetti = 0

    @ObservationIgnored private let storage: Storage
    @ObservationIgnored private let clock: () -> Date

    init(storage: Storage, clock: @escaping () -> Date = { Date() }) {
        self.storage = storage
        self.clock = clock
        let today = Day(clock())
        let saved = storage.load()
        let data = saved ?? AppData.initial(today: today)
        self.today = today
        self.data = data
        log = HabitLog(habits: data.habits, marks: data.marks, today: today)
        if saved == nil { save() }
    }

    var now: Date { clock() }

    /// Вызывается при возвращении в приложение и в полночь.
    func refreshToday() {
        let current = Day(clock())
        guard current != today else { return }
        today = current
        cheer = nil
        updateLog()
    }

    func change(_ edit: (inout AppData) -> Void) {
        var copy = data
        edit(&copy)
        guard copy != data else { return }
        data = copy
        updateLog()
        save()
    }

    private func updateLog() {
        log = HabitLog(habits: data.habits, marks: data.marks, today: today)
    }

    private func save() {
        do {
            try storage.save(data)
        } catch {
            saveFailed = true
        }
    }
}

// MARK: - Привычки

extension AppStore {
    var activeHabits: [Habit] { data.habits.filter { $0.archivedOn == nil } }

    /// Запланированные на сегодня, но ещё не отмеченные.
    var remainingToday: [Habit] {
        activeHabits.filter { $0.isPlanned(on: today) && !log.isDone($0, on: today) }
    }

    func toggle(_ habit: Habit, on day: Day) {
        guard day <= today else { return }
        let mark = Mark(habit: habit.id, day: day)
        if data.marks.contains(mark) {
            change { data in data.marks.remove(mark) }
            cheer = nil
            return
        }

        rewarding {
            change { data in data.marks.insert(mark) }
        }
        let isFullDay = log.isFullDay(day)
        if isFullDay { confetti += 1 }
        cheer = Phrases.next(from: isFullDay && day == today ? Phrases.fullDay : Phrases.afterMark, after: cheer)
    }

    func draft(for habit: Habit) -> HabitDraft {
        HabitDraft(
            name: habit.name, symbol: habit.symbol, firstStep: habit.firstStep,
            weekdays: habit.weekdays(on: today), start: habit.start
        )
    }

    func save(_ draft: HabitDraft, for id: UUID) {
        guard draft.isValid else { return }
        change { data in
            guard let index = data.habits.firstIndex(where: { $0.id == id }) else { return }
            data.habits[index].name = draft.name.trimmed
            data.habits[index].symbol = draft.symbol
            data.habits[index].firstStep = draft.firstStep.trimmed
            data.habits[index].start = draft.start
            data.habits[index].setWeekdays(draft.weekdays, from: today)
        }
    }

    /// Ставит на место привычки новую. Отметки и очки прежней сохраняются.
    func replaceHabit(_ id: UUID, with draft: HabitDraft) {
        guard draft.isValid else { return }
        change { data in
            guard let index = data.habits.firstIndex(where: { $0.id == id }) else { return }
            let old = data.habits[index]
            let new = Habit(
                kind: .custom, name: draft.name.trimmed, symbol: draft.symbol, tint: old.tint,
                firstStep: draft.firstStep.trimmed, start: draft.start,
                schedule: [SchedulePeriod(from: draft.start, weekdays: draft.weekdays)]
            )
            if data.marks.contains(where: { $0.habit == id }) {
                data.habits[index].archivedOn = today
                data.habits.insert(new, at: index + 1)
            } else {
                data.habits[index] = new
            }
            if data.timer?.habit == id { data.timer = nil }
        }
    }
}
