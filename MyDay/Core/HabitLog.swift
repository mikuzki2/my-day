import Foundation

struct Streak: Equatable {
    var current = 0
    var best = 0
}

enum DayStatus: Equatable {
    /// До первого дня в приложении или в будущем.
    case outside
    case rest
    /// Сегодня, ещё ничего не отмечено.
    case waiting
    case empty
    case partial
    case full
}

/// Считает серии и очки по отметкам. Ничего не хранит отдельно,
/// поэтому снятая по ошибке галочка честно возвращает всё назад.
struct HabitLog {
    static let pointsPerMark = 10
    static let pointsPerFullDay = 10

    let habits: [Habit]
    let today: Day
    let firstDay: Day
    /// Дни, когда отмечена хотя бы одна привычка.
    let streak: Streak
    let fullDays: Int
    let points: Int
    /// Было ли возвращение после перерыва в два дня и больше.
    let hasComeback: Bool

    private let daysByHabit: [UUID: Set<Day>]

    init(habits: [Habit], marks: Set<Mark>, today: Day) {
        var daysByHabit: [UUID: Set<Day>] = [:]
        var firstDay = today
        var markCount = 0
        for mark in marks where mark.day <= today {
            daysByHabit[mark.habit, default: []].insert(mark.day)
            firstDay = min(firstDay, mark.day)
            markCount += 1
        }
        for habit in habits { firstDay = min(firstDay, habit.start) }

        var streak = Streak()
        var fullDays = 0
        var missedInRow = 0
        var hasStarted = false
        var hasComeback = false

        for ordinal in firstDay.ordinal...today.ordinal {
            let day = Day(ordinal: ordinal)
            let planned = habits.filter { $0.isPlanned(on: day) }
            let isDone = habits.contains { daysByHabit[$0.id]?.contains(day) == true }
            if isDone {
                streak.current += 1
                streak.best = max(streak.best, streak.current)
                if hasStarted && missedInRow >= 2 { hasComeback = true }
                hasStarted = true
                missedInRow = 0
                if !planned.isEmpty && planned.allSatisfy({ daysByHabit[$0.id]?.contains(day) == true }) {
                    fullDays += 1
                }
            } else if !planned.isEmpty && day != today {
                streak.current = 0
                missedInRow += 1
            }
        }

        self.habits = habits
        self.today = today
        self.firstDay = firstDay
        self.daysByHabit = daysByHabit
        self.streak = streak
        self.fullDays = fullDays
        self.hasComeback = hasComeback
        points = markCount * Self.pointsPerMark + fullDays * Self.pointsPerFullDay
    }

    func isDone(_ habit: Habit, on day: Day) -> Bool {
        daysByHabit[habit.id]?.contains(day) == true
    }

    func isFullDay(_ day: Day) -> Bool {
        let planned = habits.filter { $0.isPlanned(on: day) }
        return !planned.isEmpty && planned.allSatisfy { isDone($0, on: day) }
    }

    /// Серия одной привычки. Дни отдыха пропускаются, сегодняшний день ещё не считается пропуском.
    func streak(of habit: Habit) -> Streak {
        let done = daysByHabit[habit.id] ?? []
        let first = min(habit.start, done.min() ?? habit.start)
        guard first <= today else { return Streak() }
        var result = Streak()
        for ordinal in first.ordinal...today.ordinal {
            let day = Day(ordinal: ordinal)
            if done.contains(day) {
                result.current += 1
                result.best = max(result.best, result.current)
            } else if day != today && habit.isPlanned(on: day) {
                result.current = 0
            }
        }
        return result
    }

    func count(of kind: HabitKind) -> Int {
        habits.filter { $0.kind == kind }.reduce(0) { $0 + (daysByHabit[$1.id]?.count ?? 0) }
    }

    func status(of day: Day) -> DayStatus {
        guard day >= firstDay && day <= today else { return .outside }
        let planned = habits.filter { $0.isPlanned(on: day) }
        if habits.contains(where: { isDone($0, on: day) }) {
            return planned.allSatisfy { isDone($0, on: day) } ? .full : .partial
        }
        if planned.isEmpty { return .rest }
        return day == today ? .waiting : .empty
    }

    /// Привычки, которые показываем для дня: действовавшие тогда или отмеченные.
    func habitsShown(on day: Day) -> [Habit] {
        habits.filter { habit in
            if isDone(habit, on: day) { return true }
            if let archivedOn = habit.archivedOn, day >= archivedOn { return false }
            return day >= habit.start
        }
    }
}
