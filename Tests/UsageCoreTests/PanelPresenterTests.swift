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

private func rows(_ s: AppState) -> (session: SessionStatusModel, weekly: LimitRowModel) {
    presentRows(s, now: now, locale: locale, timeZone: utc)
}

@Suite struct PanelRowsTests {
    @Test func sessionNormalRow() {
        let row = rows(state()).session
        #expect(row.detail == "Resets at 15:40")
        #expect(row.trailing == "42% used")
        #expect(row.severity == .normal)
        #expect(row.accessibilityValue == "42 percent used, resets in 2 hours 13 minutes, at 15:40")
    }

    @Test func sessionSeverityWords() {
        let warning = rows(state(session: 78)).session
        #expect(warning.trailing == "Warning")
        #expect(warning.severity == .warning)
        #expect(warning.detail == "Resets at 15:40")
        #expect(warning.accessibilityValue.hasSuffix(", warning"))

        let critical = rows(state(session: 93)).session
        #expect(critical.trailing == "Critical")
        #expect(critical.severity == .critical)
        #expect(critical.accessibilityValue.hasSuffix(", critical"))
    }

    @Test func sessionOverHundredShowsLimit() {
        let row = rows(state(session: 103, sessionReset: in1h5m)).session
        #expect(row.trailing == "Limit reached")
        #expect(row.detail == "Resets at 14:32")
        #expect(row.severity == .limit)
        #expect(row.accessibilityValue.hasSuffix(", limit reached"))
    }

    @Test func sessionWithoutResetTimeIsNotStarted() {
        let row = rows(state(session: 0, sessionReset: nil)).session
        #expect(row.detail == "Starts with your next message")
        #expect(row.trailing == "0% used")
        #expect(row.severity == .normal)
        #expect(row.accessibilityValue == "0 percent used, not started")
    }

    @Test(arguments: [78.0, 93, 100])
    func sessionWithoutResetTimeAboveNormalSaysSo(percent: Double) {
        let row = rows(state(session: percent, sessionReset: nil)).session
        #expect(row.detail == "No reset time yet")
        #expect(row.trailing != nil)
        #expect(row.trailing?.hasSuffix("used") == false)
    }

    @Test func sessionResettingKeepsSeverityWord() {
        let normal = rows(state(sessionReset: now.addingTimeInterval(-5))).session
        #expect(normal.detail == "Resetting…")
        #expect(normal.trailing == "42% used")
        #expect(normal.accessibilityValue == "42 percent used, resetting")

        let limit = rows(state(session: 100, sessionReset: now.addingTimeInterval(-5))).session
        #expect(limit.detail == "Resetting…")
        #expect(limit.trailing == "Limit reached")
    }

    @Test func sessionResetExactlyNowCountsAsPassed() {
        #expect(rows(state(sessionReset: now)).session.detail == "Resetting…")
    }

    @Test func sessionGaveUp() {
        var s = state(sessionReset: now.addingTimeInterval(-5))
        s.resetGaveUp = true
        let row = rows(s).session
        #expect(row.detail == "Waiting for new reset time")
        #expect(row.trailing == "42% used")
        #expect(row.accessibilityValue == "42 percent used, waiting for new reset time")
    }

    @Test func sessionClockFollowsTimeZone() {
        let bangkok = TimeZone(identifier: "Asia/Bangkok")!
        let row = presentRows(state(), now: now, locale: locale, timeZone: bangkok).session
        #expect(row.detail == "Resets at 22:40")
    }

    @Test func sessionResetFurtherThanADayNamesTheWeekday() {
        let row = rows(state(sessionReset: nextMonday)).session
        #expect(row.detail == "Resets Mon 07:00")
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
        #expect(row.severity == .normal)
        #expect(row.detailEmphasis == nil)
    }

    @Test func weeklyResetUnderADayShowsDurationAndClock() {
        let row = rows(state(weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60))).weekly
        #expect(row.detail == "Resets in 5h 20m · 18:47")
    }

    @Test func weeklyWarningNamesTheSeverity() {
        let row = rows(state(weekly: 82)).weekly
        #expect(row.detail == "Warning · resets Mon 07:00")
        #expect(row.detailEmphasis == "Warning")
        #expect(row.severity == .warning)
        #expect(row.accessibilityValue.hasSuffix(", warning"))
    }

    @Test func weeklyCriticalNamesTheSeverity() {
        let row = rows(state(weekly: 94)).weekly
        #expect(row.detail == "Critical · resets Mon 07:00")
        #expect(row.detailEmphasis == "Critical")
        #expect(row.accessibilityValue.hasSuffix(", critical"))
    }

    @Test func weeklyWarningUnderADayShowsDurationAndClock() {
        let row = rows(state(weekly: 82, weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60))).weekly
        #expect(row.detail == "Warning · resets in 5h 20m (18:47)")
        #expect(row.detailEmphasis == "Warning")
    }

    @Test func weeklyLimitShowsWeekdayReset() {
        let row = rows(state(weekly: 100)).weekly
        #expect(row.detail == "Limit reached · resets Mon 07:00")
        #expect(row.detailEmphasis == "Limit reached")
        #expect(row.accessibilityValue.hasSuffix(", limit reached"))
    }

    @Test func weeklyWithoutResetTimeIsNotStarted() {
        #expect(rows(state(weekly: 0, weeklyReset: nil)).weekly.detail == "Not started")
    }

    @Test func missingWeeklyShowsNoData() {
        let row = rows(state(weekly: nil)).weekly
        #expect(row.percentText == "—")
        #expect(row.severity == nil)
        #expect(row.detail == "No data yet")
        #expect(row.detailEmphasis == nil)
    }

    @Test func noSnapshotShowsNoDataForBothRows() {
        let (session, weekly) = rows(AppState(attempted: true))
        #expect(session.detail == "No data yet")
        #expect(session.trailing == nil)
        #expect(session.severity == nil)
        #expect(session.accessibilityValue == "No data yet")
        #expect(weekly.percentText == "—")
        #expect(weekly.severity == nil)
        #expect(weekly.detail == "No data yet")
    }

    @Test func beforeFirstFetchShowsLoading() {
        let (session, weekly) = rows(AppState())
        #expect(session.detail == "Loading…")
        #expect(session.trailing == nil)
        #expect(session.accessibilityValue == "Loading")
        #expect(weekly.percentText == "—")
        #expect(weekly.detail == "Loading…")
    }

    @Test func fetchingWithoutSnapshotShowsLoading() {
        let (session, weekly) = rows(AppState(attempted: true, isFetching: true))
        #expect(session.detail == "Loading…")
        #expect(weekly.percentText == "—")
        #expect(weekly.detail == "Loading…")
    }

    @Test func fetchingWithSnapshotButNoWeeklyKeepsNoData() {
        var s = state(weekly: nil)
        s.isFetching = true
        #expect(rows(s).weekly.detail == "No data yet")
    }

    @Test func weeklyResetPassedShowsResetting() {
        let r = rows(state(weeklyReset: now.addingTimeInterval(-5)))
        #expect(r.weekly.detail == "Resetting…")
        #expect(r.weekly.percentText == "18%")
        #expect(r.session.detail == "Resets at 15:40")
    }

    @Test func weeklyLimitThatIsResettingDropsEmphasis() {
        let row = rows(state(weekly: 100, weeklyReset: now.addingTimeInterval(-5))).weekly
        #expect(row.detail == "Resetting…")
        #expect(row.detailEmphasis == nil)
    }

    @Test func weeklyGaveUpShowsQuestionMarkAndWaitingCopy() {
        var s = state(sessionReset: now.addingTimeInterval(-5), weeklyReset: now.addingTimeInterval(-5))
        s.resetGaveUp = true
        let weekly = rows(s).weekly
        #expect(weekly.percentText == "18%?")
        #expect(weekly.detail == "Waiting for new reset time")
    }

    @Test func weeklyClockFollowsTimeZone() {
        let bangkok = TimeZone(identifier: "Asia/Bangkok")!
        let row = presentRows(
            state(weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60)), now: now, locale: locale,
            timeZone: bangkok).weekly
        #expect(row.detail == "Resets in 5h 20m · 01:47")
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
