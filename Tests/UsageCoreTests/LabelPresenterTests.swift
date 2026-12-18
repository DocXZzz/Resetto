import Foundation
import Testing
@testable import UsageCore

private let now = ISO8601DateFormatter().date(from: "2026-12-10T13:27:00Z")!

private let triangle = "exclamationmark.triangle.fill"
private let octagon = "exclamationmark.octagon.fill"
private let hourglass = "hourglass"
private let circlepath = "exclamationmark.arrow.circlepath"
private let person = "person.crop.circle.badge.exclamationmark"

private let in2h13m = now.addingTimeInterval(2 * 3600 + 13 * 60)
private let in1h5m = now.addingTimeInterval(3600 + 5 * 60)
private let in3d4h = now.addingTimeInterval(3 * 86400 + 4 * 3600)
private let in2d4h = now.addingTimeInterval(2 * 86400 + 4 * 3600)

/// A state with fresh data.
private func state(
    session: Double = 42, sessionReset: Date? = in2h13m,
    weekly: Double? = 18, weeklyReset: Date? = in3d4h
) -> AppState {
    var s = AppState()
    s.apply(
        success: UsageSnapshot(
            session: LimitWindow(utilization: session, resetsAt: sessionReset),
            weekly: weekly.map { LimitWindow(utilization: $0, resetsAt: weeklyReset) },
            fetchedAt: now),
        at: now)
    return s
}

@Suite struct LabelPresenterTests {
    // MARK: no data

    @Test func freshStateShowsLoading() {
        let label = presentLabel(AppState(), now: now)
        #expect(label.icon == .meter(used: nil))
        #expect(label.text == "…")
    }

    @Test func fetchingWithoutSnapshotShowsLoading() {
        let label = presentLabel(AppState(attempted: true, isFetching: true), now: now)
        #expect(label.icon == .meter(used: nil))
        #expect(label.text == "…")
    }

    @Test func notSignedInShowsPersonSymbol() {
        var s = state()
        s.apply(error: .signIn(.notSignedIn))
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(person))
        #expect(label.text == "—")
        #expect(label.accessibility == "Claude usage. Sign in to Claude Code.")
    }

    @Test func cliNotFoundShowsTerminalSymbol() {
        var s = state()
        s.apply(error: .signIn(.cliNotFound))
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol("terminal"))
        #expect(label.text == "—")
        #expect(label.accessibility == "Claude usage. Claude Code command not found.")
    }

    @Test func noSnapshotWithIssueShowsCirclepathDash() {
        var s = AppState()
        s.apply(error: .cliFailed(status: 1))
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(circlepath))
        #expect(label.text == "—")
        #expect(label.accessibility == "Claude usage. Couldn't update usage.")
    }

    // MARK: session drives

    @Test func sessionNormal() {
        let label = presentLabel(state(), now: now)
        #expect(label.icon == .meter(used: 42))
        #expect(label.text == "42% · 2h13m")
        #expect(label.accessibility == "Claude usage. Session 42 percent used, resets in 2 hours 13 minutes.")
    }

    @Test func sessionNotStarted() {
        let label = presentLabel(state(session: 0, sessionReset: nil), now: now)
        #expect(label.icon == .meter(used: 0))
        #expect(label.text == "0%")
        #expect(label.accessibility == "Claude usage. Session 0 percent used, not started.")
    }

    @Test func sessionWithoutWeeklyData() {
        let label = presentLabel(state(weekly: nil), now: now)
        #expect(label.text == "42% · 2h13m")
    }

    @Test func percentIsFloored() {
        #expect(presentLabel(state(session: 74.9), now: now).text == "74% · 2h13m")
    }

    @Test func sessionWarningShowsTriangle() {
        let label = presentLabel(state(session: 78), now: now)
        #expect(label.icon == .symbol(triangle))
        #expect(label.text == "78% · 2h13m")
    }

    @Test func sessionCriticalShowsOctagon() {
        let label = presentLabel(state(session: 93), now: now)
        #expect(label.icon == .symbol(octagon))
        #expect(label.text == "93% · 2h13m")
    }

    // MARK: suffix

    @Test func weeklyWarningOutranksNormalSession() {
        let label = presentLabel(state(session: 42, weekly: 82), now: now)
        #expect(label.text == "W 82% · 3d4h")
    }

    @Test func suffixAppearsWhenSessionOutranksWeekly() {
        let label = presentLabel(state(session: 92, weekly: 80), now: now)
        #expect(label.icon == .symbol(octagon))
        #expect(label.text == "92% · 2h13m · W 80%")
    }

    @Test func weeklyBelowWarningHasNoSuffix() {
        #expect(presentLabel(state(session: 50, weekly: 74), now: now).text == "50% · 2h13m")
    }

    // MARK: ranking

    @Test func higherPercentWinsWithinSameSeverity() {
        let label = presentLabel(state(session: 76, weekly: 89), now: now)
        #expect(label.icon == .symbol(triangle))
        #expect(label.text == "W 89% · 3d4h")
    }

    @Test func normalSeverityKeepsSessionEvenWhenWeeklyPercentIsHigher() {
        let label = presentLabel(state(session: 10, weekly: 70), now: now)
        #expect(label.icon == .meter(used: 10))
        #expect(label.text == "10% · 2h13m")
    }

    @Test func tieGoesToSession() {
        let label = presentLabel(state(session: 92, weekly: 92), now: now)
        #expect(label.icon == .symbol(octagon))
        #expect(label.text == "92% · 2h13m · W 92%")
    }

    @Test func higherSeverityWinsOverHigherPercentOfLowerSeverity() {
        let label = presentLabel(state(session: 99, weekly: 100, weeklyReset: in2d4h), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "W 2d4h")
    }

    // MARK: limit

    @Test func sessionLimitShowsOnlyDuration() {
        let label = presentLabel(state(session: 100, sessionReset: in1h5m, weekly: 10), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "1h5m")
        #expect(label.accessibility == "Claude usage. Session limit reached, resets in 1 hour 5 minutes.")
    }

    @Test func weeklyLimitShowsPrefixedDuration() {
        let label = presentLabel(state(session: 10, weekly: 100, weeklyReset: in2d4h), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "W 2d4h")
    }

    @Test func bothAtLimitShowLaterReset() {
        let label = presentLabel(
            state(session: 100, sessionReset: in1h5m, weekly: 100, weeklyReset: in2d4h), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "W 2d4h")
    }

    @Test func bothAtLimitSessionLaterKeepsSession() {
        let label = presentLabel(
            state(session: 100, sessionReset: in2h13m, weekly: 100, weeklyReset: in1h5m), now: now)
        #expect(label.text == "2h13m · W 100%")
    }

    @Test func limitWithoutResetTimeFallsBackToPercent() {
        let label = presentLabel(state(session: 103, sessionReset: nil, weekly: nil), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "103%")
    }

    // MARK: weekly driver accessibility

    @Test func weeklyDrivingAccessibility() {
        let label = presentLabel(state(session: 42, weekly: 82), now: now)
        #expect(label.accessibility == "Claude usage. Weekly 82 percent used, warning, resets in 3 days 4 hours.")
    }

    // MARK: old data, errors

    @Test func oldDataNeverAddsQuestionMarkOrProblemSymbol() {
        let label = presentLabel(state(), now: now.addingTimeInterval(86_400 * 3))
        #expect(label.icon == .meter(used: 42))
        #expect(label.text.contains("?") == false)
        #expect(label.accessibility.contains("Couldn't refresh") == false)
        #expect(label.accessibility.contains("out of date") == false)
    }

    @Test(arguments: [UsageFetchError.formatChanged, .cliFailed(status: 124), .cliFailed(status: 2)])
    func issuesWithSnapshotAddQuestionMark(error: UsageFetchError) {
        var s = state()
        s.apply(error: error)
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(circlepath))
        #expect(label.text == "42%? · 2h13m")
        #expect(label.accessibility
            == "Claude usage. Session 42 percent used, resets in 2 hours 13 minutes. Couldn't refresh usage.")
    }

    @Test func criticalDriverKeepsItsSymbolAfterAFailedRefresh() {
        var s = state(session: 93)
        s.apply(error: .cliFailed(status: 124))
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(octagon))
        #expect(label.text == "93%? · 2h13m")
    }

    @Test func limitDriverKeepsHourglassAfterAFailedRefresh() {
        var s = state(session: 100, sessionReset: in1h5m)
        s.apply(error: .cliFailed(status: 124))
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "1h5m?")
    }

    @Test func warningDriverUsesCirclepathAfterAFailedRefresh() {
        var s = state(session: 80)
        s.apply(error: .cliFailed(status: 1))
        #expect(presentLabel(s, now: now).icon == .symbol(circlepath))
    }

    // MARK: reset in progress

    @Test func resettingDriverShowsEllipsisInsteadOfDuration() {
        let label = presentLabel(state(sessionReset: now.addingTimeInterval(-5)), now: now)
        #expect(label.icon == .meter(used: 42))
        #expect(label.text == "42% · …")
    }

    @Test func resettingLimitDriverShowsEllipsisOnly() {
        let label = presentLabel(state(session: 100, sessionReset: now.addingTimeInterval(-5)), now: now)
        #expect(label.icon == .symbol(hourglass))
        #expect(label.text == "…")
    }

    @Test func resettingExactlyAtResetTime() {
        let label = presentLabel(state(sessionReset: now), now: now)
        #expect(label.text == "42% · …")
    }

    @Test func givenUpDriverShowsQuestionMarkWithoutDuration() {
        var s = state(sessionReset: now.addingTimeInterval(-300))
        s.resetGaveUp = true
        let label = presentLabel(s, now: now)
        #expect(label.icon == .symbol(circlepath))
        #expect(label.text == "42%?")
        #expect(label.accessibility.hasSuffix("waiting for new reset time."))
    }

    @Test func givenUpFlagIgnoredWhenDriverResetIsInTheFuture() {
        var s = state(sessionReset: in2h13m, weekly: 18, weeklyReset: now.addingTimeInterval(-300))
        s.resetGaveUp = true
        let label = presentLabel(s, now: now)
        #expect(label.icon == .meter(used: 42))
        #expect(label.text == "42% · 2h13m")
    }
}
