import SwiftUI

@main
struct MyDayApp: App {
    @State private var store = AppStore.launch()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .environment(\.locale, Russian.locale)
                .tint(.brand)
        }
    }
}

extension AppStore {
    static func launch() -> AppStore {
        #if DEBUG
        if let demo = DemoData.storeFromLaunchArguments() { return demo }
        #endif
        return AppStore(storage: .live)
    }
}
