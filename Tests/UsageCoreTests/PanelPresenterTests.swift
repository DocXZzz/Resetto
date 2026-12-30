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
        #expect(rows(state()).session.accessibilityValue == "42 percent used, resets in 2 hours 13 minutes, at 15:40")
    }

    @Test(arguments: zip([78.0, 93, 103], [", warning", ", critical", ", limit reached"]))
    func sessionAboveNormalIsSpoken(percent: Double, suffix: String) {
        #expect(rows(state(session: percent)).session.accessibilityValue.hasSuffix(suffix))
    }

    @Test func sessionWithoutResetTimeIsNotStarted() {
        let row = rows(state(session: 0, sessionReset: nil)).session
        #expect(row.accessibilityValue == "0 percent used, not started")
    }

    @Test func sessionResetting() {
        let row = rows(state(sessionReset: now.addingTimeInterval(-5))).session
        #expect(row.accessibilityValue == "42 percent used, resetting")
    }

    @Test func sessionResetExactlyNowCountsAsPassed() {
        #expect(rows(state(sessionReset: now)).session.accessibilityValue == "42 percent used, resetting")
    }

    @Test func sessionGaveUp() {
        var s = state(sessionReset: now.addingTimeInterval(-5))
        s.resetGaveUp = true
        #expect(rows(s).session.accessibilityValue == "42 percent used, waiting for new reset time")
    }

    @Test func sessionClockFollowsTimeZone() {
        let bangkok = TimeZone(identifier: "Asia/Bangkok")!
        let row = presentRows(state(), now: now, locale: locale, timeZone: bangkok).session
        #expect(row.accessibilityValue.hasSuffix("at 22:40"))
    }

    @Test func sessionResetFurtherThanADayNamesTheWeekday() {
        let row = rows(state(sessionReset: nextMonday)).session
        #expect(row.accessibilityValue.hasSuffix("at Mon 07:00"))
    }

    @Test func weeklyResetFurtherThanADayShowsWeekdayAndClock() {
        let row = rows(state()).weekly
        #expect(row.title == "Weekly")
        #expect(row.detail == "Resets Mon\u{00A0}07:00")
        #expect(row.percentText == "18%")
        #expect(row.used == 18)
        #expect(row.severity == .normal)
        #expect(row.word == nil)
        #expect(row.showsItems == .shown)
    }

    @Test func weeklyResetUnderADayShowsDurationAndClock() {
        let row = rows(state(weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60))).weekly
        #expect(row.detail == "Resets in 5h 20m · 18:47")
        #expect(row.percentText == "18%")
        #expect(row.showsItems == .shown)
    }

    @Test(arguments: zip(
        [82.0, 94, 100, 103],
        [(UsageSeverity.warning, "Warning", ", warning"), (.critical, "Critical", ", critical"),
         (.limit, "Limit", ", limit reached"), (.limit, "Limit", ", limit reached")]))
    func weeklyAboveNormalHasItsWordApartFromTheDetail(
        percent: Double, expected: (UsageSeverity, String, String)
    ) {
        let row = rows(state(weekly: percent)).weekly
        #expect(row.severity == expected.0)
        #expect(row.word == expected.1)
        #expect(row.detail == "Resets Mon\u{00A0}07:00")
        #expect(row.percentText == "\(Int(percent))%")
        #expect(row.used == Int(percent))
        #expect(row.accessibilityValue.hasSuffix(expected.2))
    }

    @Test func weeklyWarningUnderADayShowsDurationAndClock() {
        let row = rows(state(weekly: 82, weeklyReset: now.addingTimeInterval(5 * 3600 + 20 * 60))).weekly
        #expect(row.detail == "Resets in 5h 20m · 18:47")
        #expect(row.word == "Warning")
    }

    @Test func weeklyWithoutResetTimeIsNotStarted() {
        let row = rows(state(weekly: 0, weeklyReset: nil)).weekly
        #expect(row.detail == "Not started")
        #expect(row.percentText == "0%")
        #expect(row.showsItems == .shown)
        #expect(row.accessibilityValue == "0 percent used, not started")
    }

    @Test func weeklyLimitWithoutResetTimeSaysSo() {
        let row = rows(state(weekly: 100, weeklyReset: nil)).weekly
        #expect(row.detail == "No reset time yet")
        #expect(row.word == "Limit")
        #expect(row.percentText == "100%")
        #expect(row.showsItems == .shown)
        #expect(row.accessibilityValue == "100 percent used, not started, limit reached")
    }

    @Test func missingWeeklyShowsNoDataAndNoItems() {
        let row = rows(state(weekly: nil)).weekly
        #expect(row.percentText == "—")
        #expect(row.used == nil)
        #expect(row.severity == nil)
        #expect(row.word == nil)
        #expect(row.detail == "No data yet")
        #expect(row.showsItems == .hidden)
    }

    @Test func noSnapshotShowsNoDataForBothRows() {
        let (session, weekly) = rows(AppState(attempted: true))
        #expect(session.accessibilityValue == "No data yet")
        #expect(weekly.percentText == "—")
        #expect(weekly.severity == nil)
        #expect(weekly.detail == "No data yet")
        #expect(weekly.showsItems == .hidden)
    }

    @Test func beforeFirstFetchShowsLoading() {
        let (session, weekly) = rows(AppState())
        #expect(session.accessibilityValue == "Loading")
        #expect(weekly.percentText == "—")
        #expect(weekly.used == nil)
        #expect(weekly.detail == "Loading…")
        #expect(weekly.showsItems == .spaceOnly)
    }

    @Test func fetchingWithoutSnapshotShowsLoading() {
        let (session, weekly) = rows(AppState(attempted: true, isFetching: true))
        #expect(session.accessibilityValue == "Loading")
        #expect(weekly.percentText == "—")
        #expect(weekly.detail == "Loading…")
        #expect(weekly.showsItems == .spaceOnly)
    }

    @Test func fetchingWithSnapshotButNoWeeklyKeepsNoData() {
        var s = state(weekly: nil)
        s.isFetching = true
        #expect(rows(s).weekly.detail == "No data yet")
        #expect(rows(s).weekly.showsItems == .hidden)
    }

    @Test func weeklyResetPassedShowsResetting() {
        let r = rows(state(weeklyReset: now.addingTimeInterval(-5)))
        #expect(r.weekly.detail == "Resetting…")
        #expect(r.weekly.percentText == "18%")
        #expect(r.weekly.showsItems == .shown)
        #expect(r.session.accessibilityValue.hasSuffix("at 15:40"))
    }

    @Test func weeklyLimitThatIsResettingKeepsItsWord() {
        let row = rows(state(weekly: 100, weeklyReset: now.addingTimeInterval(-5))).weekly
        #expect(row.detail == "Resetting…")
        #expect(row.word == "Limit")
    }

    @Test func weeklyGaveUpShowsQuestionMarkAndWaitingCopy() {
        var s = state(sessionReset: now.addingTimeInterval(-5), weeklyReset: now.addingTimeInterval(-5))
        s.resetGaveUp = true
        let weekly = rows(s).weekly
        #expect(weekly.percentText == "18%?")
        #expect(weekly.used == 18)
        #expect(weekly.detail == "Waiting for new reset time")
        #expect(weekly.showsItems == .shown)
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

    @Test func statsProduceEachFigureAsText() {
        let stats = TodayStats(input: 210_400, output: 96_000, cacheCreation: 400_000, cacheRead: 500_000, messages: 84)
        #expect(presentToday(.stats(stats)) == .stats(
            TodayFigures(total: "306K", input: "210K", output: "96K", cache: "900K", messages: "84"),
            accessibility: "306 thousand tokens, 84 messages"))
    }

    @Test func singleMessageIsSpokenInTheSingular() {
        let stats = TodayStats(input: 5, output: 7, messages: 1)
        guard case .stats(let figures, let accessibility) = presentToday(.stats(stats)) else {
            Testing.Issue.record("expected stats")
            return
        }
        #expect(figures.total == "12")
        #expect(figures.messages == "1")
        #expect(accessibility == "12 tokens, 1 message")
    }

    @Test func largeFiguresTakeTheShortFormInTheSlots() {
        let stats = TodayStats(
            input: 125_300_000, output: 999_900_000, cacheCreation: 1_000_000_000, cacheRead: 250_500_000,
            messages: 120_000)
        guard case .stats(let figures, let accessibility) = presentToday(.stats(stats)) else {
            Testing.Issue.record("expected stats")
            return
        }
        #expect(figures.input == "125M")
        #expect(figures.output == "1.0B")
        #expect(figures.cache == "1.3B")
        #expect(figures.messages == "120K")
        #expect(figures.total == UsageFormat.tokens(stats.headlineTokens))
        #expect(accessibility.hasSuffix("120000 messages"))
    }

    @Test func zeroMessagesMeansNoActivity() {
        #expect(presentToday(.stats(TodayStats())) == .noActivity)
    }

    @Test func noLogsAndUnreadablePassThrough() {
        #expect(presentToday(.noLogs) == .noLogs)
        #expect(presentToday(.unreadable) == .unreadable)
    }
}
