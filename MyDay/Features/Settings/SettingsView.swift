import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var editedHabit: Habit?
    @State private var isEditingLimit = false
    @State private var notificationsDenied = false

    var body: some View {
        NavigationStack {
            Form {
                habits
                reminder
                limit
            }
            .navigationTitle("Настройки")
            .sheet(item: $editedHabit) { habit in
                HabitEditor(habit: habit, draft: store.draft(for: habit))
            }
            .sheet(isPresented: $isEditingLimit) { LimitEditor() }
        }
        .task(id: scenePhase) { notificationsDenied = await Reminders.isDenied() }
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

    private var reminder: some View {
        Section {
            Toggle("Напоминать раз в день", isOn: Binding(
                get: { store.data.reminder.isOn },
                set: { isOn in
                    var settings = store.data.reminder
                    settings.isOn = isOn
                    store.setReminder(settings)
                }
            ))
            if store.data.reminder.isOn {
                DatePicker("Время", selection: reminderTime, displayedComponents: .hourAndMinute)
                if notificationsDenied {
                    Button("Разрешить уведомления в настройках iPhone") {
                        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                    }
                }
            }
        } header: {
            Text("Напоминание")
        } footer: {
            if store.data.reminder.isOn && notificationsDenied {
                Text("Сейчас уведомления для приложения выключены, поэтому напоминание не придёт.")
            }
        }
    }

    private var reminderTime: Binding<Date> {
        Binding(
            get: {
                let settings = store.data.reminder
                return Calendar.current.date(
                    bySettingHour: settings.hour, minute: settings.minute, second: 0, of: Date()
                ) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                var settings = store.data.reminder
                settings.hour = parts.hour ?? settings.hour
                settings.minute = parts.minute ?? settings.minute
                store.setReminder(settings)
            }
        )
    }

    private var limit: some View {
        Section {
            Button {
                isEditingLimit = true
            } label: {
                LabeledContent("Лимит на месяц") {
                    Text(store.limit(for: store.today.month).map(Russian.tenge) ?? "Не задан")
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        } header: {
            Text("Расходы")
        } footer: {
            Text("Все данные хранятся только на этом iPhone. Новую версию ставь поверх старой: если удалить приложение, данные удалятся вместе с ним.")
                .padding(.top, 12)
        }
    }
}
