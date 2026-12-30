import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text(Russian.fullDay(store.today))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    habits
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .background(Color.page)
            .navigationTitle("Сегодня")
        }
    }

    private var habits: some View {
        VStack(spacing: 10) {
            ForEach(store.activeHabits) { habit in
                HabitRow(habit: habit, day: store.today)
            }
        }
    }
}
