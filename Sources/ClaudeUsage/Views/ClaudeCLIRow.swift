import SwiftUI
import UsageCore

/// Connects Resetto as Claude Code's status line, so the CLI pushes new numbers after every
/// message. The desktop app never runs a status line.
struct ClaudeCLIRow: View {
    private typealias Status = ClaudeSettingsInstaller.Status

    private let installer: ClaudeSettingsInstaller
    @Environment(\.skin) private var skin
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
        VStack(alignment: .leading, spacing: 0) {
            Text("Live updates from Claude Code CLI")
                .pixelText()
                .fixedSize(horizontal: false, vertical: true)
            // A row of their own: beside the label two keys leave it no room.
            HStack(spacing: 12) { buttons }
                .buttonStyle(PixelKeyStyle())
                .padding(.top, 6)
            statusLine
            note("Updates the numbers after every message in Claude Code in Terminal. The Claude desktop app doesn't use it.")
                .padding(.top, 3)
            if status == .foreign { foreignBlock.padding(.top, 9) }
            if translocated, status == .notConnected || status == .foreign || moved {
                note(moveFirst).padding(.top, 9)
            }
            if writeFailed {
                PixelMarkdown("Couldn't change `~/.claude/settings.json`.", surface: .ground)
                    .foregroundStyle(Color(skin.secondary))
                    .padding(.top, 9)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Live updates from Claude Code CLI")
        .onAppear { status = installer.status() }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .pixelText()
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Color(skin.secondary))
    }

    @ViewBuilder
    private var buttons: some View {
        switch status {
        case .notConnected, .foreign:
            Button { perform(installer.connect) } label: { PixelKeyTitle("Connect") }
                .disabled(status == .foreign || !canWrite)
                .help(status == .foreign
                    ? "You already have a status line in ~/.claude/settings.json."
                    : canWrite ? addHelp : "Move Resetto to Applications first")
        case .connected:
            Button { perform(installer.disconnect) } label: { PixelKeyTitle("Disconnect") }
                .help(removeHelp)
        case .moved:
            Button { perform(installer.disconnect) } label: { PixelKeyTitle("Disconnect") }
                .buttonStyle(PixelKeyStyle(kind: .quiet))
                .help(removeHelp)
            Button { perform(installer.connect) } label: { PixelKeyTitle("Reconnect") }
                .disabled(!canWrite)
                .help(canWrite ? addHelp : "Move Resetto to Applications first")
        case .invalidJSON:
            Button { status = installer.status(); writeFailed = false } label: { PixelKeyTitle("Try again") }
        }
    }

    private let addHelp = "Adds a status line to ~/.claude/settings.json. A backup is saved first."
    private let removeHelp = "Removes Resetto's status line from ~/.claude/settings.json."

    @ViewBuilder
    private var statusLine: some View {
        switch status {
        case .connected:
            HStack(alignment: .top, spacing: 6) {
                PixelIconView(rows: PixelIcon.check.rows, tint: skin.accent).padding(.top, 1.5)
                Text("Connected").pixelText()
            }
            .padding(.top, 6)
        case .moved:
            warning("Resetto moved since you connected.")
        case .invalidJSON:
            warning("Resetto can't read `~/.claude/settings.json`. Fix the file, then try again.")
        case .notConnected, .foreign:
            EmptyView()
        }
    }

    private func warning(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            PixelIconView(rows: PixelIcon.warning.rows, tint: .ink).padding(.top, 1.5)
            PixelMarkdown(text, surface: .ground)
        }
        .padding(.top, 6)
    }

    @ViewBuilder
    private var foreignBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            PixelMarkdown(
                "You already have a status line in `~/.claude/settings.json`, so Resetto won't replace it.",
                surface: .ground)
                .foregroundStyle(Color(skin.secondary))
            HStack(alignment: .top, spacing: 12) {
                // One text, so that a selection by hand holds the whole command.
                Text(installer.command)
                    .pixelText()
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Command")
                    .accessibilityValue(installer.command)
                    .padding(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pixelFrame(fill: skin.slot, border: skin.slot)
                    .padding(3)
                Button(action: copy) { PixelKeyIcon(copied ? .check : .copy) }
                    .buttonStyle(PixelKeyStyle())
                    .help(copied ? "Copied" : "Copy")
                    .accessibilityLabel(copied ? "Copied" : "Copy")
            }
            note("To use both, pipe your status line's input into this command from your script.")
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
        .foregroundStyle(Color(PixelColor.cream))
        .padding(15)
        .frame(width: 300, alignment: .leading)
        .panelGround(.potion)
        .focusEffectDisabled()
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
