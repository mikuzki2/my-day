import SwiftUI

struct ProgressScreen: View {
    @Environment(AppStore.self) private var store
    @State private var selectedMonth: Month?
    @State private var openedDay: Day?

    private var month: Month { selectedMonth ?? store.today.month }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    level
                    streaks
                    calendar
                    badges
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle("Прогресс")
            .sheet(item: $openedDay) { DaySheet(day: $0) }
        }
    }

    private var level: some View {
        let level = store.level
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Уровень \(level.number)").font(.title2.bold())
                Spacer()
                Text(Russian.points(level.points)).foregroundStyle(.secondary)
            }
            Meter(value: level.progress, tint: .brand)
            Text("\(level.title). До следующего уровня \(Russian.points(level.pointsLeft)).")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
    }

    private var streaks: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 0) {
                figure(store.log.streak.current, "серия сейчас")
                figure(store.log.streak.best, "личный рекорд")
                figure(store.log.fullDays, "полных дней")
            }
            Text("Для серии хватает одной привычки в день. Дни отдыха её не обрывают.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .cardStyle()
    }

    private func figure(_ value: Int, _ title: String) -> some View {
        VStack(spacing: 2) {
            Text(value, format: .number)
                .font(.system(.title, design: .rounded, weight: .bold))
                .contentTransition(.numericText())
            Text(title)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: Календарь

    private var calendar: some View {
        VStack(spacing: 14) {
            MonthSwitcher(month: month, latest: store.today.month) { selectedMonth = $0 }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
                ForEach(Russian.weekdaysShort, id: \.self) { name in
                    Text(name)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                // Пустые клетки до первого числа.
                ForEach(0..<(month.firstDay.weekday - 1), id: \.self) { index in
                    Color.clear.frame(height: 40).id("blank-\(index)")
                }
                ForEach(month.days) { day in
                    Button {
                        openedDay = day
                    } label: {
                        DayCell(day: day, status: store.log.status(of: day), isToday: day == store.today)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(store.log.status(of: day) == .outside)
                    .accessibilityIdentifier("day-\(day)")
                }
            }
            HStack(spacing: 16) {
                legend(.full, "всё")
                legend(.partial, "часть")
                legend(.rest, "отдых")
                Spacer()
            }
            Text("Нажми на день, чтобы посмотреть или поправить отметки.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .cardStyle()
    }

    private func legend(_ status: DayStatus, _ title: String) -> some View {
        HStack(spacing: 6) {
            DayShape(status: status).frame(width: 16, height: 16)
            Text(title).font(.footnote).foregroundStyle(.secondary)
        }
        .accessibilityHidden(true)
    }

    // MARK: Значки

    private var badges: some View {
        let badges = store.badges
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Значки").font(.title2.bold())
                Spacer()
                Text("\(badges.filter(\.isEarned).count) из \(badges.count)").foregroundStyle(.secondary)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 2), spacing: 10) {
                ForEach(badges) { BadgeCell(badge: $0) }
            }
        }
    }
}

/// Заливка дня в календаре и в полоске недели.
struct DayShape: View {
    let status: DayStatus
    var isToday = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        switch status {
        case .full: shape.fill(Color.brand)
        case .partial: shape.fill(Color.brandSoft)
        case .rest: shape.strokeBorder(Color.brandSoft, lineWidth: 1.5)
        case .waiting: shape.strokeBorder(Color.brand, lineWidth: 2)
        case .empty: shape.fill(Color.track)
        case .outside: shape.fill(Color.clear)
        }
    }
}

struct DayCell: View {
    let day: Day
    let status: DayStatus
    let isToday: Bool

    var body: some View {
        Text(day.components.day, format: .number)
            .font(.subheadline.weight(isToday ? .bold : .medium))
            .monospacedDigit()
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity, minHeight: 40)
            .background(DayShape(status: status))
            .accessibilityLabel(Russian.dayMonth(day))
            .accessibilityValue(description)
    }

    private var textColor: Color {
        switch status {
        case .full: .onTint
        case .outside: .secondary.opacity(0.6)
        default: .primary
        }
    }

    private var description: String {
        switch status {
        case .full: "Всё выполнено"
        case .partial: "Выполнена часть"
        case .rest: "Отдых"
        case .waiting: "Сегодня"
        case .empty: "Без отметок"
        case .outside: ""
        }
    }
}

struct BadgeCell: View {
    let badge: Badge

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: badge.symbol)
                .font(.title3.weight(.semibold))
                .foregroundStyle(badge.isEarned ? Color.onTint : Color.secondary)
                .frame(width: 48, height: 48)
                .background(badge.isEarned ? Color.brand : Color.track, in: .circle)
            Text(badge.title)
                .font(.headline)
                .foregroundStyle(badge.isEarned ? Color.primary : Color.secondary)
            Text(badge.isEarned || badge.target == 1 ? badge.detail : "\(badge.value) из \(badge.target)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .cardStyle(padding: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Значок «\(badge.title)»")
        .accessibilityValue(badge.isEarned ? "Получен. \(badge.detail)" : "Впереди. \(badge.value) из \(badge.target)")
    }
}

/// Отметки за выбранный день: можно добавить забытую.
struct DaySheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let day: Day

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(store.log.habitsShown(on: day)) { habit in
                        HabitRow(habit: habit, day: day)
                    }
                }
                .padding(20)
            }
            .background(Color.page)
            .navigationTitle(Russian.fullDay(day))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
