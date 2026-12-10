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

    // MARK: updated

    static let now = Date(timeIntervalSince1970: 1_796_000_000)

    private func updated(_ last: Date?, attempted: Bool) -> String {
        UsageFormat.updated(
            lastSuccess: last, attempted: attempted, now: Self.now,
            calendar: Self.utcCalendar, locale: Self.enGB)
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

    @Test func updatedAtExactlyAnHourIsStillRelative() {
        #expect(updated(Self.now.addingTimeInterval(-3600), attempted: true) == "Updated 60 min ago")
    }

    @Test func updatedOverAnHourUsesClock() {
        let last = Self.now.addingTimeInterval(-3601)
        let expected = "Updated " + UsageFormat.clock(last, locale: Self.enGB, timeZone: Self.utc)
        #expect(updated(last, attempted: true) == expected)
        #expect(expected.range(of: #"^Updated \d{2}:\d{2}$"#, options: .regularExpression) != nil)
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
