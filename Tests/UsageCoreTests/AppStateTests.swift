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
        #expect(state.banner == nil)
    }

    @Test func successStoresSnapshotAndItsOwnFetchTime() {
        var state = AppState()
        let snap = snapshot(fetchedAt: now.addingTimeInterval(-7200))
        state.apply(success: snap, at: now)
        #expect(state.snapshot == snap)
        #expect(state.lastSuccess == snap.fetchedAt)
    }

    @Test func updatingTheSnapshotKeepsAnErrorThatIsShowing() {
        var state = AppState()
        state.apply(error: .cliFailed(status: 124))
        state.update(snapshot: snapshot(fetchedAt: now.addingTimeInterval(-60)), at: now)
        #expect(state.snapshot == snapshot(fetchedAt: now.addingTimeInterval(-60)))
        #expect(state.lastSuccess == now.addingTimeInterval(-60))
        #expect(state.issue == .cliFailed(status: 124))
        state.apply(error: .signIn(.notSignedIn))
        state.update(snapshot: snapshot(), at: now)
        #expect(state.signIn == .notSignedIn)
    }

    @Test func snapshotFromTwoHoursAgoShowsItsRealAge() {
        var state = AppState()
        state.apply(success: snapshot(fetchedAt: now.addingTimeInterval(-7200)), at: now)
        let text = UsageFormat.updated(
            lastSuccess: state.lastSuccess, attempted: state.attempted, now: now,
            calendar: Calendar(identifier: .gregorian), locale: Locale(identifier: "en_GB"))
        #expect(text == "Updated 2 hr ago")
    }

    @Test func oldDataNeverAddsABannerOrAnIssue() {
        var state = AppState()
        state.apply(success: snapshot(fetchedAt: now.addingTimeInterval(-30 * 86_400)), at: now)
        #expect(state.banner == nil)
        #expect(state.issue == nil)
        #expect(presentLabel(state, now: now).text.contains("?") == false)
    }

    @Test func successClearsIssueAndSignIn() {
        var state = AppState()
        state.apply(error: .cliFailed(status: 1))
        state.apply(success: snapshot(), at: now)
        #expect(state.issue == nil)
        state.apply(error: .signIn(.cliNotFound))
        state.apply(success: snapshot(), at: now)
        #expect(state.signIn == nil)
        #expect(state.issue == nil)
    }

    @Test func signInErrorKeepsSnapshotAndHidesBanner() {
        var state = AppState()
        let snap = snapshot()
        state.apply(success: snap, at: now)
        state.apply(error: .signIn(.notSignedIn))
        #expect(state.signIn == .notSignedIn)
        #expect(state.snapshot == snap)
        #expect(state.banner == nil)
    }

    @Test func signInErrorHidesBannersThatWereShowing() {
        var state = AppState()
        state.apply(success: snapshot(), at: now)
        state.apply(error: .cliFailed(status: 124))
        state.apply(error: .signIn(.notSignedIn))
        #expect(state.banner == nil)
    }

    @Test func nonSignInErrorClearsSignIn() {
        var state = AppState()
        state.apply(error: .signIn(.cliNotFound))
        state.apply(error: .cliFailed(status: 1))
        #expect(state.signIn == nil)
        #expect(state.issue == .cliFailed(status: 1))
    }

    @Test(arguments: [
        (UsageFetchError.formatChanged, UsageCore.Issue.formatChanged),
        (.cliFailed(status: 124), .cliFailed(status: 124)),
    ])
    func errorMapsToIssue(error: UsageFetchError, issue: UsageCore.Issue) {
        var state = AppState()
        state.apply(error: error)
        #expect(state.issue == issue)
        #expect(state.signIn == nil)
    }

    @Test func issuesMapToBanners() {
        var state = AppState()
        state.apply(error: .formatChanged)
        #expect(state.banner == .formatChanged)
        state.apply(error: .cliFailed(status: 124))
        #expect(state.banner == .cliFailed(status: 124))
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
