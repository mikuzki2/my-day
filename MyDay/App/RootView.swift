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
            Tab("Расходы", systemImage: "tengesign.circle", value: AppTab.expenses) {
                ExpensesView()
            }
            Tab("Настройки", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.refreshToday() }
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
}
