import SwiftUI
import UsageCore

struct UsagePanel: View {
    let store: UsageStore
    @AppStorage(Preferences.themeKey) private var storedTheme = ThemeID.potion.rawValue
    @AppStorage(Preferences.motionKey) private var motion = Preferences.defaultMotion
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isVisible = false
    @State private var page = Page.main
    @State private var returnedFromSettings = false
    /// Settings keeps the main page's height so the window does not jump; it scrolls when taller.
    @State private var mainHeight: CGFloat = 0

    private enum Page { case main, settings }

    var body: some View {
        let scene = presentScene(store.state, now: store.now)
        let motionAllowed = motion && !reduceMotion
        // Passed before the window reports visible, so the new level never flashes on open.
        let refill = motionAllowed ? Refill(lastShown: store.lastShownUsed, current: scene.pictureUsed) : nil

        VStack(spacing: 0) {
            switch page {
            case .main:
                PanelContent(
                    state: store.state, now: store.now,
                    theme: ThemeID(stored: storedTheme), animating: isVisible && motionAllowed,
                    refill: refill, focusSettings: returnedFromSettings,
                    refillFinished: { shown(scene.pictureUsed) },
                    retry: { store.refreshNow() }, refresh: { store.refreshNow() },
                    openSettings: {
                        shown(scene.pictureUsed)
                        returnedFromSettings = false
                        page = .settings
                    })
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { mainHeight = $0 }
            case .settings:
                SettingsPage(
                    scene: scene, animating: isVisible && motionAllowed, reduceMotion: reduceMotion,
                    back: {
                        returnedFromSettings = true
                        page = .main
                    })
                    .frame(height: mainHeight, alignment: .top)
            }
        }
        // One stable root: a page swap neither remounts the observer nor fetches again.
        .background {
            ZStack {
                WindowVisibility(isVisible: $isVisible)
                shortcuts
            }
        }
        .onAppear { store.panelOpened() }
        .onChange(of: isVisible) { _, visible in
            if !visible {
                returnedFromSettings = false
                page = .main
            }
        }
        .onChange(of: PanelGlance(visible: isVisible, percent: scene.pictureUsed, motionAllowed: motionAllowed), initial: true) {
            old, new in
            store.lastShownUsed = lastShownUsed(after: new, from: old, lastShown: store.lastShownUsed)
        }
    }

    /// Registered once at the root so they work on both pages and stay out of the tab order.
    private var shortcuts: some View {
        ZStack {
            Button("Refresh") { if !store.state.isFetching { store.refreshNow() } }
                .keyboardShortcut("r")
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
        .focusable(false)
    }

    private func shown(_ percent: Int?) {
        guard let percent else { return }
        store.lastShownUsed = percent
    }
}

/// Plain values in, views out: previews build it from `AppState` without a store.
struct PanelContent: View {
    let state: AppState
    let now: Date
    let theme: ThemeID
    let animating: Bool
    let refill: Refill?
    let focusSettings: Bool
    let refillFinished: () -> Void
    let retry: () -> Void
    let refresh: () -> Void
    let openSettings: () -> Void

    var body: some View {
        let rows = presentRows(state, now: now, locale: .current, timeZone: .current)
        VStack(alignment: .leading, spacing: 0) {
            PixelSceneView(
                theme: theme, model: presentScene(state, now: now), refill: refill,
                animating: animating, size: .panel, refillFinished: refillFinished)
                .help(theme.theme.help)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Session, 5-hour limit")
                .accessibilityValue(rows.session.accessibilityValue)
                .accessibilityHidden(state.signIn != nil)
            VStack(alignment: .leading, spacing: 12) {
                if let banner = state.banner {
                    StatusBanner(model: presentBanner(banner), retry: retry)
                }
                if let problem = state.signIn {
                    SignedOutView(problem: problem, retry: retry)
                } else {
                    SessionStatusLine(model: rows.session)
                    WeeklyRow(model: rows.weekly)
                }
                Divider()
                TodayActivitySection(model: presentToday(state.today))
                Divider()
                PanelFooter(
                    updatedText: UsageFormat.updated(
                        lastSuccess: state.lastSuccess, attempted: state.attempted, now: now,
                        calendar: .current, locale: .current),
                    isFetching: state.isFetching, focusSettings: focusSettings, refresh: refresh,
                    openSettings: openSettings)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .frame(width: 300)
    }
}

@MainActor
private func panelPreview(_ state: AppState, theme: ThemeID) -> PanelContent {
    PanelContent(
        state: state, now: Date(), theme: theme, animating: false, refill: nil,
        focusSettings: false, refillFinished: {}, retry: {}, refresh: {}, openSettings: {})
}

#Preview("Normal, potion") { panelPreview(previewState(), theme: .potion) }

#Preview("Normal, moon") { panelPreview(previewState(), theme: .moon) }

#Preview("Limit") { panelPreview(previewState(session: 103), theme: .potion) }

#Preview("Loading") { panelPreview(AppState(isFetching: true), theme: .moon) }

#Preview("Not signed in") {
    var state = previewState()
    state.apply(error: .signIn(.notSignedIn))
    return panelPreview(state, theme: .potion)
}

#Preview("Claude Code command not found") {
    var state = previewState()
    state.apply(error: .signIn(.cliNotFound))
    return panelPreview(state, theme: .moon)
}

#Preview("CLI failed") {
    var state = previewState()
    state.apply(error: .cliFailed(status: 124))
    return panelPreview(state, theme: .potion)
}

#Preview("Format changed") {
    var state = previewState()
    state.apply(error: .formatChanged)
    return panelPreview(state, theme: .moon)
}
