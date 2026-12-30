import Foundation

struct Level: Equatable {
    let number: Int
    let points: Int

    init(points: Int) {
        var number = 1
        while points >= Self.threshold(number + 1) { number += 1 }
        self.number = number
        self.points = points
    }

    /// Очки для уровня: 0, 50, 125, 225, 350… Каждый следующий чуть дальше.
    static func threshold(_ number: Int) -> Int {
        25 * (number - 1) * (number + 2) / 2
    }

    var pointsLeft: Int { Self.threshold(number + 1) - points }

    var progress: Double {
        let start = Self.threshold(number)
        return Double(points - start) / Double(Self.threshold(number + 1) - start)
    }

    var title: String {
        switch number {
        case 1: "Начало пути"
        case 2: "Разгон"
        case 3...4: "Свой ритм"
        case 5...7: "Уверенный ход"
        case 8...11: "Крепкая опора"
        case 12...19: "Мастер постоянства"
        default: "Легенда"
        }
    }
}

struct Badge: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let value: Int
    let target: Int

    var isEarned: Bool { value >= target }

    static func all(log: HabitLog, finishedTimers: Int) -> [Badge] {
        let best = log.streak.best
        let workouts = log.count(of: .sport)
        return [
            Badge(id: "first-day", title: "Первый день", detail: "Первая отметка", symbol: "sparkles", value: best, target: 1),
            Badge(id: "first-workout", title: "Первая тренировка", detail: "Начало положено", symbol: "dumbbell.fill", value: workouts, target: 1),
            Badge(id: "timer", title: "Лень не помеха", detail: "Пять минут по таймеру", symbol: "tortoise.fill", value: finishedTimers, target: 1),
            Badge(id: "full-day", title: "Всё за день", detail: "Все привычки дня", symbol: "checkmark.seal.fill", value: log.fullDays, target: 1),
            Badge(id: "streak-3", title: "Три подряд", detail: "Серия 3 дня", symbol: "flame", value: best, target: 3),
            Badge(id: "streak-7", title: "Неделя", detail: "Серия 7 дней", symbol: "flame.fill", value: best, target: 7),
            Badge(id: "comeback", title: "Снова в деле", detail: "Возвращение после паузы", symbol: "arrow.uturn.up", value: log.hasComeback ? 1 : 0, target: 1),
            Badge(id: "workouts-10", title: "Десять тренировок", detail: "Зал стал привычным", symbol: "figure.strengthtraining.traditional", value: workouts, target: 10),
            Badge(id: "streak-14", title: "Две недели", detail: "Серия 14 дней", symbol: "leaf.fill", value: best, target: 14),
            Badge(id: "study-20", title: "Двадцать дней учёбы", detail: "Знания копятся", symbol: "graduationcap.fill", value: log.count(of: .study), target: 20),
            Badge(id: "full-10", title: "Десять полных дней", detail: "Все привычки 10 раз", symbol: "star.fill", value: log.fullDays, target: 10),
            Badge(id: "streak-30", title: "Месяц", detail: "Серия 30 дней", symbol: "moon.stars.fill", value: best, target: 30),
            Badge(id: "workouts-50", title: "Пятьдесят тренировок", detail: "Это уже образ жизни", symbol: "trophy.fill", value: workouts, target: 50),
            Badge(id: "streak-100", title: "Сто дней", detail: "Серия 100 дней", symbol: "crown.fill", value: best, target: 100),
        ]
    }
}

/// Что показать на карточке поздравления.
struct Celebration: Equatable {
    var badges: [Badge]
    var level: Level?
}

extension AppStore {
    static let lazyDuration: TimeInterval = {
        #if DEBUG
        let seconds = UserDefaults.standard.double(forKey: "lazySeconds")
        if seconds > 0 { return seconds }
        #endif
        return 5 * 60
    }()

    var level: Level { Level(points: log.points) }
    var badges: [Badge] { Badge.all(log: log, finishedTimers: data.finishedTimers) }

    /// Выполняет действие и поздравляет, если появились новые значки или уровень.
    func rewarding(_ action: () -> Void) {
        let earnedBefore = Set(badges.filter(\.isEarned).map(\.id))
        let levelBefore = level.number
        action()

        let level = level
        let freshBadges = badges.filter {
            $0.isEarned && !earnedBefore.contains($0.id) && !data.celebrated.contains($0.id)
        }
        let levelKey = "level-\(level.number)"
        let isNewLevel = level.number > levelBefore && !data.celebrated.contains(levelKey)
        guard !freshBadges.isEmpty || isNewLevel else { return }

        change { data in
            data.celebrated.formUnion(freshBadges.map(\.id))
            if isNewLevel { data.celebrated.insert(levelKey) }
        }
        celebration = Celebration(badges: freshBadges, level: isNewLevel ? level : nil)
        confetti += 1
    }

    // MARK: Таймер «Мне лень»

    func startTimer(for habit: Habit, step: String, at start: Date = Date()) {
        let timer = LazyTimer(
            habit: habit.id, step: step, start: start, end: start.addingTimeInterval(Self.lazyDuration)
        )
        change { $0.timer = timer }
    }

    func finishTimer() {
        guard let timer = data.timer, !timer.isFinished else { return }
        rewarding {
            change { data in
                data.timer?.isFinished = true
                data.finishedTimers += 1
            }
        }
    }

    func clearTimer() {
        change { $0.timer = nil }
    }

    /// Таймер, забытый несколько часов назад, больше не показываем.
    func dropStaleTimer(at date: Date = Date()) {
        guard let timer = data.timer, date.timeIntervalSince(timer.end) > 3 * 3600 else { return }
        clearTimer()
    }

    // MARK: Напоминание

    func setReminder(_ settings: ReminderSettings) {
        change { $0.reminder = settings }
    }

    func syncReminder() async {
        if data.reminder.isOn && !data.askedForNotifications {
            await Reminders.requestPermission()
            change { $0.askedForNotifications = true }
        }
        await Reminders.apply(data.reminder)
    }
}
