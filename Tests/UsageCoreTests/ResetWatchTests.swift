import Foundation
import Testing
@testable import UsageCore

private let now = ISO8601DateFormatter().date(from: "2026-12-10T13:27:00Z")!

private func snapshot(session: Date?, weekly: Date?? = .some(nil)) -> UsageSnapshot {
    UsageSnapshot(
        session: LimitWindow(utilization: 42, resetsAt: session),
        weekly: weekly.map { LimitWindow(utilization: 10, resetsAt: $0) },
        fetchedAt: now)
}

@Suite struct ResetWatchTests {
    @Test func nilSnapshotHasNothingToWatch() {
        #expect(ResetWatch.hasPassed(nil, now: now) == false)
        #expect(ResetWatch.nextTarget(nil, now: now, gaveUp: false) == nil)
    }

    @Test func futureResetsHavenotPassed() {
        let s = snapshot(session: now.addingTimeInterval(60), weekly: now.addingTimeInterval(9999))
        #expect(ResetWatch.hasPassed(s, now: now) == false)
    }

    @Test func sessionResetInPastHasPassed() {
        #expect(ResetWatch.hasPassed(snapshot(session: now.addingTimeInterval(-1)), now: now))
    }

    @Test func weeklyResetExactlyNowHasPassed() {
        let s = snapshot(session: now.addingTimeInterval(500), weekly: now)
        #expect(ResetWatch.hasPassed(s, now: now))
    }

    @Test func nilResetsNeverPass() {
        #expect(ResetWatch.hasPassed(snapshot(session: nil, weekly: nil), now: now) == false)
        #expect(ResetWatch.nextTarget(snapshot(session: nil, weekly: nil), now: now, gaveUp: false) == nil)
    }

    @Test func nextTargetIsEarliestReset() {
        let early = now.addingTimeInterval(100)
        let s = snapshot(session: now.addingTimeInterval(500), weekly: early)
        #expect(ResetWatch.nextTarget(s, now: now, gaveUp: false) == early)
    }

    @Test func nextTargetKeepsPastResetUntilGiveUp() {
        let past = now.addingTimeInterval(-30)
        let s = snapshot(session: past, weekly: now.addingTimeInterval(900))
        #expect(ResetWatch.nextTarget(s, now: now, gaveUp: false) == past)
        #expect(ResetWatch.nextTarget(s, now: now, gaveUp: true) == now.addingTimeInterval(900))
    }

    @Test func gaveUpWithOnlyPastResetsHasNoTarget() {
        let s = snapshot(session: now.addingTimeInterval(-30))
        #expect(ResetWatch.nextTarget(s, now: now, gaveUp: true) == nil)
    }
}
