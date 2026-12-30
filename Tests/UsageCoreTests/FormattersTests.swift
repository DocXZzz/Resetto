import Foundation
import Testing
@testable import UsageCore

@Suite struct FormattersTests {
    static let enGB = Locale(identifier: "en_GB")
    static let utc = TimeZone(identifier: "UTC")!

    static var utcCalendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = utc
        return c
    }

    // MARK: label duration

    // 43m = 2580, 2h13m = 7980, 24h = 86400, 3d4h = 273600, 1h5m59s = 3959
    static let labelCases: [(Double, String)] = [
        (30, "<1m"), (59, "<1m"), (60, "1m"), (2580, "43m"), (7980, "2h13m"),
        (3600, "1h0m"), (86400, "1d0h"), (273_600, "3d4h"), (-5, "<1m"), (3959, "1h5m"),
    ]

    @Test(arguments: labelCases)
    func labelDuration(seconds: Double, expected: String) {
        #expect(UsageFormat.labelDuration(seconds) == expected)
    }

    // MARK: panel duration

    static let panelCases: [(Double, String)] = [
        (30, "<1m"), (2580, "43m"), (7980, "2h 13m"), (3600, "1h 0m"), (273_600, "3d 4h"), (-1, "<1m"),
    ]

    @Test(arguments: panelCases)
    func panelDuration(seconds: Double, expected: String) {
        #expect(UsageFormat.panelDuration(seconds) == expected)
    }

    // MARK: tokens

    static let tokenCases: [(Int, String)] = [
        (0, "0"), (999, "999"), (1000, "1K"), (1234, "1K"), (1500, "2K"),
        (210_400, "210K"), (999_499, "999K"), (999_500, "1.0M"),
        (1_234_567, "1.2M"), (1_250_000, "1.3M"),
    ]

    @Test(arguments: tokenCases)
    func tokens(n: Int, expected: String) {
        #expect(UsageFormat.tokens(n) == expected)
    }

    static let slotCases: [(Int, String)] = [
        (0, "0"), (999, "999"), (999_499, "999K"), (999_500, "1.0M"), (99_900_000, "99.9M"),
        (99_949_999, "99.9M"), (99_950_000, "100M"), (100_000_000, "100M"), (125_300_000, "125M"),
        (125_500_000, "126M"), (999_499_999, "999M"), (999_500_000, "1.0B"), (1_250_500_000, "1.3B"),
        (99_949_999_999, "99.9B"), (99_950_000_000, "100B"), (999_499_999_999, "999B"),
        (999_500_000_000, "1.0T"), (125_000_000_000_000, "125T"),
    ]

    @Test(arguments: slotCases)
    func slotTokens(n: Int, expected: String) {
        #expect(UsageFormat.slotTokens(n) == expected)
    }

    static let slotMessageCases: [(Int, String)] = [
        (1, "1"), (99_999, "99999"), (100_000, "100K"), (1_000_000, "1.0M"),
    ]

    @Test(arguments: slotMessageCases)
    func slotMessages(n: Int, expected: String) {
        #expect(UsageFormat.slotMessages(n) == expected)
    }

    // MARK: updated

    static let now = Date(timeIntervalSince1970: 1_796_000_000)

    private func updated(_ last: Date?, attempted: Bool) -> String {
        UsageFormat.updated(
            lastSuccess: last, attempted: attempted, now: Self.now,
            calendar: Self.utcCalendar, locale: Self.enGB)
    }

    @Test func spokenUpdatedSpellsOutUnits() {
        #expect(UsageFormat.spokenUpdated("Updated 1 hr ago") == "Updated 1 hour ago")
        #expect(UsageFormat.spokenUpdated("Updated 2 hr ago") == "Updated 2 hours ago")
        #expect(UsageFormat.spokenUpdated("Updated 1 min ago") == "Updated 1 minute ago")
        #expect(UsageFormat.spokenUpdated("Updated 12 min ago") == "Updated 12 minutes ago")
        #expect(UsageFormat.spokenUpdated("Updated just now") == "Updated just now")
        #expect(UsageFormat.spokenUpdated("Updated Mon 14:05") == "Updated Mon 14:05")
    }

    @Test func updatedBeforeFirstAttempt() {
        #expect(updated(nil, attempted: false) == "Loading usage…")
    }

    @Test func updatedAfterAttemptsWithoutSuccess() {
        #expect(updated(nil, attempted: true) == "Not updated yet")
    }

    @Test func updatedJustNow() {
        #expect(updated(Self.now.addingTimeInterval(-20), attempted: true) == "Updated just now")
    }

    @Test func updatedMinutesAgo() {
        #expect(updated(Self.now.addingTimeInterval(-180), attempted: true) == "Updated 3 min ago")
    }

    @Test func updatedUnderAnHourIsMinutes() {
        #expect(updated(Self.now.addingTimeInterval(-3599), attempted: true) == "Updated 59 min ago")
        #expect(updated(Self.now.addingTimeInterval(-60), attempted: true) == "Updated 1 min ago")
    }

    @Test func updatedFromAnHourIsHours() {
        #expect(updated(Self.now.addingTimeInterval(-3600), attempted: true) == "Updated 1 hr ago")
        #expect(updated(Self.now.addingTimeInterval(-7200), attempted: true) == "Updated 2 hr ago")
        #expect(updated(Self.now.addingTimeInterval(-86_399), attempted: true) == "Updated 23 hr ago")
    }

    @Test func updatedFromADayIsWeekdayAndClock() {
        let last = Self.now.addingTimeInterval(-86_400)
        let expected = "Updated " + UsageFormat.weekdayClock(last, locale: Self.enGB, timeZone: Self.utc)
        #expect(updated(last, attempted: true) == expected)
        #expect(expected.range(of: #"^Updated [A-Z][a-z]{2} \d{2}:\d{2}$"#, options: .regularExpression) != nil)
        let almostWeek = Self.now.addingTimeInterval(-7 * 86_400 + 1)
        #expect(updated(almostWeek, attempted: true).hasPrefix("Updated " + UsageFormat.weekdayClock(
            almostWeek, locale: Self.enGB, timeZone: Self.utc)))
    }

    @Test func updatedFromAWeekIsDateAndClock() {
        let last = Self.now.addingTimeInterval(-7 * 86_400)
        #expect(updated(last, attempted: true)
            == "Updated " + UsageFormat.dateClock(last, locale: Self.enGB, timeZone: Self.utc))
        #expect(UsageFormat.dateClock(
            ISO8601DateFormatter().date(from: "2026-12-08T14:05:00Z")!, locale: Self.enGB, timeZone: Self.utc)
            == "8 Dec at 14:05")
    }

    @Test func updatedInTheFutureCountsAsJustNow() {
        #expect(updated(Self.now.addingTimeInterval(500), attempted: true) == "Updated just now")
    }

    // MARK: clock

    @Test func clockUses24HourInEnGB() {
        let date = ISO8601DateFormatter().date(from: "2026-12-10T15:40:00Z")!
        #expect(UsageFormat.clock(date, locale: Self.enGB, timeZone: Self.utc) == "15:40")
    }

    @Test func clockHonoursTimeZone() {
        let date = ISO8601DateFormatter().date(from: "2026-12-10T15:40:00Z")!
        let bangkok = TimeZone(identifier: "Asia/Bangkok")!
        #expect(UsageFormat.clock(date, locale: Self.enGB, timeZone: bangkok) == "22:40")
    }

    @Test func weekdayClock() {
        let date = ISO8601DateFormatter().date(from: "2026-12-14T07:00:00Z")!
        #expect(UsageFormat.weekdayClock(date, locale: Self.enGB, timeZone: Self.utc) == "Mon 07:00")
    }

    @Test(arguments: ["en_GB", "en_US", "th_TH"])
    func shownWeekdayClockNeverBreaks(identifier: String) {
        let date = ISO8601DateFormatter().date(from: "2026-12-14T07:00:00Z")!
        let locale = Locale(identifier: identifier)
        let plain = UsageFormat.weekdayClock(date, locale: locale, timeZone: Self.utc)
        let shown = UsageFormat.shownWeekdayClock(date, locale: locale, timeZone: Self.utc)
        #expect(!shown.contains(" "))
        #expect(shown == plain.replacingOccurrences(of: " ", with: "\u{00A0}"))
        #expect(shown != plain)
    }

    // MARK: spoken

    static let spokenCases: [(Double, String)] = [
        (30, "less than a minute"), (60, "1 minute"), (2580, "43 minutes"), (3600, "1 hour"),
        (3900, "1 hour 5 minutes"), (7980, "2 hours 13 minutes"), (86400, "1 day"),
        (273_600, "3 days 4 hours"), (-3, "less than a minute"),
    ]

    @Test(arguments: spokenCases)
    func spokenDuration(seconds: Double, expected: String) {
        #expect(UsageFormat.spokenDuration(seconds) == expected)
    }

    static let spokenTokenCases: [(Int, String)] = [
        (0, "0"), (840, "840"), (306_400, "306 thousand"), (1_234_567, "1.2 million"),
    ]

    @Test(arguments: spokenTokenCases)
    func spokenTokens(n: Int, expected: String) {
        #expect(UsageFormat.spokenTokens(n) == expected)
    }
}
