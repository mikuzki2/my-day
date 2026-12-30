import SwiftUI

enum AppTab: Hashable {
    case today, progress, expenses, settings
}

struct RootView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = AppTab.today

    var body: some View {
        @Bindable var store = store

        TabView(selection: $tab) {
            Tab("Сегодня", systemImage: "checkmark.circle", value: AppTab.today) {
                TodayView()
            }
            Tab("Прогресс", systemImage: "chart.bar", value: AppTab.progress) {
                ProgressScreen()
            }
            Tab("Расходы", systemImage: "tengesign.circle", value: AppTab.expenses) {
                ExpensesView()
            }
            Tab("Настройки", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView()
            }
        }
        .overlay {
            if let celebration = store.celebration {
                CelebrationCard(celebration: celebration) { store.celebration = nil }
                    .transition(.opacity)
            }
        }
        .overlay { ConfettiView(trigger: store.confetti) }
        .animation(.snappy, value: store.celebration)
        .sensoryFeedback(.success, trigger: store.confetti)
        .task(id: store.data.timer) { await waitForTimer() }
        .task(id: store.data.reminder) { await store.syncReminder() }
        .onChange(of: scenePhase, initial: true) { _, phase in
            guard phase == .active else { return }
            store.refreshToday()
            store.dropStaleTimer()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            store.refreshToday()
        }
        .alert("Не удалось сохранить", isPresented: $store.saveFailed) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Проверь, есть ли на iPhone свободное место. Последнее изменение может пропасть.")
        }
    }

    private func waitForTimer() async {
        guard let timer = store.data.timer, !timer.isFinished else { return }
        let left = timer.end.timeIntervalSinceNow
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        if !Task.isCancelled { store.finishTimer() }
    }
}
