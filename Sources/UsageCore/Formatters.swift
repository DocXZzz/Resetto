import Foundation

public enum UsageFormat {
    // MARK: durations

    private static func parts(_ seconds: TimeInterval) -> (days: Int, hours: Int, minutes: Int)? {
        guard seconds.isFinite else { return nil }
        let totalMinutes = Int((max(seconds, 0) / 60).rounded(.down))
        guard totalMinutes >= 1 else { return nil }
        return (totalMinutes / 1440, (totalMinutes % 1440) / 60, totalMinutes % 60)
    }

    private static func duration(_ seconds: TimeInterval, separator: String) -> String {
        guard let p = parts(seconds) else { return "<1m" }
        if p.days > 0 { return "\(p.days)d\(separator)\(p.hours)h" }
        if p.hours > 0 { return "\(p.hours)h\(separator)\(p.minutes)m" }
        return "\(p.minutes)m"
    }

    /// Menu bar form, no spaces: `43m`, `2h13m`, `3d4h`. Seconds are floored to minutes.
    public static func labelDuration(_ seconds: TimeInterval) -> String {
        duration(seconds, separator: "")
    }

    /// Panel form, with a space: `43m`, `2h 13m`, `3d 4h`.
    public static func panelDuration(_ seconds: TimeInterval) -> String {
        duration(seconds, separator: " ")
    }

    // MARK: tokens

    /// `<1000` as is; up to 999K without decimals; from 999_500 as `M` with one decimal.
    public static func tokens(_ n: Int) -> String {
        scaledTokens(n, thousand: "K", million: "M")
    }

    private static func scaledTokens(_ n: Int, thousand: String, million: String) -> String {
        if n < 1000 { return String(n) }
        if n < 999_500 { return "\((n + 500) / 1000)\(thousand)" }
        let tenths = (n + 50_000) / 100_000
        return "\(tenths / 10).\(tenths % 10)\(million)"
    }

    // MARK: updated text

    public static func updated(
        lastSuccess: Date?, attempted: Bool, now: Date, calendar: Calendar, locale: Locale
    ) -> String {
        guard let lastSuccess else {
            return attempted ? "Not updated yet" : "Loading usage…"
        }
        let age = max(0, now.timeIntervalSince(lastSuccess))
        if age < 60 { return "Updated just now" }
        if age < 3600 { return "Updated \(Int(age / 60)) min ago" }
        if age < 86_400 { return "Updated \(Int(age / 3600)) hr ago" }
        if age < 7 * 86_400 {
            return "Updated " + weekdayClock(lastSuccess, locale: locale, timeZone: calendar.timeZone)
        }
        return "Updated " + dateClock(lastSuccess, locale: locale, timeZone: calendar.timeZone)
    }

    // MARK: clock

    public static func clock(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        date.formatted(Date.FormatStyle(locale: locale, timeZone: timeZone).hour().minute())
    }

    public static func weekdayClock(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, timeZone: timeZone)
                .weekday(.abbreviated).hour().minute())
    }

    public static func dateClock(_ date: Date, locale: Locale, timeZone: TimeZone) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, timeZone: timeZone)
                .month(.abbreviated).day().hour().minute())
    }

    // MARK: spoken forms (accessibility)

    private static func unit(_ n: Int, _ name: String) -> String {
        "\(n) \(name)\(n == 1 ? "" : "s")"
    }

    /// `2 hours 13 minutes`, `1 hour`, `3 days 4 hours`, `less than a minute`.
    public static func spokenDuration(_ seconds: TimeInterval) -> String {
        guard let p = parts(seconds) else { return "less than a minute" }
        var pieces: [String]
        if p.days > 0 {
            pieces = [unit(p.days, "day")]
            if p.hours > 0 { pieces.append(unit(p.hours, "hour")) }
        } else if p.hours > 0 {
            pieces = [unit(p.hours, "hour")]
            if p.minutes > 0 { pieces.append(unit(p.minutes, "minute")) }
        } else {
            pieces = [unit(p.minutes, "minute")]
        }
        return pieces.joined(separator: " ")
    }

    /// `Updated 2 hr ago` → `Updated 2 hours ago`; other `updated` texts pass through.
    public static func spokenUpdated(_ text: String) -> String {
        text.replacing(/(\d+) (hr|min) ago/) { m in
            unit(Int(m.1) ?? 0, m.2 == "hr" ? "hour" : "minute") + " ago"
        }
    }

    /// `840`, `306 thousand`, `1.2 million`.
    public static func spokenTokens(_ n: Int) -> String {
        scaledTokens(n, thousand: " thousand", million: " million")
    }
}
