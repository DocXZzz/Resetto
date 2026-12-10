import SwiftUI
import UsageCore

@main
struct ClaudeUsageApp: App {
    @State private var store = UsageStore()

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: store)
        } label: {
            MenuBarLabel(model: presentLabel(store.state, now: store.now))
        }
        .menuBarExtraStyle(.window)
    }
}
