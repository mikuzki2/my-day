import Foundation
import UserNotifications

/// Локальные уведомления: одно в день и сигнал об окончании таймера.
/// Сервер и платный аккаунт для них не нужны.
enum Reminders {
    private static let timerID = "lazy-timer"
    private static func dailyID(_ weekday: Int) -> String { "daily-\(weekday)" }

    @discardableResult
    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }

    static func isDenied() async -> Bool {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .denied
    }

    /// Ставит семь повторяющихся уведомлений, по одному на день недели.
    /// Так текст меняется, а напоминания приходят, даже если приложение давно не открывали.
    static func apply(_ settings: ReminderSettings) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (1...7).map(dailyID))
        guard settings.isOn else { return }

        for weekday in 1...7 {
            if Task.isCancelled { return }
            let content = UNMutableNotificationContent()
            content.title = "Мой день"
            content.body = Phrases.reminders[weekday - 1]
            content.sound = .default

            let trigger = UNCalendarNotificationTrigger(dateMatching: dateParts(weekday, settings), repeats: true)
            try? await center.add(UNNotificationRequest(identifier: dailyID(weekday), content: content, trigger: trigger))
        }
    }

    /// У Apple неделя начинается с воскресенья: 1 — воскресенье, 2 — понедельник.
    static func dateParts(_ weekday: Int, _ settings: ReminderSettings) -> DateComponents {
        DateComponents(hour: settings.hour, minute: settings.minute, weekday: weekday % 7 + 1)
    }

    static func scheduleTimerEnd(_ timer: LazyTimer) async {
        let seconds = timer.end.timeIntervalSinceNow
        guard seconds > 0 else { return }
        let content = UNMutableNotificationContent()
        content.title = "Пять минут прошли"
        content.body = "Самое трудное, начало, уже позади. Можно закончить или продолжить."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        try? await UNUserNotificationCenter.current()
            .add(UNNotificationRequest(identifier: timerID, content: content, trigger: trigger))
    }

    static func cancelTimerEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [timerID])
    }
}
