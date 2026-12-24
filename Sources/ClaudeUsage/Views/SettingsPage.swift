import SwiftUI
import UsageCore

struct SettingsPage: View {
    /// What the thumbnails draw; the sample while there is no data.
    let scene: SceneModel
    let animating: Bool
    let reduceMotion: Bool
    let back: () -> Void

    @AppStorage(Preferences.themeKey) private var storedTheme = ThemeID.potion.rawValue
    @AppStorage(Preferences.motionKey) private var motion = Preferences.defaultMotion
    @AccessibilityFocusState private var backFocused: Bool

    private var selected: ThemeID { ThemeID(stored: storedTheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header.padding(.horizontal, 14)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Theme").font(.subheadline).foregroundStyle(.secondary)
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible())],
                            alignment: .leading, spacing: 12
                        ) {
                            ForEach(ThemeID.allCases) { theme in
                                ThemeCard(
                                    theme: theme, isSelected: theme == selected,
                                    model: scene.pictureUsed == nil ? .sample : scene,
                                    animating: animating && theme == selected
                                ) { storedTheme = theme.rawValue }
                            }
                        }
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel("Theme")
                    }
                    Divider()
                    VStack(alignment: .leading, spacing: 4) {
                        SettingToggle(title: "Motion", isOn: $motion).disabled(reduceMotion)
                        Text(reduceMotion
                            ? "Reduce Motion is on in System Settings, so the scene stays still."
                            : "Animates the scene while the panel is open.")
                            .font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Divider()
                    LaunchAtLoginRow()
                    Divider()
                    ClaudeCLIRow()
                    Divider()
                    Text(version).font(.subheadline).foregroundStyle(.secondary).textSelection(.enabled)
                }
                .padding(.horizontal, 14)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicatorsFlash(onAppear: true)
        }
        .padding(.vertical, 12)
        .frame(width: 300, alignment: .topLeading)
        .onAppear { backFocused = true }
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }

    private var header: some View {
        HStack(spacing: 0) {
            Button(action: back) {
                Image(systemName: "chevron.left").frame(width: 24, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .offset(x: -6)
            .keyboardShortcut(.cancelAction)
            .help("Back (Esc)")
            .accessibilityLabel("Back")
            .accessibilityFocused($backFocused)
            Text("Settings").font(.headline)
            Spacer(minLength: 0)
        }
        .frame(height: 24)
    }
}

struct ThemeCard: View {
    let theme: ThemeID
    let isSelected: Bool
    let model: SceneModel
    let animating: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(spacing: 8) {
                PixelSceneView(
                    theme: theme, model: model, refill: nil, animating: animating,
                    size: .thumbnail, refillFinished: {})
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .accessibilityHidden(true)
                HStack(spacing: 4) {
                    Text(theme.theme.name).font(.body)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 118)
            .background(RoundedRectangle(cornerRadius: 10).fill(.quaternary))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(
                        isSelected ? Color.accentColor : Color(nsColor: .separatorColor),
                        lineWidth: isSelected ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.theme.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// Label on the left, switch on the right; the switch carries the accessibility label.
struct SettingToggle: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title).accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
    }
}

struct LaunchAtLoginRow: View {
    @State private var login = LaunchAtLogin()
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            SettingToggle(
                title: "Launch at login",
                isOn: Binding(
                    get: { login.isEnabled },
                    set: { enabled in
                        do {
                            try login.setEnabled(enabled)
                            loginError = nil
                        } catch {
                            loginError = "Couldn't change the login item."
                        }
                    }))
                .help(login.runsFromApplications ? "" : "Move Resetto to Applications first")
            if login.status == .requiresApproval {
                Button("Approve in System Settings") { login.openSystemSettings() }
                    .buttonStyle(.link)
                    .controlSize(.small)
            }
            if let loginError {
                Text(loginError).font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .onAppear { login.refresh() }
    }
}

/// Connects Resetto as Claude Code's status line, so the CLI pushes new numbers after every
/// message. The desktop app never runs a status line.
struct ClaudeCLIRow: View {
    private typealias Status = ClaudeSettingsInstaller.Status

    private let installer: ClaudeSettingsInstaller
    @State private var status = Status.notConnected
    @State private var writeFailed: Bool
    @State private var copied = false
    @State private var copiedReset: Task<Void, Never>?

    /// `writeFailed` only seeds previews; at run time it is set by a failed action.
    init(installer: ClaudeSettingsInstaller = ClaudeSettingsInstaller(), writeFailed: Bool = false) {
        self.installer = installer
        _writeFailed = State(initialValue: writeFailed)
    }

    private var translocated: Bool { installer.isTranslocated }
    private var moved: Bool { status == .moved }
    private var canWrite: Bool { !translocated }
    private let moveFirst = "Move Resetto to Applications first, then open it again."

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("Live updates from Claude Code CLI").fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                buttons
            }
            statusLine
            Text("Updates the numbers after every message in Claude Code in Terminal. The Claude desktop app doesn't use it.")
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if status == .foreign { foreignBlock }
            if translocated, status == .notConnected || status == .foreign || moved {
                Text(moveFirst).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if writeFailed {
                Text(.init("Couldn't change `~/.claude/settings.json`."))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Live updates from Claude Code CLI")
        .onAppear { status = installer.status() }
    }

    @ViewBuilder
    private var buttons: some View {
        switch status {
        case .notConnected, .foreign:
            Button("Connect") { perform(installer.connect) }
                .controlSize(.small)
                .disabled(status == .foreign || !canWrite)
                .help(status == .foreign
                    ? "You already have a status line in ~/.claude/settings.json."
                    : canWrite ? addHelp : "Move Resetto to Applications first")
        case .connected:
            Button("Disconnect") { perform(installer.disconnect) }
                .controlSize(.small)
                .help(removeHelp)
        case .moved:
            Button("Disconnect") { perform(installer.disconnect) }
                .buttonStyle(.borderless).controlSize(.small)
                .help(removeHelp)
            Button("Reconnect") { perform(installer.connect) }
                .controlSize(.small)
                .disabled(!canWrite)
                .help(canWrite ? addHelp : "Move Resetto to Applications first")
        case .invalidJSON:
            Button("Try again") { status = installer.status(); writeFailed = false }
                .controlSize(.small)
        }
    }

    private let addHelp = "Adds a status line to ~/.claude/settings.json. A backup is saved first."
    private let removeHelp = "Removes Resetto's status line from ~/.claude/settings.json."

    @ViewBuilder
    private var statusLine: some View {
        switch status {
        case .connected:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                    .accessibilityHidden(true)
                Text("Connected")
            }
            .font(.subheadline)
        case .moved:
            warning("Resetto moved since you connected.")
        case .invalidJSON:
            warning("Resetto can't read `~/.claude/settings.json`. Fix the file, then try again.")
        case .notConnected, .foreign:
            EmptyView()
        }
    }

    private func warning(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Color.orange)
                .accessibilityHidden(true)
            Text(.init(text)).fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline)
    }

    private var foreignBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(.init("You already have a status line in `~/.claude/settings.json`, so Resetto won't replace it."))
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .top, spacing: 4) {
                Text(installer.command)
                    .font(.subheadline.monospaced())
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Command")
                    .accessibilityValue(installer.command)
                Spacer(minLength: 0)
                Button(action: copy) {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .labelStyle(.iconOnly)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .help(copied ? "Copied" : "Copy")
            }
            .padding(6)
            .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary))
            Text("To use both, pipe your status line's input into this command from your script.")
                .font(.subheadline).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func perform(_ action: () throws(ClaudeSettingsInstaller.Failure) -> Void) {
        do {
            try action()
            writeFailed = false
        } catch {
            writeFailed = error == .writeFailed
        }
        status = installer.status()
    }

    private func copy() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(installer.command, forType: .string)
        copied = true
        // VoiceOver does not re-read a label that changes under focus.
        AccessibilityNotification.Announcement("Copied").post()
        // A second copy restarts the 2 s, so the first timer must not end it early.
        copiedReset?.cancel()
        copiedReset = Task {
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            copied = false
        }
    }
}

@MainActor
private func cliRowPreview(
    _ settings: String?, app: String = "/Applications/Resetto.app", writeFailed: Bool = false
) -> some View {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("resetto-preview-\(UUID().uuidString)", isDirectory: true)
    let file = dir.appendingPathComponent("settings.json")
    if let settings {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? Data(settings.utf8).write(to: file)
    }
    return ClaudeCLIRow(installer: ClaudeSettingsInstaller(settingsFile: file, appPath: app), writeFailed: writeFailed)
        .padding().frame(width: 300)
}

#Preview("CLI row, not connected") { cliRowPreview(nil) }

#Preview("CLI row, connected") {
    cliRowPreview(#"{"statusLine": {"type": "command", "command": "'/Applications/Resetto.app/Contents/MacOS/Resetto' --statusline"}}"#)
}

#Preview("CLI row, moved") {
    cliRowPreview(#"{"statusLine": {"type": "command", "command": "'/Users/me/Old/Resetto.app/Contents/MacOS/Resetto' --statusline"}}"#)
}

#Preview("CLI row, foreign") {
    cliRowPreview(#"{"statusLine": {"type": "command", "command": "~/bin/status.sh"}}"#)
}

#Preview("CLI row, unreadable file") { cliRowPreview("{ nope") }

#Preview("CLI row, moved and translocated") {
    cliRowPreview(
        #"{"statusLine": {"type": "command", "command": "'/Users/me/Old/Resetto.app/Contents/MacOS/Resetto' --statusline"}}"#,
        app: "/private/var/folders/ab/AppTranslocation/1/d/Resetto.app")
}

#Preview("CLI row, write failed") {
    cliRowPreview(
        #"{"statusLine": {"type": "command", "command": "'/Applications/Resetto.app/Contents/MacOS/Resetto' --statusline"}}"#,
        writeFailed: true)
}

#Preview("CLI row, translocated") {
    cliRowPreview(nil, app: "/private/var/folders/ab/AppTranslocation/1/d/Resetto.app")
}

#Preview("Settings") {
    SettingsPage(scene: .sample, animating: false, reduceMotion: false, back: {})
        .frame(height: 504)
}

#Preview("Settings, Reduce Motion") {
    SettingsPage(scene: .sample, animating: false, reduceMotion: true, back: {})
        .frame(height: 504)
}
