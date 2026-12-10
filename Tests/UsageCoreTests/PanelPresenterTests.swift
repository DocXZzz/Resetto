import Foundation
import Testing
@testable import UsageCore

private let now = ISO8601DateFormatter().date(from: "2026-12-10T13:27:00Z")!
private let locale = Locale(identifier: "en_GB")
private let utc = TimeZone(identifier: "UTC")!

private let in2h13m = now.addingTimeInterval(2 * 3600 + 13 * 60)  // 15:40
private let in1h5m = now.addingTimeInterval(3600 + 5 * 60)  // 14:32
private let nextMonday = ISO8601DateFormatter().date(from: "2026-12-14T07:00:00Z")!

private func state(
    session: Double = 42, sessionReset: Date? = in2h13m,
    weekly: Double? = 18, weeklyReset: Date? = nextMonday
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

private func rows(_ s: AppState) -> (session: LimitRowModel, weekly: LimitRowModel) {
    presentRows(s, now: now, locale: locale, timeZone: utc)
}

@Suite struct PanelRowsTests {
    @Test func sessionNormalRow() {
        let row = rows(state()).session
        #expect(row.title == "Session")
        #expect(row.subtitle == "5-hour")
        #expect(row.percentText == "42%")
        #expect(row.barValue == 42)
        #expect(row.severity == .normal)
        #expect(row.detail == "Resets in 2h 13m · 15:40")
        #expect(row.detailEmphasis == nil)
        #expect(row.accessibilityValue == "42 percent used, resets in 2 hours 13 minutes, at 15:40")
    }

    @Test func weeklyRowTitles() {
        let row = rows(state()).weekly
        #expect(row.title == "Weekly")
        #expect(row.subtitle == "7-day")
    }

    @Test func weeklyResetFurtherThanADayShowsWeekdayAndClock() {
        let row = rows(state()).weekly
        #expect(row.detail == "Resets Mon 07:00")
        #expect(row.percentText == "18%")
    }

    @Test func weeklyResetUnderADayShowsDurationAndClock() {
        let row = rows(state(weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60))).weekly
        #expect(row.detail == "Resets in 5h 20m · 18:47")
    }

    @Test func warningAndCriticalSeverities() {
        #expect(rows(state(session: 78)).session.severity == .warning)
        #expect(rows(state(session: 93)).session.severity == .critical)
        #expect(rows(state(session: 93)).session.accessibilityValue.hasSuffix(", critical"))
        #expect(rows(state(session: 78)).session.accessibilityValue.hasSuffix(", warning"))
    }

    @Test func sessionOverHundredClampsBarAndShowsLimit() {
        let row = rows(state(session: 103, sessionReset: in1h5m)).session
        #expect(row.percentText == "103%")
        #expect(row.barValue == 100)
        #expect(row.severity == .limit)
        #expect(row.detail == "Limit reached · resets in 1h 5m (14:32)")
        #expect(row.detailEmphasis == "Limit reached")
        #expect(row.accessibilityValue.hasSuffix(", limit reached"))
    }

    @Test func weeklyLimitShowsWeekdayReset() {
        let row = rows(state(weekly: 100)).weekly
        #expect(row.detail == "Limit reached · resets Mon 07:00")
        #expect(row.detailEmphasis == "Limit reached")
    }

    @Test func sessionWithoutResetTimeIsNotStarted() {
        let row = rows(state(session: 0, sessionReset: nil)).session
        #expect(row.percentText == "0%")
        #expect(row.detail == "Not started · starts with your next message")
        #expect(row.severity == .normal)
        #expect(row.detailEmphasis == nil)
    }

    @Test func weeklyWithoutResetTimeIsNotStarted() {
        #expect(rows(state(weekly: 0, weeklyReset: nil)).weekly.detail == "Not started")
    }

    @Test func missingWeeklyShowsNoData() {
        let row = rows(state(weekly: nil)).weekly
        #expect(row.percentText == "—")
        #expect(row.barValue == 0)
        #expect(row.severity == nil)
        #expect(row.detail == "No data yet")
        #expect(row.detailEmphasis == nil)
    }

    @Test func noSnapshotShowsNoDataForBothRows() {
        let (session, weekly) = rows(AppState())
        for row in [session, weekly] {
            #expect(row.percentText == "—")
            #expect(row.barValue == 0)
            #expect(row.severity == nil)
            #expect(row.detail == "No data yet")
        }
    }

    @Test func fetchingWithoutSnapshotShowsLoading() {
        let (session, weekly) = rows(AppState(isFetching: true))
        for row in [session, weekly] {
            #expect(row.percentText == "—")
            #expect(row.detail == "Loading…")
        }
    }

    @Test func fetchingWithSnapshotButNoWeeklyKeepsNoData() {
        var s = state(weekly: nil)
        s.isFetching = true
        #expect(rows(s).weekly.detail == "No data yet")
    }

    @Test func resetPassedShowsResettingForThatRowOnly() {
        let r = rows(state(sessionReset: now.addingTimeInterval(-5)))
        #expect(r.session.detail == "Resetting…")
        #expect(r.session.percentText == "42%")
        #expect(r.session.detailEmphasis == nil)
        #expect(r.weekly.detail == "Resets Mon 07:00")
    }

    @Test func resetExactlyNowCountsAsPassed() {
        #expect(rows(state(sessionReset: now)).session.detail == "Resetting…")
    }

    @Test func limitRowThatIsResettingDropsEmphasis() {
        let row = rows(state(session: 100, sessionReset: now.addingTimeInterval(-5))).session
        #expect(row.detail == "Resetting…")
        #expect(row.detailEmphasis == nil)
    }

    @Test func gaveUpShowsQuestionMarkAndWaitingCopy() {
        var s = state(sessionReset: now.addingTimeInterval(-5))
        s.resetGaveUp = true
        let r = rows(s)
        #expect(r.session.percentText == "42%?")
        #expect(r.session.detail == "Waiting for new reset time")
        #expect(r.weekly.percentText == "18%")
        #expect(r.weekly.detail == "Resets Mon 07:00")
    }

    @Test func clockFollowsTimeZone() {
        let bangkok = TimeZone(identifier: "Asia/Bangkok")!
        let row = presentRows(state(), now: now, locale: locale, timeZone: bangkok).session
        #expect(row.detail == "Resets in 2h 13m · 22:40")
    }
}

@Suite struct PanelTodayTests {
    @Test func nilIsLoading() {
        #expect(presentToday(nil) == .loading)
    }

    @Test func statsProduceHeadlineAndBreakdown() {
        let stats = TodayStats(input: 210_400, output: 96_000, cacheCreation: 400_000, cacheRead: 500_000, messages: 84)
        #expect(presentToday(.stats(stats)) == .stats(
            headline: "306K tokens · 84 messages",
            breakdown: "In 210K · Out 96K · Cache 900K",
            accessibility: "306 thousand tokens, 84 messages"))
    }

    @Test func singleMessageIsSingular() {
        let stats = TodayStats(input: 5, output: 7, messages: 1)
        guard case .stats(let headline, _, let accessibility) = presentToday(.stats(stats)) else {
            Testing.Issue.record("expected stats")
            return
        }
        #expect(headline == "12 tokens · 1 message")
        #expect(accessibility == "12 tokens, 1 message")
    }

    @Test func zeroMessagesMeansNoActivity() {
        #expect(presentToday(.stats(TodayStats())) == .noActivity)
    }

    @Test func noLogsAndUnreadablePassThrough() {
        #expect(presentToday(.noLogs) == .noLogs)
        #expect(presentToday(.unreadable) == .unreadable)
    }
}
