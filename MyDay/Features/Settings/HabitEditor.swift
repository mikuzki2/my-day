import SwiftUI

/// Настройка привычки или замена её новой.
struct HabitEditor: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    let habit: Habit
    @State private var draft: HabitDraft
    @State private var isReplacing = false

    private static let symbols = [
        "book.fill", "graduationcap.fill", "dumbbell.fill", "figure.walk", "figure.run", "globe",
        "pencil", "laptopcomputer", "paintbrush.fill", "music.note", "leaf.fill", "drop.fill",
        "bed.double.fill", "fork.knife", "brain.head.profile", "star.fill",
    ]

    init(habit: Habit, draft: HabitDraft) {
        self.habit = habit
        _draft = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Название", text: $draft.name)
                        .accessibilityIdentifier("habit-name")
                } header: {
                    Text("Название")
                } footer: {
                    if isReplacing {
                        Text("«\(habit.name)» уйдёт с экрана, но её отметки и очки останутся.")
                    }
                }

                Section {
                    WeekdayPicker(selection: $draft.weekdays, tint: habit.tint.color)
                } header: {
                    Text("Дни")
                } footer: {
                    Text(draft.weekdays.isEmpty
                        ? "Выбери хотя бы один день."
                        : "Остальные дни для отдыха, серию они не обрывают. Новые дни действуют с сегодняшнего.")
                }

                Section("Значок") { symbolPicker }

                Section {
                    DatePicker("Начало", selection: startDate, displayedComponents: .date)
                }

                Section {
                    TextField("Например, открыть учебник", text: $draft.firstStep, axis: .vertical)
                } header: {
                    Text("Крошечный первый шаг")
                } footer: {
                    Text("Его подскажет кнопка «Мне лень». Можно не заполнять.")
                }

                if !isReplacing {
                    Section {
                        Button("Заменить новой привычкой") {
                            withAnimation {
                                isReplacing = true
                                draft = HabitDraft(weekdays: draft.weekdays, start: store.today)
                            }
                        }
                    }
                }
            }
            .navigationTitle(isReplacing ? "Новая привычка" : "Привычка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        if isReplacing {
                            store.replaceHabit(habit.id, with: draft)
                        } else {
                            store.save(draft, for: habit.id)
                        }
                        dismiss()
                    }
                    .disabled(!draft.isValid)
                }
            }
        }
    }

    private var startDate: Binding<Date> {
        Binding(get: { draft.start.localDate }, set: { draft.start = Day($0) })
    }

    private var symbolPicker: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
            ForEach(Self.symbols, id: \.self) { symbol in
                let isSelected = draft.symbol == symbol
                Button {
                    draft.symbol = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.title3)
                        .foregroundStyle(isSelected ? Color.onTint : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isSelected ? habit.tint.color : Color.track, in: .rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

struct WeekdayPicker: View {
    @Binding var selection: Set<Int>
    let tint: Color

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { weekday in
                let isSelected = selection.contains(weekday)
                Button {
                    if selection.remove(weekday) == nil { selection.insert(weekday) }
                } label: {
                    Text(Russian.weekdaysShort[weekday - 1])
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isSelected ? Color.onTint : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(isSelected ? tint : Color.track, in: .rect(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Russian.weekdaysFull[weekday - 1])
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
