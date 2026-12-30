import Foundation

/// Русские даты, суммы и окончания.
enum Russian {
    static let locale = Locale(identifier: "ru_RU")

    static let weekdaysShort = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    static let weekdaysFull = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
    private static let onWeekday = [
        "в понедельник", "во вторник", "в среду", "в четверг", "в пятницу", "в субботу", "в воскресенье",
    ]

    static func onDay(_ day: Day) -> String { onWeekday[day.weekday - 1] }

    /// «1 день», «3 дня», «5 дней».
    static func plural(_ count: Int, _ one: String, _ few: String, _ many: String) -> String {
        let tens = abs(count) % 100
        let units = abs(count) % 10
        if (11...14).contains(tens) { return many }
        if units == 1 { return one }
        return (2...4).contains(units) ? few : many
    }

    static func days(_ count: Int) -> String {
        "\(count) \(plural(count, "день", "дня", "дней"))"
    }

    static func points(_ count: Int) -> String {
        "\(grouped(count)) \(plural(count, "очко", "очка", "очков"))"
    }

    /// «Пн, Ср, Пт» или «Каждый день».
    static func schedule(_ weekdays: Set<Int>) -> String {
        if weekdays.count == 7 { return "Каждый день" }
        return weekdays.sorted().map { weekdaysShort[$0 - 1] }.joined(separator: ", ")
    }

    // MARK: Даты

    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = format
        return formatter
    }

    private static let dayMonthFormatter = formatter("d MMMM")
    private static let fullDayFormatter = formatter("EEEE, d MMMM")
    private static let monthFormatter = formatter("LLLL yyyy")

    private static func date(_ day: Day) -> Date {
        Date(timeIntervalSince1970: TimeInterval(day.ordinal) * 86_400 + 43_200)
    }

    static func dayMonth(_ day: Day) -> String { dayMonthFormatter.string(from: date(day)) }
    static func fullDay(_ day: Day) -> String { fullDayFormatter.string(from: date(day)).capitalizedFirst }
    static func month(_ month: Month) -> String { monthFormatter.string(from: date(month.firstDay)).capitalizedFirst }

    // MARK: Числа

    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        formatter.usesGroupingSeparator = true
        formatter.groupingSize = 3
        formatter.groupingSeparator = "\u{00A0}"
        return formatter
    }()

    static func grouped(_ value: Int) -> String {
        numberFormatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    static func tenge(_ value: Int) -> String { "\(grouped(value))\u{00A0}₸" }

    /// Оставляет в поле суммы только цифры и разбивает их на разряды: «12 500».
    static func amountInput(_ text: String) -> String {
        guard let value = amount(from: text) else { return "" }
        return grouped(value)
    }

    static func amount(from text: String) -> Int? {
        let digits = text.filter { $0.isASCII && $0.isNumber }.prefix(9)
        guard let value = Int(digits), value > 0 else { return nil }
        return value
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
