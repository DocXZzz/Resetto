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
            header
            VStack(alignment: .leading, spacing: 8) {
                Text("Theme").font(.subheadline).foregroundStyle(.secondary)
                LazyVGrid(
                    columns: [GridItem(.fixed(130), spacing: 12), GridItem(.fixed(130))],
                    alignment: .leading, spacing: 12
                ) {
                    ForEach(ThemeID.allCases) { theme in
                        ThemeCard(
                            theme: theme, isSelected: theme == selected,
                            model: scene.pictureUsed == nil ? .sample : scene, animating: animating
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
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 300, alignment: .topLeading)
        .onAppear { backFocused = true }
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
            .frame(width: 130, height: 118)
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
                .help(login.runsFromApplications ? "" : "Move claude_usage to Applications first")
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

#Preview("Settings") {
    SettingsPage(scene: .sample, animating: false, reduceMotion: false, back: {})
}

#Preview("Settings, Reduce Motion") {
    SettingsPage(scene: .sample, animating: false, reduceMotion: true, back: {})
}
