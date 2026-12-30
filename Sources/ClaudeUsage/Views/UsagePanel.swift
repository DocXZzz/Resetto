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
    /// The speech line typed since the panel opened.
    @State private var shownLine: String?
    /// Settings keeps the main page's height so the window does not jump; it scrolls when taller.
    @State private var mainHeight: CGFloat = 0
    /// Of the part of the main page that scrolls on a short screen.
    @State private var bodyHeight: CGFloat?
    @State private var visibleFrame: CGRect?

    private enum Page { case main, settings }

    var body: some View {
        let theme = ThemeID(stored: storedTheme)
        let scene = presentScene(store.state, now: store.now)
        let motionAllowed = motion && !reduceMotion
        // Passed before the window reports visible, so the new level never flashes on open.
        let refill = motionAllowed ? Refill(lastShown: store.lastShownUsed, current: scene.pictureUsed) : nil

        VStack(spacing: 0) {
            switch page {
            case .main:
                PanelContent(
                    state: store.state, now: store.now, theme: theme, isVisible: isVisible,
                    motionAllowed: motionAllowed, refill: refill, focusSettings: returnedFromSettings,
                    screenHeight: visibleFrame?.height, bodyHeight: $bodyHeight, shownLine: $shownLine,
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
        .panelGround(theme)
        .environment(\.skin, theme.skin)
        // Keys and switches draw their own focus outline.
        .focusEffectDisabled()
        // One stable root: a page swap neither remounts the observer nor fetches again.
        .background {
            ZStack {
                WindowVisibility(isVisible: $isVisible, visibleFrame: $visibleFrame)
                shortcuts
            }
        }
        .onAppear { store.panelOpened() }
        .onChange(of: isVisible) { _, visible in
            if !visible {
                returnedFromSettings = false
                shownLine = nil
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
                .focusable(false)
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .keyboardShortcut("q")
                .focusable(false)
        }
        .frame(width: 0, height: 0)
        .opacity(0)
        .accessibilityHidden(true)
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
    /// The panel is on screen.
    let isVisible: Bool
    let motionAllowed: Bool
    let refill: Refill?
    let focusSettings: Bool
    /// The usable height of the screen; nil until the window is on one.
    let screenHeight: CGFloat?
    /// Measured inside the scroll view; nil on the first pass.
    @Binding var bodyHeight: CGFloat?
    @Binding var shownLine: String?
    let refillFinished: () -> Void
    let retry: () -> Void
    let refresh: () -> Void
    let openSettings: () -> Void

    /// Number bar and footer, which never scroll.
    private let fixedHeight: CGFloat = 60 + 48

    var body: some View {
        let scene = presentScene(state, now: now)
        let animating = isVisible && motionAllowed
        VStack(spacing: 0) {
            // Hidden from VoiceOver like all art: the scene speaks these numbers.
            PixelImage(canvas: renderNumberBar(scene), pixel: 3)
            // A screen shorter than the panel must not push the keys out of reach.
            ScrollView {
                scrolling(scene, animating: animating)
                    .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { bodyHeight = $0 }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: bodyHeight.map { min($0, (screenHeight ?? .infinity) - fixedHeight) })
            PanelFooter(
                updatedText: UsageFormat.updated(
                    lastSuccess: state.lastSuccess, attempted: state.attempted, now: now,
                    calendar: .current, locale: .current),
                isFetching: state.isFetching, animating: animating, focusSettings: focusSettings,
                refresh: refresh, openSettings: openSettings)
        }
        .frame(width: 300)
    }

    private func scrolling(_ scene: SceneModel, animating: Bool) -> some View {
        let rows = presentRows(state, now: now, locale: .current, timeZone: .current)
        let signedOut = state.signIn != nil
        return VStack(spacing: 0) {
            PixelSceneView(
                theme: theme, model: scene, refill: refill,
                animating: animating, size: .panel, refillFinished: refillFinished)
                .help(theme.theme.help)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Session, 5-hour limit")
                .accessibilityValue(rows.session.accessibilityValue)
                .accessibilityHidden(signedOut)
            VStack(alignment: .leading, spacing: 0) {
                SpeechBox(
                    model: presentSpeech(state, theme: theme, now: now, locale: .current, timeZone: .current),
                    theme: theme, isVisible: isVisible, motionAllowed: motionAllowed, shownLine: $shownLine,
                    retry: retry)
                    .padding(.horizontal, 3)
                    .padding(.top, 15)
                if !signedOut {
                    WeeklyRow(model: rows.weekly, theme: theme).padding(.top, 15)
                }
                // Signed out it is not drawn, but keeps Today where it always is.
                PixelRule()
                    .opacity(signedOut ? 0 : 1)
                    .padding(.top, 15)
                    .padding(.bottom, 12)
                TodayActivitySection(model: presentToday(state.today))
            }
            .padding(.horizontal, 15)
        }
    }
}

private struct PanelPreview: View {
    let state: AppState
    let theme: ThemeID
    var screenHeight: CGFloat?
    @State private var bodyHeight: CGFloat?

    var body: some View {
        PanelContent(
            state: state, now: Date(), theme: theme, isVisible: false, motionAllowed: false, refill: nil,
            focusSettings: false, screenHeight: screenHeight, bodyHeight: $bodyHeight,
            shownLine: .constant(nil), refillFinished: {},
            retry: {}, refresh: {}, openSettings: {})
            .panelGround(theme)
            .environment(\.skin, theme.skin)
            .focusEffectDisabled()
    }
}

#Preview("Normal, potion") { PanelPreview(state: previewState(), theme: .potion) }

#Preview("Normal, moon") { PanelPreview(state: previewState(), theme: .moon) }

#Preview("Normal, duck") { PanelPreview(state: previewState(), theme: .duck) }

#Preview("Normal, sakura") { PanelPreview(state: previewState(), theme: .sakura) }

#Preview("Limit") { PanelPreview(state: previewState(session: 103), theme: .potion) }

#Preview("Weekly limit") { PanelPreview(state: previewState(session: 20, weekly: 103), theme: .duck) }

#Preview("600 pt high page") {
    PanelPreview(state: previewState(), theme: .sakura, screenHeight: 600)
}

#Preview("Loading") { PanelPreview(state: AppState(isFetching: true), theme: .moon) }

#Preview("Not signed in") {
    var state = previewState()
    state.apply(error: .signIn(.notSignedIn))
    return PanelPreview(state: state, theme: .potion)
}

#Preview("Claude Code command not found") {
    var state = previewState()
    state.apply(error: .signIn(.cliNotFound))
    return PanelPreview(state: state, theme: .moon)
}

#Preview("CLI failed") {
    var state = previewState()
    state.apply(error: .cliFailed(status: 124))
    return PanelPreview(state: state, theme: .potion)
}

#Preview("Format changed") {
    var state = previewState()
    state.apply(error: .formatChanged)
    return PanelPreview(state: state, theme: .moon)
}
