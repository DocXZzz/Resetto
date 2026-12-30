import SwiftUI
import UsageCore

struct PanelFooter: View {
    let updatedText: String
    let isFetching: Bool
    /// The busy dots go round only then.
    let animating: Bool
    let focusSettings: Bool
    let refresh: () -> Void
    let openSettings: () -> Void
    @AccessibilityFocusState private var settingsFocused: Bool
    @Environment(\.skin) private var skin

    var body: some View {
        HStack(spacing: 12) {
            Text(updatedText)
                .pixelText()
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(Color(skin.secondary))
                .frame(maxWidth: .infinity, alignment: .leading)
                // Centered below the top line, the keys in the whole bar.
                .padding(.top, 3)
                .accessibilityLabel(UsageFormat.spokenUpdated(updatedText))
            refreshControl
            Button(action: openSettings) { PixelKeyIcon(.gear) }
                .buttonStyle(PixelKeyStyle())
                .help("Settings (⌘,)")
                .keyboardShortcut(",")
                .accessibilityLabel("Settings")
                .accessibilityFocused($settingsFocused)
            Button { NSApplication.shared.terminate(nil) } label: { PixelKeyIcon(.power) }
                .buttonStyle(PixelKeyStyle())
                .help("Quit Resetto (⌘Q)")
                .accessibilityLabel("Quit Resetto")
        }
        .padding(.horizontal, 15)
        .frame(height: 48)
        .background(Color(skin.bar))
        .overlay(alignment: .top) { Color(skin.rule).frame(height: 3) }
        .onAppear { if focusSettings { settingsFocused = true } }
    }

    @ViewBuilder
    private var refreshControl: some View {
        if isFetching {
            Button {} label: { busyIcon }
                .buttonStyle(PixelKeyStyle())
                .allowsHitTesting(false)
                .accessibilityRepresentation { ProgressView() }
        } else {
            Button(action: refresh) { PixelKeyIcon(.refresh) }
                .buttonStyle(PixelKeyStyle())
                .help("Refresh (⌘R)")
                .accessibilityLabel("Refresh")
        }
    }

    @ViewBuilder
    private var busyIcon: some View {
        if animating {
            // Counted from a fixed date, so each tick is exactly one step.
            TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: 0.1)) { context in
                let step = Int((context.date.timeIntervalSinceReferenceDate * 10).rounded())
                PixelKeyIcon(rows: PixelIcon.busyRows(step: step))
            }
        } else {
            PixelKeyIcon(rows: PixelIcon.busyRows(step: 0))
        }
    }
}

#Preview("Idle") {
    EverySkin {
        PanelFooter(
            updatedText: "Updated 1 min ago", isFetching: false, animating: false, focusSettings: false,
            refresh: {}, openSettings: {})
            .frame(width: 300)
    }
}

#Preview("Fetching") {
    EverySkin {
        PanelFooter(
            updatedText: "Loading usage…", isFetching: true, animating: true, focusSettings: false,
            refresh: {}, openSettings: {})
            .frame(width: 300)
    }
}
