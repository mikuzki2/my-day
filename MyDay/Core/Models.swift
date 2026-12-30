import Foundation

// MARK: - Привычки

enum HabitKind: String, Codable {
    case study, sport, reading, custom
}

/// Дни недели, действующие с указанной даты.
/// Прежние периоды сохраняются, чтобы новое расписание не ломало прошлые серии.
struct SchedulePeriod: Codable, Equatable {
    var from: Day
    var weekdays: Set<Int>
}

struct Habit: Codable, Identifiable, Equatable {
    var id = UUID()
    var kind: HabitKind
    var name: String
    var symbol: String
    var tint: HabitTint
    var firstStep = ""
    var start: Day
    var schedule: [SchedulePeriod]
    /// День, с которого привычка заменена другой. Её история остаётся.
    var archivedOn: Day?

    func weekdays(on day: Day) -> Set<Int> {
        let period = schedule.last { $0.from <= day } ?? schedule.first
        return period?.weekdays ?? []
    }

    func isPlanned(on day: Day) -> Bool {
        guard day >= start else { return false }
        if let archivedOn, day >= archivedOn { return false }
        return weekdays(on: day).contains(day.weekday)
    }

    mutating func setWeekdays(_ weekdays: Set<Int>, from day: Day) {
        guard weekdays != self.weekdays(on: day) || schedule.contains(where: { $0.from > day }) else { return }
        schedule.removeAll { $0.from >= day }
        schedule.append(SchedulePeriod(from: day, weekdays: weekdays))
    }

    func nextPlannedDay(after day: Day) -> Day? {
        (1...7).map { max(day, start - 1) + $0 }.first { isPlanned(on: $0) }
    }
}

enum HabitTint: String, Codable {
    case indigo, orange, blue
}

struct Mark: Codable, Hashable {
    var habit: UUID
    var day: Day
}

/// То, что можно поменять в настройках привычки.
struct HabitDraft: Equatable {
    var name = ""
    var symbol = "star.fill"
    var firstStep = ""
    var weekdays = Set(1...7)
    var start: Day

    var isValid: Bool { !name.trimmed.isEmpty && !weekdays.isEmpty }
}

// MARK: - Расходы

enum ExpenseCategory: String, Codable, CaseIterable, Identifiable {
    case food, cafe, transport, home, health, sport, clothes, fun, study, bills, gifts, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "Продукты"
        case .cafe: "Кафе"
        case .transport: "Транспорт"
        case .home: "Дом"
        case .health: "Здоровье"
        case .sport: "Спорт"
        case .clothes: "Одежда"
        case .fun: "Отдых"
        case .study: "Учёба"
        case .bills: "Связь"
        case .gifts: "Подарки"
        case .other: "Другое"
        }
    }

    var symbol: String {
        switch self {
        case .food: "cart.fill"
        case .cafe: "cup.and.saucer.fill"
        case .transport: "bus.fill"
        case .home: "house.fill"
        case .health: "cross.case.fill"
        case .sport: "dumbbell.fill"
        case .clothes: "tshirt.fill"
        case .fun: "gamecontroller.fill"
        case .study: "graduationcap.fill"
        case .bills: "wifi"
        case .gifts: "gift.fill"
        case .other: "ellipsis"
        }
    }
}

struct Expense: Codable, Identifiable, Equatable {
    var id = UUID()
    /// Целые тенге.
    var amount: Int
    var category: ExpenseCategory
    var comment = ""
    var day: Day
    var createdAt: Date
}

/// Месячный лимит, действующий с указанного месяца. `nil` означает «без лимита».
struct LimitPeriod: Codable, Equatable {
    var from: Month
    var amount: Int?
}

// MARK: - Напоминание и таймер

struct ReminderSettings: Codable, Equatable {
    var isOn = true
    var hour = 20
    var minute = 0
}

struct LazyTimer: Codable, Equatable {
    var habit: UUID
    var step: String
    var start: Date
    var end: Date
    var isFinished = false
}

// MARK: - Всё содержимое приложения

struct AppData: Equatable {
    var habits: [Habit]
    var marks: Set<Mark> = []
    var expenses: [Expense] = []
    var limits: [LimitPeriod] = []
    var reminder = ReminderSettings()
    var askedForNotifications = false
    var finishedTimers = 0
    /// Награды, которые уже поздравляли, чтобы не повторяться.
    var celebrated: Set<String> = []
    var timer: LazyTimer?

    static let gymStart = Day(year: 2027, month: 1, day: 4)

    static func initial(today: Day) -> AppData {
        let everyDay = Set(1...7)
        return AppData(habits: [
            Habit(
                kind: .study, name: "Учёба", symbol: "graduationcap.fill", tint: .indigo,
                start: today, schedule: [SchedulePeriod(from: today, weekdays: everyDay)]
            ),
            Habit(
                kind: .sport, name: "Спорт", symbol: "dumbbell.fill", tint: .orange,
                start: gymStart, schedule: [SchedulePeriod(from: gymStart, weekdays: [1, 3, 5])]
            ),
            Habit(
                kind: .reading, name: "Чтение", symbol: "book.fill", tint: .blue,
                start: today, schedule: [SchedulePeriod(from: today, weekdays: everyDay)]
            ),
        ])
    }
}

extension AppData: Codable {
    private enum Keys: String, CodingKey {
        case habits, marks, expenses, limits, reminder, askedForNotifications, finishedTimers, celebrated, timer
    }

    /// Недостающие поля получают значения по умолчанию,
    /// чтобы новая версия приложения открывала файлы старой.
    init(from decoder: Decoder) throws {
        let box = try decoder.container(keyedBy: Keys.self)
        habits = try box.decode([Habit].self, forKey: .habits)
        marks = try box.decodeIfPresent(Set<Mark>.self, forKey: .marks) ?? []
        expenses = try box.decodeIfPresent([Expense].self, forKey: .expenses) ?? []
        limits = try box.decodeIfPresent([LimitPeriod].self, forKey: .limits) ?? []
        reminder = try box.decodeIfPresent(ReminderSettings.self, forKey: .reminder) ?? ReminderSettings()
        askedForNotifications = try box.decodeIfPresent(Bool.self, forKey: .askedForNotifications) ?? false
        finishedTimers = try box.decodeIfPresent(Int.self, forKey: .finishedTimers) ?? 0
        celebrated = try box.decodeIfPresent(Set<String>.self, forKey: .celebrated) ?? []
        timer = try box.decodeIfPresent(LazyTimer.self, forKey: .timer)
    }

    func encode(to encoder: Encoder) throws {
        var box = encoder.container(keyedBy: Keys.self)
        try box.encode(habits, forKey: .habits)
        try box.encode(marks, forKey: .marks)
        try box.encode(expenses, forKey: .expenses)
        try box.encode(limits, forKey: .limits)
        try box.encode(reminder, forKey: .reminder)
        try box.encode(askedForNotifications, forKey: .askedForNotifications)
        try box.encode(finishedTimers, forKey: .finishedTimers)
        try box.encode(celebrated, forKey: .celebrated)
        try box.encodeIfPresent(timer, forKey: .timer)
    }
}
