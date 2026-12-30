import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var isAddingExpense = false
    @State private var isLazyOpen = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    StreakCard()
                    VStack(spacing: 10) {
                        ForEach(store.activeHabits) { habit in
                            HabitRow(habit: habit, day: store.today)
                        }
                        lazy
                    }
                    expenses
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle("Сегодня")
            .sheet(isPresented: $isAddingExpense) { ExpenseEditor() }
            .sheet(isPresented: $isLazyOpen) { LazyView() }
        }
        .onChange(of: scenePhase, initial: true) { _, phase in
            // Вернулись по сигналу таймера: сразу показываем, что дальше.
            if phase == .active && store.data.timer != nil { isLazyOpen = true }
        }
    }

    private var header: some View {
        let hour = Calendar.current.component(.hour, from: store.now)
        let phrase = store.cheer ?? Phrases.greeting(log: store.log, hour: hour)
        return VStack(alignment: .leading, spacing: 6) {
            Text(Russian.fullDay(store.today))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(phrase)
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
                .id(phrase)
                .transition(.opacity)
        }
        .animation(.easeOut(duration: 0.25), value: phrase)
    }

    // MARK: «Мне лень»

    @ViewBuilder
    private var lazy: some View {
        if let timer = store.data.timer {
            lazyButton(symbol: "timer") {
                if timer.isFinished {
                    Text("Пять минут прошли")
                } else {
                    Text("Таймер идёт: \(Text(timerInterval: timer.start...timer.end, countsDown: true))")
                }
            } detail: {
                Text(timer.isFinished ? "Посмотреть, что дальше" : timer.step)
            }
        } else if !store.remainingToday.isEmpty {
            lazyButton(symbol: "tortoise.fill") {
                Text("Мне лень")
            } detail: {
                Text("Крошечный шаг и таймер на 5 минут")
            }
        }
    }

    private func lazyButton(
        symbol: String, @ViewBuilder title: () -> some View, @ViewBuilder detail: () -> some View
    ) -> some View {
        Button {
            isLazyOpen = true
        } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title3)
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    title().font(.headline)
                    detail().font(.subheadline).opacity(0.85)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
            }
            .foregroundStyle(Color.onTint)
            .padding(16)
            .background(Color.brand, in: .rect(cornerRadius: 22))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("lazy")
    }

    // MARK: Траты

    private var expenses: some View {
        let spending = store.spending(in: store.today.month)
        let spentToday = spending.days.first { $0.day == store.today }?.total ?? 0
        return HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text("Траты сегодня: \(Russian.tenge(spentToday))")
                    .font(.headline)
                Text(monthLine(spending))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button {
                isAddingExpense = true
            } label: {
                Image(systemName: "plus")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Color.brand)
                    .frame(width: 48, height: 48)
                    .background(Color.brand.opacity(0.15), in: .circle)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Добавить трату")
            .accessibilityIdentifier("today-add-expense")
        }
        .cardStyle()
    }

    private func monthLine(_ spending: MonthSpending) -> String {
        guard let left = spending.left else { return "За месяц \(Russian.tenge(spending.total))" }
        return left >= 0
            ? "До лимита осталось \(Russian.tenge(left))"
            : "Сверх лимита \(Russian.tenge(-left))"
    }
}

/// Серия, уровень и текущая неделя.
struct StreakCard: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let streak = store.log.streak
        let level = store.level

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: streak.current > 0 ? "flame.fill" : "flame")
                    .font(.title)
                    .foregroundStyle(Color.flame)
                    .symbolEffect(.bounce, value: streak.current)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title(streak))
                        .font(.title3.bold())
                        .contentTransition(.numericText())
                        .accessibilityIdentifier("streak")
                    Text(detail(streak))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 6) {
                    Text("Уровень \(level.number)")
                        .font(.subheadline.weight(.semibold))
                    Meter(value: level.progress, tint: .brand)
                        .frame(width: 84)
                }
            }
            week
        }
        .cardStyle()
    }

    private func title(_ streak: Streak) -> String {
        guard streak.current > 0 else { return "Серия впереди" }
        return "\(Russian.days(streak.current)) подряд"
    }

    private func detail(_ streak: Streak) -> String {
        if streak.best == 0 { return "Отметь любую привычку" }
        return streak.best > streak.current ? "Рекорд: \(Russian.days(streak.best))" : "Это личный рекорд"
    }

    private var week: some View {
        let monday = store.today - (store.today.weekday - 1)
        return HStack(spacing: 6) {
            ForEach(0..<7, id: \.self) { offset in
                let day = monday + offset
                let status = store.log.status(of: day)
                VStack(spacing: 6) {
                    ZStack {
                        if status == .outside {
                            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.track.opacity(0.5))
                        }
                        DayShape(status: status)
                        if status == .full {
                            Image(systemName: "checkmark")
                                .font(.footnote.bold())
                                .foregroundStyle(Color.onTint)
                        }
                    }
                    .frame(height: 32)
                    Text(Russian.weekdaysShort[offset])
                        .font(.caption.weight(day == store.today ? .bold : .regular))
                        .foregroundStyle(day == store.today ? Color.primary : Color.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}
