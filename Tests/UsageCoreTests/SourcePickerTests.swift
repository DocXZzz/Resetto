import Foundation
import Testing
@testable import UsageCore

private let t0 = Date(timeIntervalSince1970: 1_796_880_000)
private let reset1 = t0.addingTimeInterval(3 * 3600)
private let reset2 = reset1.addingTimeInterval(5 * 3600)
private let weekReset = t0.addingTimeInterval(4 * 86400)

private func window(_ used: Double, _ reset: Date?) -> LimitWindow {
    LimitWindow(utilization: used, resetsAt: reset)
}

private func reading(
    session: LimitWindow?, weekly: LimitWindow? = nil, at: Date = t0
) -> UsageReading {
    UsageReading(session: session, weekly: weekly, at: at)
}

@Suite struct SourcePickerTests {
    @Test func laterResetWinsInBothDirections() throws {
        let old = reading(session: window(90, reset1), at: t0.addingTimeInterval(100))
        let new = reading(session: window(5, reset2), at: t0)
        #expect(try #require(SourcePicker.merge(old, new)).session == window(5, reset2))
        #expect(try #require(SourcePicker.merge(new, old)).session == window(5, reset2))
    }

    @Test func sameWindowHigherUtilizationWins() throws {
        let cache = reading(session: window(40, reset1), at: t0)
        let line = reading(session: window(44, reset1.addingTimeInterval(30)), at: t0.addingTimeInterval(60))
        #expect(try #require(SourcePicker.merge(cache, line)).session.utilization == 44)
        #expect(try #require(SourcePicker.merge(line, cache)).session.utilization == 44)
    }

    @Test func idleSessionResendingOldValuesLosesToNewerCacheData() throws {
        // The bridge stamps `receivedAt` when it runs, so its stamp is fresh but its numbers are old.
        let cache = reading(session: window(60, reset1), at: t0)
        let idle = reading(session: window(50, reset1), at: t0.addingTimeInterval(30))
        let merged = try #require(SourcePicker.merge(cache, idle))
        #expect(merged.session.utilization == 60)
        #expect(merged.fetchedAt == t0)
    }

    @Test func windowsAreMergedIndependently() throws {
        let cache = reading(session: window(10, reset1), weekly: window(70, weekReset), at: t0)
        let line = reading(
            session: window(30, reset1), weekly: window(60, weekReset), at: t0.addingTimeInterval(20))
        let merged = try #require(SourcePicker.merge(cache, line))
        #expect(merged.session.utilization == 30)
        #expect(try #require(merged.weekly).utilization == 70)
        #expect(merged.fetchedAt == t0.addingTimeInterval(20))
    }

    @Test func windowOnOneSideOnlyIsKept() throws {
        let cache = reading(session: window(10, reset1), weekly: window(70, weekReset), at: t0)
        let line = reading(session: window(12, reset1), weekly: nil, at: t0.addingTimeInterval(5))
        #expect(try #require(SourcePicker.merge(cache, line)).weekly == window(70, weekReset))
        #expect(try #require(SourcePicker.merge(line, cache)).weekly == window(70, weekReset))
    }

    @Test func sessionOnlyOnOneSide() throws {
        let weeklyOnly = reading(session: nil, weekly: window(70, weekReset), at: t0)
        let both = reading(session: window(10, reset1), weekly: nil, at: t0.addingTimeInterval(5))
        let merged = try #require(SourcePicker.merge(weeklyOnly, both))
        #expect(merged.session == window(10, reset1))
        #expect(merged.weekly == window(70, weekReset))
    }

    @Test func oneSideNilReturnsTheOther() throws {
        let cache = reading(session: window(10, reset1), weekly: window(70, weekReset), at: t0)
        let merged = try #require(SourcePicker.merge(cache, nil))
        #expect(merged == UsageSnapshot(session: window(10, reset1), weekly: window(70, weekReset), fetchedAt: t0))
        #expect(SourcePicker.merge(nil, cache) == merged)
        #expect(SourcePicker.merge(nil, nil) == nil)
    }

    @Test func noSessionOnEitherSideGivesNoSnapshot() {
        let weeklyOnly = reading(session: nil, weekly: window(70, weekReset))
        #expect(SourcePicker.merge(weeklyOnly, weeklyOnly) == nil)
    }

    @Test func twoStatuslineWritesMergeTheSameInEitherOrder() {
        let first = reading(session: window(40, reset1), weekly: window(60, weekReset), at: t0)
        let second = reading(
            session: window(45, reset1), weekly: window(61, weekReset), at: t0.addingTimeInterval(90))
        #expect(SourcePicker.merge(first, second) == SourcePicker.merge(second, first))
    }

    @Test func resetTimesWithinAMinuteAreTheSameWindow() throws {
        // 59 s apart: same window, so the higher value wins even if its reset is earlier.
        let a = reading(session: window(40, reset1.addingTimeInterval(59)))
        let b = reading(session: window(50, reset1))
        #expect(try #require(SourcePicker.merge(a, b)).session.utilization == 50)
        // 61 s apart: different windows, the later reset wins.
        let c = reading(session: window(80, reset1.addingTimeInterval(61)))
        let d = reading(session: window(10, reset1.addingTimeInterval(122)))
        #expect(try #require(SourcePicker.merge(c, d)).session.utilization == 10)
    }

    @Test func missingResetTimeIsTheOldestWindow() throws {
        let notStarted = reading(session: window(0, nil))
        let running = reading(session: window(3, reset1))
        #expect(try #require(SourcePicker.merge(notStarted, running)).session.utilization == 3)
        #expect(try #require(SourcePicker.merge(running, notStarted)).session.utilization == 3)
        let both = SourcePicker.merge(reading(session: window(1, nil)), reading(session: window(2, nil)))
        #expect(both?.session.utilization == 2)
    }

    // MARK: expired statusline windows

    @Test func unexpiredDropsOnlyWindowsWhoseResetHasPassed() {
        let expiring = reading(
            session: window(90, t0), weekly: window(50, t0.addingTimeInterval(1)), at: t0)
        let kept = expiring.unexpired(at: t0)
        #expect(kept.session == nil)
        #expect(kept.weekly == window(50, t0.addingTimeInterval(1)))
        #expect(kept.at == t0)
        let noReset = reading(session: window(0, nil), at: t0).unexpired(at: t0.addingTimeInterval(9999))
        #expect(noReset.session == window(0, nil))
    }

    @Test func expiredStatuslineSessionDoesNotBeatANotStartedCacheWindow() throws {
        // Claude Code stops sending a window once it resets, so the file can keep an old one.
        let cache = reading(session: window(0, nil), at: t0)
        let lingering = reading(session: window(90, t0.addingTimeInterval(-600)), at: t0.addingTimeInterval(-900))
        let merged = try #require(SourcePicker.merge(cache: cache, statusline: lingering, now: t0))
        #expect(merged.session == window(0, nil))
        #expect(merged.fetchedAt == t0)
    }

    @Test func expiredStatuslineWeeklyIsNotKeptWhenTheCacheHasNone() throws {
        let cache = reading(session: window(10, reset1), weekly: nil, at: t0)
        let lingering = reading(
            session: nil, weekly: window(80, t0.addingTimeInterval(-1)), at: t0.addingTimeInterval(-900))
        let merged = try #require(SourcePicker.merge(cache: cache, statusline: lingering, now: t0))
        #expect(merged.weekly == nil)
    }

    @Test func liveStatuslineWindowStillBeatsANotStartedCacheWindow() throws {
        let cache = reading(session: window(0, nil), at: t0)
        let live = reading(session: window(12, reset1), at: t0.addingTimeInterval(5))
        let merged = try #require(SourcePicker.merge(cache: cache, statusline: live, now: t0))
        #expect(merged.session == window(12, reset1))
    }
}
