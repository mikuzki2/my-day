import Foundation

/// Календарный день без времени и часового пояса.
/// Внутри это номер дня от 1 января 1970 года, в файле хранится как «2027-01-04».
/// Поэтому поездки и перевод часов не сдвигают отметки.
struct Day: Hashable, Comparable, Identifiable {
    let ordinal: Int

    var id: Int { ordinal }

    init(ordinal: Int) {
        self.ordinal = ordinal
    }

    init(year: Int, month: Int, day: Int) {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let dayOfYear = (153 * (month > 2 ? month - 3 : month + 9) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        ordinal = era * 146_097 + dayOfEra - 719_468
    }

    init(_ date: Date, timeZone: TimeZone = .current) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year ?? 1970, month: parts.month ?? 1, day: parts.day ?? 1)
    }

    var components: (year: Int, month: Int, day: Int) {
        let z = ordinal + 719_468
        let era = (z >= 0 ? z : z - 146_096) / 146_097
        let dayOfEra = z - era * 146_097
        let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
        let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
        let shifted = (5 * dayOfYear + 2) / 153
        let day = dayOfYear - (153 * shifted + 2) / 5 + 1
        let month = shifted < 10 ? shifted + 3 : shifted - 9
        return (yearOfEra + era * 400 + (month <= 2 ? 1 : 0), month, day)
    }

    /// День недели: 1 — понедельник, 7 — воскресенье.
    var weekday: Int {
        let value = (ordinal + 3) % 7
        return (value < 0 ? value + 7 : value) + 1
    }

    var month: Month {
        let parts = components
        return Month(year: parts.year, month: parts.month)
    }

    /// Полдень этого дня по местному времени, нужен для выбора даты.
    var localDate: Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let parts = components
        return calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day, hour: 12)) ?? Date()
    }

    static func < (lhs: Day, rhs: Day) -> Bool { lhs.ordinal < rhs.ordinal }
    static func + (lhs: Day, rhs: Int) -> Day { Day(ordinal: lhs.ordinal + rhs) }
    static func - (lhs: Day, rhs: Int) -> Day { Day(ordinal: lhs.ordinal - rhs) }
    static func - (lhs: Day, rhs: Day) -> Int { lhs.ordinal - rhs.ordinal }
}

extension Day: CustomStringConvertible {
    var description: String {
        let parts = components
        return String(format: "%04d-%02d-%02d", parts.year, parts.month, parts.day)
    }

    init?(_ text: String) {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        self.init(year: parts[0], month: parts[1], day: parts[2])
        // Отсекает несуществующие даты вроде 2027-02-30.
        guard description == text else { return nil }
    }
}

extension Day: Codable {
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let text = try container.decode(String.self)
        guard let day = Day(text) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Неверная дата: \(text)")
        }
        self = day
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}

struct Month: Hashable, Comparable, Codable {
    let year: Int
    let month: Int

    init(year: Int, month: Int) {
        self.year = year
        self.month = month
    }

    private var index: Int { year * 12 + month - 1 }

    func adding(_ months: Int) -> Month {
        let value = index + months
        return Month(year: value / 12, month: value % 12 + 1)
    }

    var firstDay: Day { Day(year: year, month: month, day: 1) }
    var lastDay: Day { adding(1).firstDay - 1 }
    var days: [Day] { (firstDay.ordinal...lastDay.ordinal).map(Day.init(ordinal:)) }

    static func < (lhs: Month, rhs: Month) -> Bool { lhs.index < rhs.index }
}
