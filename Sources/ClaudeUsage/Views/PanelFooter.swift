import SwiftUI
import UsageCore

struct PanelFooter: View {
    let updatedText: String
    let isFetching: Bool
    let focusSettings: Bool
    let refresh: () -> Void
    let openSettings: () -> Void
    @AccessibilityFocusState private var settingsFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            Text(updatedText).font(.subheadline).foregroundStyle(.secondary)
                .accessibilityLabel(UsageFormat.spokenUpdated(updatedText))
            Spacer()
            refreshControl
            Button(action: openSettings) {
                Image(systemName: "gearshape").frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Settings (⌘,)")
            .keyboardShortcut(",")
            .accessibilityLabel("Settings")
            .accessibilityFocused($settingsFocused)
            Button { NSApplication.shared.terminate(nil) } label: {
                Image(systemName: "power").frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Quit Resetto (⌘Q)")
            .accessibilityLabel("Quit Resetto")
        }
        .onAppear { if focusSettings { settingsFocused = true } }
    }

    @ViewBuilder
    private var refreshControl: some View {
        if isFetching {
            ProgressView().controlSize(.small).frame(width: 24, height: 24)
        } else {
            Button(action: refresh) {
                Image(systemName: "arrow.clockwise").frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .help("Refresh (⌘R)")
            .accessibilityLabel("Refresh")
        }
    }
}

#Preview("Idle") {
    PanelFooter(
        updatedText: "Updated 1 min ago", isFetching: false, focusSettings: false, refresh: {},
        openSettings: {})
        .padding().frame(width: 300)
}

#Preview("Fetching") {
    PanelFooter(
        updatedText: "Loading usage…", isFetching: true, focusSettings: false, refresh: {},
        openSettings: {})
        .padding().frame(width: 300)
}
