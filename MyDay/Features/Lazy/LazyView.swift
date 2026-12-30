import SwiftUI

/// «Мне лень»: один крошечный шаг и таймер на пять минут.
struct LazyView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var chosenHabit: UUID?
    @State private var stepIndex = 0

    private var habits: [Habit] { store.remainingToday.isEmpty ? store.activeHabits : store.remainingToday }
    private var habit: Habit? { habits.first { $0.id == chosenHabit } ?? habits.first }

    var body: some View {
        NavigationStack {
            Group {
                if let timer = store.data.timer {
                    if timer.isFinished { finished(timer) } else { running(timer) }
                } else if let habit {
                    choice(habit)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.page)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .sensoryFeedback(.success, trigger: store.data.finishedTimers)
    }

    // MARK: Выбор шага

    private func choice(_ habit: Habit) -> some View {
        let steps = habit.tinySteps
        let step = steps[stepIndex % steps.count]
        return VStack(spacing: 20) {
            Text("Всё делать не нужно.\nТолько этот шаг:")
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            if habits.count > 1 { habitPicker(selected: habit) }

            Spacer(minLength: 0)
            VStack(spacing: 16) {
                Image(systemName: habit.symbol)
                    .font(.largeTitle)
                    .foregroundStyle(habit.tint.color)
                Text(step)
                    .font(.title.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .contentTransition(.opacity)
                    .accessibilityIdentifier("lazy-step")
                Button("Другой шаг") {
                    withAnimation { stepIndex += 1 }
                }
                .padding(.top, 4)
            }
            Spacer(minLength: 0)

            wideButton("Начать, всего 5 минут", identifier: "lazy-start") {
                store.startTimer(for: habit, step: step)
                if let timer = store.data.timer {
                    Task { await Reminders.scheduleTimerEnd(timer) }
                }
            }
        }
    }

    private func habitPicker(selected: Habit) -> some View {
        HStack(spacing: 8) {
            ForEach(habits) { habit in
                let isSelected = habit.id == selected.id
                Button {
                    withAnimation {
                        chosenHabit = habit.id
                        stepIndex = 0
                    }
                } label: {
                    Text(habit.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(isSelected ? Color.onTint : Color.primary)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(isSelected ? habit.tint.color : Color.card, in: .capsule)
                }
                .buttonStyle(PressableStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    // MARK: Таймер

    private func running(_ timer: LazyTimer) -> some View {
        let tint = habit(of: timer)?.tint.color ?? .brand
        return VStack(spacing: 28) {
            Spacer(minLength: 0)
            Text(timer.step)
                .font(.title2.weight(.semibold))
                .multilineTextAlignment(.center)
            ZStack {
                Circle().stroke(Color.track, lineWidth: 16)
                TimelineView(.periodic(from: timer.start, by: 0.5)) { timeline in
                    Circle()
                        .trim(from: 0, to: remaining(timer, at: timeline.date))
                        .stroke(tint, style: StrokeStyle(lineWidth: 16, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(.linear(duration: 0.5), value: timeline.date)
                }
                Text(timerInterval: timer.start...timer.end, countsDown: true)
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
            }
            .frame(width: 240, height: 240)
            Text("Телефон можно отложить, в конце придёт сигнал.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            Button("Остановить") {
                Reminders.cancelTimerEnd()
                store.clearTimer()
            }
            .frame(minHeight: 44)
        }
    }

    private func remaining(_ timer: LazyTimer, at date: Date) -> Double {
        let total = timer.end.timeIntervalSince(timer.start)
        return total > 0 ? min(max(timer.end.timeIntervalSince(date) / total, 0), 1) : 0
    }

    // MARK: Финиш

    private func finished(_ timer: LazyTimer) -> some View {
        let habit = habit(of: timer)
        return VStack(spacing: 16) {
            Spacer(minLength: 0)
            Image(systemName: "checkmark")
                .font(.system(size: 44, weight: .bold))
                .foregroundStyle(Color.onTint)
                .frame(width: 112, height: 112)
                .background(habit?.tint.color ?? .brand, in: .circle)
            Text("Пять минут есть!")
                .font(.largeTitle.bold())
            Text("Начать было самым трудным, и это позади. Пять минут тоже считаются.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)

            if let habit, store.today >= habit.start, !store.log.isDone(habit, on: store.today) {
                wideButton("Отметить «\(habit.name)»", identifier: "lazy-mark") {
                    store.clearTimer()
                    dismiss()
                    withAnimation(.bouncy) { store.toggle(habit, on: store.today) }
                }
            }
            if let habit {
                Button("Ещё 5 минут") {
                    store.startTimer(for: habit, step: "Продолжай с того же места.")
                    if let timer = store.data.timer {
                        Task { await Reminders.scheduleTimerEnd(timer) }
                    }
                }
                .frame(minHeight: 44)
            }
            Button("На сегодня хватит") {
                store.clearTimer()
                dismiss()
            }
            .frame(minHeight: 44)
        }
    }

    private func habit(of timer: LazyTimer) -> Habit? {
        store.activeHabits.first { $0.id == timer.habit }
    }

    private func wideButton(_ title: String, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 34)
        }
        .buttonStyle(.glassProminent)
        .accessibilityIdentifier(identifier)
    }
}
