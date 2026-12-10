import Foundation
import Testing
@testable import UsageCore

private let now = Date(timeIntervalSince1970: 1_796_880_000)

private func snapshot(
    session: Double = 42, sessionReset: Date? = now.addingTimeInterval(7200),
    weekly: Double? = 18, weeklyReset: Date? = now.addingTimeInterval(200_000), fetchedAt: Date = now
) -> UsageSnapshot {
    UsageSnapshot(
        session: LimitWindow(utilization: session, resetsAt: sessionReset),
        weekly: weekly.map { LimitWindow(utilization: $0, resetsAt: weeklyReset) },
        fetchedAt: fetchedAt)
}

@Suite struct AppStateTests {
    @Test func freshStateHasNothing() {
        let state = AppState()
        #expect(state.snapshot == nil)
        #expect(state.lastSuccess == nil)
        #expect(state.attempted == false)
        #expect(state.isFetching == false)
        #expect(state.issue == nil)
        #expect(state.signIn == nil)
        #expect(state.today == nil)
        #expect(state.resetGaveUp == false)
        #expect(state.banner(now: now) == nil)
        #expect(state.isStale(now: now) == false)
    }

    @Test func successStoresSnapshotAndTime() {
        var state = AppState()
        let snap = snapshot()
        state.apply(success: snap, at: now)
        #expect(state.snapshot == snap)
        #expect(state.lastSuccess == now)
    }

    @Test func successClearsIssueAndSignIn() {
        var state = AppState()
        state.apply(error: .offline)
        state.apply(success: snapshot(), at: now)
        #expect(state.issue == nil)
        state.apply(error: .signIn(.keychainDenied))
        state.apply(success: snapshot(), at: now)
        #expect(state.signIn == nil)
        #expect(state.issue == nil)
    }

    @Test func signInErrorKeepsSnapshotAndHidesBanner() {
        var state = AppState()
        let snap = snapshot()
        state.apply(success: snap, at: now)
        state.apply(error: .signIn(.expired))
        #expect(state.signIn == .expired)
        #expect(state.snapshot == snap)
        #expect(state.banner(now: now.addingTimeInterval(5000)) == nil)
    }

    @Test func signInErrorHidesBannersThatWereShowing() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        state.apply(error: .offline)
        state.apply(error: .signIn(.notSignedIn))
        #expect(state.banner(now: now.addingTimeInterval(5000)) == nil)
    }

    @Test func nonSignInErrorClearsSignIn() {
        var state = AppState()
        state.apply(error: .signIn(.expired))
        state.apply(error: .server(status: 500))
        #expect(state.signIn == nil)
        #expect(state.issue == .server(status: 500))
    }

    @Test(arguments: [
        (UsageFetchError.offline, UsageCore.Issue.offline),
        (.formatChanged, .formatChanged),
        (.server(status: 502), .server(status: 502)),
        (.rateLimited(retryAfter: 30), .rateLimited),
        (.network, .network),
    ])
    func errorMapsToIssue(error: UsageFetchError, issue: UsageCore.Issue) {
        var state = AppState()
        state.apply(error: error)
        #expect(state.issue == issue)
        #expect(state.signIn == nil)
    }

    @Test func staleBoundaryIsTenMinutes() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        #expect(state.isStale(now: now.addingTimeInterval(599)) == false)
        #expect(state.isStale(now: now.addingTimeInterval(600)) == false)
        #expect(state.isStale(now: now.addingTimeInterval(601)) == true)
        #expect(state.banner(now: now.addingTimeInterval(599)) == nil)
        #expect(state.banner(now: now.addingTimeInterval(601)) == .stale(lastSuccess: now))
    }

    @Test func neverSucceededIsNotStale() {
        let state = AppState()
        #expect(state.isStale(now: now.addingTimeInterval(100_000)) == false)
    }

    @Test func offlineBeatsStale() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        state.apply(error: .offline)
        #expect(state.banner(now: now.addingTimeInterval(601)) == .offline(since: now))
    }

    @Test func formatChangedBeatsStale() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        state.apply(error: .formatChanged)
        #expect(state.banner(now: now.addingTimeInterval(601)) == .formatChanged)
    }

    @Test func serverErrorBeatsStaleAndCarriesStatus() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        state.apply(error: .server(status: 503))
        #expect(state.banner(now: now.addingTimeInterval(601)) == .error(status: 503, since: now))
    }

    @Test func rateLimitedAndNetworkHaveNoStatus() {
        var state = AppState()
        state.apply(error: .rateLimited(retryAfter: nil))
        #expect(state.banner(now: now) == .error(status: nil, since: nil))
        state.apply(error: .network)
        #expect(state.banner(now: now) == .error(status: nil, since: nil))
    }

    @Test func offlineBeatsFormatChangedBeatsError() {
        var state = AppState()
        state.issue = .offline
        #expect(state.banner(now: now) == .offline(since: nil))
        state.issue = .formatChanged
        #expect(state.banner(now: now) == .formatChanged)
        state.issue = .server(status: 500)
        #expect(state.banner(now: now) == .error(status: 500, since: nil))
    }

    @Test func gaveUpStaysWhileResetTimeIsStillInThePast() {
        var state = AppState()
        state.resetGaveUp = true
        state.apply(success: snapshot(sessionReset: now.addingTimeInterval(-60)), at: now)
        #expect(state.resetGaveUp == true)
    }

    @Test func gaveUpClearsOnSuccessWithFutureResetTimes() {
        var state = AppState()
        state.resetGaveUp = true
        state.apply(success: snapshot(), at: now)
        #expect(state.resetGaveUp == false)
    }

    @Test func gaveUpClearsWhenResetTimesAreNull() {
        var state = AppState()
        state.resetGaveUp = true
        state.apply(success: snapshot(sessionReset: nil, weekly: nil), at: now)
        #expect(state.resetGaveUp == false)
    }
}
