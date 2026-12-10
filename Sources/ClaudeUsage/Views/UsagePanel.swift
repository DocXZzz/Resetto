import SwiftUI
import UsageCore

struct UsagePanel: View {
    let store: UsageStore

    var body: some View {
        PanelContent(
            state: store.state, now: store.now, retryAt: store.retryAt,
            retry: { store.refreshNow() }, refresh: { store.refreshNow() })
            .onAppear { store.panelOpened() }
    }
}

/// Plain values in, views out: previews build it from `AppState` without a store.
struct PanelContent: View {
    let state: AppState
    let now: Date
    let retryAt: Date?
    let retry: () -> Void
    let refresh: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let banner = state.banner(now: now) {
                StatusBanner(
                    model: presentBanner(
                        banner, issue: state.issue, retryAt: retryAt, now: now,
                        locale: .current, timeZone: .current),
                    retry: retry)
            }
            if let problem = state.signIn {
                SignedOutView(problem: problem, retry: retry)
            } else {
                let rows = presentRows(state, now: now, locale: .current, timeZone: .current)
                UsageLimitRow(model: rows.session)
                UsageLimitRow(model: rows.weekly)
            }
            Divider()
            TodayActivitySection(model: presentToday(state.today))
            Divider()
            PanelFooter(
                updatedText: UsageFormat.updated(
                    lastSuccess: state.lastSuccess, attempted: state.attempted, now: now,
                    calendar: .current, locale: .current),
                isFetching: state.isFetching, refresh: refresh)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: 300)
    }
}

#Preview("Normal") {
    PanelContent(state: previewState(), now: Date(), retryAt: nil, retry: {}, refresh: {})
}

#Preview("Limit") {
    PanelContent(state: previewState(session: 103), now: Date(), retryAt: nil, retry: {}, refresh: {})
}

#Preview("Loading") {
    PanelContent(state: AppState(isFetching: true), now: Date(), retryAt: nil, retry: {}, refresh: {})
}

#Preview("Signed out") {
    var state = previewState()
    state.apply(error: .signIn(.expired))
    return PanelContent(state: state, now: Date(), retryAt: nil, retry: {}, refresh: {})
}

#Preview("Offline") {
    var state = previewState()
    state.apply(error: .offline)
    return PanelContent(state: state, now: Date(), retryAt: nil, retry: {}, refresh: {})
}
