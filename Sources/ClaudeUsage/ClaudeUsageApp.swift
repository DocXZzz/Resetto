import SwiftUI
import UsageCore

@main
struct ClaudeUsageApp: App {
    @State private var store = UsageStore()
    @AppStorage(Preferences.themeKey) private var storedTheme = ThemeID.potion.rawValue

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: store)
        } label: {
            MenuBarLabel(
                model: presentLabel(store.state, now: store.now), theme: ThemeID(stored: storedTheme))
        }
        .menuBarExtraStyle(.window)
    }
}
