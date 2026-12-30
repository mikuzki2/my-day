import SwiftUI

/// Карточка привычки: одно касание ставит отметку, второе снимает.
struct HabitRow: View {
    @Environment(AppStore.self) private var store

    let habit: Habit
    let day: Day

    private var isDone: Bool { store.log.isDone(habit, on: day) }
    private var hasStarted: Bool { day >= habit.start }

    var body: some View {
        Button {
            withAnimation(.bouncy(duration: 0.35)) { store.toggle(habit, on: day) }
        } label: {
            HStack(spacing: 14) {
                Image(systemName: habit.symbol)
                    .font(.title3)
                    .foregroundStyle(isDone ? Color.onTint : habit.tint.color)
                    .frame(width: 48, height: 48)
                    .background(isDone ? habit.tint.color : habit.tint.color.opacity(0.15), in: .circle)

                VStack(alignment: .leading, spacing: 3) {
                    Text(habit.name)
                        .font(.headline)
                        .foregroundStyle(Color.primary)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(Color.secondary)
                }
                .multilineTextAlignment(.leading)

                Spacer(minLength: 8)

                if hasStarted {
                    Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 32, weight: isDone ? .semibold : .light))
                        .foregroundStyle(isDone ? habit.tint.color : Color.secondary)
                        .contentTransition(.symbolEffect(.replace))
                        .symbolEffect(.bounce, value: isDone)
                }
            }
            .cardStyle()
        }
        .buttonStyle(PressableStyle())
        .disabled(!hasStarted)
        .sensoryFeedback(trigger: isDone) { _, done in
            done ? .success : .impact(weight: .light)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(habit.name)
        .accessibilityValue(hasStarted ? (isDone ? "Отмечено. \(detail)" : "Не отмечено. \(detail)") : detail)
        .accessibilityAddTraits(isDone ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("habit-\(habit.kind.rawValue)")
    }

    private var detail: String {
        guard hasStarted else {
            let left = habit.start - day
            return "Старт \(Russian.dayMonth(habit.start)), " + (left == 1 ? "уже завтра" : "через \(Russian.days(left))")
        }
        if day != store.today {
            return isDone ? "Сделано" : (habit.isPlanned(on: day) ? "Не отмечено" : "День отдыха")
        }
        let streak = store.log.streak(of: habit)
        if !isDone && !habit.isPlanned(on: day) {
            guard let next = habit.nextPlannedDay(after: day) else { return "День отдыха" }
            return "Отдых, дальше \(Russian.onDay(next))"
        }
        if streak.current == 0 { return "Начни с малого" }
        if streak.best > streak.current { return "Серия \(streak.current), рекорд \(streak.best)" }
        return streak.current == 1 ? "Серия началась" : "Серия \(streak.current), это рекорд"
    }
}
