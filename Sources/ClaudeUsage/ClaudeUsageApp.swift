import SwiftUI
import UsageCore

/// Claude Code runs `Resetto --statusline` as its status line command. That path must not
/// start SwiftUI: it reads stdin, writes the file and exits.
@main
enum ResettoMain {
    @MainActor
    static func main() {
        if CommandLine.arguments.dropFirst().contains("--statusline") {
            // Closed pipes must never raise: Claude Code expects exit 0 every time.
            signal(SIGPIPE, SIG_IGN)
            let input = (try? FileHandle.standardInput.readToEnd()) ?? Data()
            let label = StatuslineBridge.run(input: input)
            try? FileHandle.standardOutput.write(contentsOf: Data(label.utf8))
            exit(0)
        }
        ClaudeUsageApp.main()
    }
}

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
