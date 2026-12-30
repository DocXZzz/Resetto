import SwiftUI
import UsageCore

struct SettingsPage: View {
    /// What the preview draws; the sample while there is no data.
    let scene: SceneModel
    let animating: Bool
    let reduceMotion: Bool
    let back: () -> Void

    @AppStorage(Preferences.themeKey) private var storedTheme = ThemeID.potion.rawValue
    @AppStorage(Preferences.motionKey) private var motion = Preferences.defaultMotion
    @Environment(\.skin) private var skin
    @AccessibilityFocusState private var backFocused: Bool
    @State private var moreBelow = false

    private var selected: ThemeID { ThemeID(stored: storedTheme) }
    /// Empty room under the version; cut off alone, it is not worth an arrow.
    private let endPadding: CGFloat = 18

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                content.padding(.horizontal, 15)
            }
            // `.hidden` may still show a bar with a mouse, and the bar takes width.
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: Bool.self, of: { $0.contentSize.height - $0.visibleRect.maxY > endPadding }) {
                moreBelow = $1
            }
            .overlay(alignment: .bottom) {
                if moreBelow {
                    PixelIconView(rows: pointerDown, tint: skin.accent, pixel: 3)
                        // The text scrolls under this plate, never under the bare arrow.
                        .padding(3)
                        .pixelFrame(fill: skin.ground, border: skin.ground)
                        .padding(.bottom, 3)
                        .allowsHitTesting(false)
                }
            }
        }
        .foregroundStyle(Color(PixelColor.cream))
        .frame(width: 300, alignment: .top)
        .onAppear { backFocused = true }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: back) { PixelKeyIcon(.back) }
                .buttonStyle(PixelKeyStyle())
                .keyboardShortcut(.cancelAction)
                .help("Back (Esc)")
                .accessibilityLabel("Back")
                .accessibilityFocused($backFocused)
            Text("Settings").pixelText(bold: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 15)
        .frame(height: 48)
        .padding(.bottom, 3)
        .background(Color(skin.bar))
        .overlay(alignment: .bottom) { Color(skin.rule).frame(height: 3) }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            PixelSceneView(
                theme: selected, model: scene.pictureUsed == nil ? .sample : scene, refill: nil,
                animating: animating, size: .preview, refillFinished: {})
                .background { PixelFrame().fill(Color(skin.previewFrame)).padding(-3) }
                .accessibilityHidden(true)
                .padding(.top, 15)
                .padding(.horizontal, 3)
            ThemePicker(selected: selected) { storedTheme = $0.rawValue }
                .padding(.top, 27)
                .padding(.horizontal, 3)
            HStack(spacing: 9) {
                Text(selected.theme.name).pixelText(bold: true)
                Spacer(minLength: 0)
                Text(selected.companion).pixelText().foregroundStyle(Color(skin.secondary)).padding(.top, 3)
            }
            .padding(.top, 12)
            rule
            VStack(alignment: .leading, spacing: 3) {
                SettingToggle(title: "Motion", isOn: $motion).disabled(reduceMotion)
                Text(reduceMotion
                    ? "Reduce Motion is on in System Settings, so the scene stays still."
                    : "Animates the scene while the panel is open.")
                    .pixelText()
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color(skin.secondary))
            }
            rule
            LaunchAtLoginRow()
            rule
            ClaudeCLIRow()
            Text(version)
                .pixelText()
                .foregroundStyle(Color(skin.secondary))
                .textSelection(.enabled)
                .padding(.top, 15)
                .padding(.bottom, endPadding)
        }
    }

    private var rule: some View {
        PixelRule().padding(.top, 15).padding(.bottom, 12)
    }

    private var version: String {
        let info = Bundle.main.infoDictionary
        return "Version \(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}

/// Points at the chosen portrait, and at what is left to scroll to.
private let pointerDown = ["#####", ".###.", "..#.."]

private struct ThemePicker: View {
    let selected: ThemeID
    let select: (ThemeID) -> Void

    /// Each one renders a whole scene to cut out a face.
    private static let faces = Dictionary(uniqueKeysWithValues: ThemeID.allCases.map { ($0, portrait($0)) })

    var body: some View {
        HStack(spacing: 16) {
            ForEach(ThemeID.allCases) { theme in
                Button { select(theme) } label: {
                    if let face = Self.faces[theme] { PixelImage(canvas: face, pixel: 3) }
                }
                .buttonStyle(PortraitStyle(isSelected: theme == selected))
                .help(theme.theme.name)
                .accessibilityLabel(theme.theme.name)
                .accessibilityAddTraits(theme == selected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Theme")
    }
}

/// The chosen portrait is bright, framed in the accent and marked; the others are dimmed.
private struct PortraitStyle: PrimitiveButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        FocusedButton(configuration: configuration) { Drawn(isSelected: isSelected, isFocused: $0) }
    }

    private struct Drawn: ButtonStyle {
        let isSelected: Bool
        let isFocused: Bool

        func makeBody(configuration: Configuration) -> some View {
            Face(isSelected: isSelected, isFocused: isFocused, configuration: configuration)
        }
    }

    private struct Face: View {
        let isSelected: Bool
        let isFocused: Bool
        let configuration: ButtonStyleConfiguration

        @Environment(\.skin) private var skin
        @State private var hovering = false

        var body: some View {
            configuration.label
                .overlay { Color(.sRGB, white: 0, opacity: isSelected || hovering ? 0 : 0.38) }
                .background { PixelFrame().fill(Color(isSelected ? skin.accent : skin.slot)).padding(-3) }
                .overlay {
                    if isFocused {
                        Rectangle().strokeBorder(Color(skin.accent), lineWidth: 3).padding(-6)
                    }
                }
                .overlay(alignment: .top) {
                    if isSelected {
                        PixelIconView(rows: pointerDown, tint: skin.accent, pixel: 3).offset(y: -15)
                    }
                }
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
        }
    }
}

/// Label on the left, switch on the right; the switch carries the accessibility label.
struct SettingToggle: View {
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title).pixelText().accessibilityHidden(true)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .toggleStyle(PixelSwitchStyle())
        }
    }
}

struct LaunchAtLoginRow: View {
    @Environment(\.skin) private var skin
    @State private var login = LaunchAtLogin()
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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
                Button { login.openSystemSettings() } label: { PixelKeyTitle("Approve in System Settings") }
                    .buttonStyle(PixelKeyStyle())
                    .padding(.top, 6)
            }
            if let loginError {
                Text(loginError)
                    .pixelText()
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(Color(skin.secondary))
                    .padding(.top, 3)
            }
        }
        .onAppear { login.refresh() }
    }
}

@MainActor
private func settingsPreview(_ theme: ThemeID, reduceMotion: Bool = false) -> some View {
    SettingsPage(scene: .sample, animating: false, reduceMotion: reduceMotion, back: {})
        .frame(height: 627, alignment: .top)
        .panelGround(theme)
        .environment(\.skin, theme.skin)
        .focusEffectDisabled()
}

/// The theme picker and name follow the stored theme; the colors are the preview's.
#Preview("Settings") { settingsPreview(.potion) }

#Preview("Settings, Reduce Motion") { settingsPreview(.moon, reduceMotion: true) }
