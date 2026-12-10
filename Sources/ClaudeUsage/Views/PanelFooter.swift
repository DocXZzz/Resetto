import SwiftUI
import UsageCore

struct PanelFooter: View {
    let updatedText: String
    let isFetching: Bool
    let refresh: () -> Void
    @State private var login = LaunchAtLogin()
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                Text(updatedText).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                refreshControl
                Button { NSApplication.shared.terminate(nil) } label: {
                    Image(systemName: "power").frame(width: 24, height: 24).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help("Quit claude_usage (⌘Q)")
                .keyboardShortcut("q")
                .accessibilityLabel("Quit claude_usage")
            }
            HStack(spacing: 8) {
                Toggle("Launch at login", isOn: Binding(
                    get: { login.isEnabled },
                    set: { enabled in
                        do {
                            try login.setEnabled(enabled)
                            loginError = nil
                        } catch {
                            loginError = "Couldn't change the login item."
                        }
                    }))
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                    .help(login.runsFromApplications ? "" : "Move claude_usage to Applications first")
                if login.status == .requiresApproval {
                    Button("Approve in System Settings") { login.openSystemSettings() }
                        .buttonStyle(.link)
                        .controlSize(.small)
                }
            }
            if let loginError {
                Text(loginError).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .onAppear { login.refresh() }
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
            .keyboardShortcut("r")
            .accessibilityLabel("Refresh")
        }
    }
}

#Preview("Idle") {
    PanelFooter(updatedText: "Updated 1 min ago", isFetching: false, refresh: {})
        .padding().frame(width: 300)
}

#Preview("Fetching") {
    PanelFooter(updatedText: "Loading usage…", isFetching: true, refresh: {})
        .padding().frame(width: 300)
}
