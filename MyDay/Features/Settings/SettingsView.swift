import SwiftUI

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var editedHabit: Habit?

    var body: some View {
        NavigationStack {
            Form {
                habits
                about
            }
            .navigationTitle("Настройки")
            .sheet(item: $editedHabit) { habit in
                HabitEditor(habit: habit, draft: store.draft(for: habit))
            }
        }
    }

    private var habits: some View {
        Section("Привычки") {
            ForEach(store.activeHabits) { habit in
                Button {
                    editedHabit = habit
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: habit.symbol)
                            .foregroundStyle(habit.tint.color)
                            .frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(habit.name).foregroundStyle(Color.primary)
                            Text(Russian.schedule(habit.weekdays(on: store.today)))
                                .font(.subheadline)
                                .foregroundStyle(Color.secondary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("edit-\(habit.kind.rawValue)")
            }
        }
    }

    private var about: some View {
        Section {
        } footer: {
            Text("Все данные хранятся только на этом iPhone. Новую версию ставь поверх старой: если удалить приложение, данные удалятся вместе с ним.")
        }
    }
}
