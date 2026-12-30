#if DEBUG
import Foundation

/// Данные для автоматической проверки экранов. В готовый .ipa этот код не попадает.
///
/// Аргументы запуска: `-demoDay 2027-01-20` задаёт «сегодня»,
/// `-demoHistory YES` добавляет несколько недель отметок и трат.
enum DemoData {
    @MainActor
    static func storeFromLaunchArguments() -> AppStore? {
        let arguments = UserDefaults.standard
        guard let text = arguments.string(forKey: "demoDay"), let today = Day(text) else { return nil }

        let file = URL.temporaryDirectory.appending(path: "demo-\(UUID().uuidString)/my-day.json")
        let storage = Storage(file: file)
        var data = arguments.bool(forKey: "demoHistory") ? history(today: today) : AppData.initial(today: today)
        data.askedForNotifications = true
        try? storage.save(data)
        let launch = Date()
        let start = today.localDate
        return AppStore(storage: storage) { start.addingTimeInterval(Date().timeIntervalSince(launch)) }
    }

    static func history(today: Day) -> AppData {
        let first = today - 24
        var data = AppData.initial(today: first)
        let study = data.habits[0], sport = data.habits[1], reading = data.habits[2]

        for ordinal in first.ordinal..<today.ordinal {
            let day = Day(ordinal: ordinal)
            let age = today - day
            if age != 13 && age != 14 { data.marks.insert(Mark(habit: study.id, day: day)) }
            if age % 4 != 1 && age != 13 && age != 14 { data.marks.insert(Mark(habit: reading.id, day: day)) }
            if sport.isPlanned(on: day) { data.marks.insert(Mark(habit: sport.id, day: day)) }
        }

        let samples: [(Int, ExpenseCategory, String, Int)] = [
            (14_500, .food, "Продукты на неделю", 0), (1_800, .cafe, "Кофе", 0),
            (3_200, .transport, "Такси", 1), (25_000, .sport, "Абонемент", 2),
            (6_400, .cafe, "Обед с друзьями", 3), (9_900, .food, "", 5),
            (4_990, .bills, "Связь", 7), (18_000, .clothes, "Кроссовки", 9), (7_300, .food, "", 12),
        ]
        data.expenses = samples.map { amount, category, comment, age in
            let day = today - age
            return Expense(amount: amount, category: category, comment: comment, day: day, createdAt: day.localDate)
        }
        data.limits = [LimitPeriod(from: today.month, amount: 150_000)]
        // Старые награды уже поздравляли.
        let log = HabitLog(habits: data.habits, marks: data.marks, today: today)
        data.celebrated = Set(Badge.all(log: log, finishedTimers: 0).filter(\.isEarned).map(\.id))
        return data
    }
}
#endif
