import Foundation

public struct LimitRowModel: Equatable, Sendable {
    public var title: String
    public var subtitle: String
    public var percentText: String
    /// nil = no data.
    public var severity: UsageSeverity?
    public var detail: String
    /// The leading part of `detail` shown in the primary color when a limit is above normal.
    public var detailEmphasis: String?
    public var accessibilityValue: String

    public init(
        title: String, subtitle: String, percentText: String,
        severity: UsageSeverity?, detail: String, detailEmphasis: String? = nil,
        accessibilityValue: String
    ) {
        self.title = title
        self.subtitle = subtitle
        self.percentText = percentText
        self.severity = severity
        self.detail = detail
        self.detailEmphasis = detailEmphasis
        self.accessibilityValue = accessibilityValue
    }
}

public struct SessionStatusModel: Equatable, Sendable {
    public var detail: String
    /// `42% used`, `Warning`, `Critical` or `Limit reached`; nil without data.
    public var trailing: String?
    public var severity: UsageSeverity?
    public var accessibilityValue: String

    public init(detail: String, trailing: String?, severity: UsageSeverity?, accessibilityValue: String) {
        self.detail = detail
        self.trailing = trailing
        self.severity = severity
        self.accessibilityValue = accessibilityValue
    }
}

public enum TodayModel: Equatable, Sendable {
    case loading
    case stats(headline: String, breakdown: String, accessibility: String)
    case noActivity
    case noLogs
    case unreadable
}

public func presentRows(
    _ state: AppState, now: Date, locale: Locale, timeZone: TimeZone
) -> (session: SessionStatusModel, weekly: LimitRowModel) {
    let loading = state.snapshot == nil && (state.isFetching || !state.attempted)
    let session = sessionStatus(
        state.snapshot?.session, gaveUp: state.resetGaveUp, loading: loading,
        now: now, locale: locale, timeZone: timeZone)
    let weekly = weeklyRow(
        state.snapshot?.weekly, gaveUp: state.resetGaveUp, loading: loading,
        now: now, locale: locale, timeZone: timeZone)
    return (session, weekly)
}

private let dayLength: TimeInterval = 86_400

private func severityWord(_ severity: UsageSeverity) -> String? {
    switch severity {
    case .normal: nil
    case .warning: "Warning"
    case .critical: "Critical"
    case .limit: "Limit reached"
    }
}

private func spokenSuffix(_ severity: UsageSeverity) -> String {
    switch severity {
    case .normal: ""
    case .warning: ", warning"
    case .critical: ", critical"
    case .limit: ", limit reached"
    }
}

private func sessionStatus(
    _ window: LimitWindow?, gaveUp: Bool, loading: Bool, now: Date, locale: Locale, timeZone: TimeZone
) -> SessionStatusModel {
    guard let window else {
        return SessionStatusModel(
            detail: loading ? "Loading…" : "No data yet", trailing: nil, severity: nil,
            accessibilityValue: loading ? "Loading" : "No data yet")
    }

    let percent = displayPercent(window.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let phase = WindowPhase(window, now: now, gaveUp: gaveUp)
    let used = "\(percent) percent used"
    let trailing = severityWord(severity) ?? "\(percent)% used"

    let detail: String
    let spoken: String
    switch phase {
    case .gaveUp:
        detail = "Waiting for new reset time"
        spoken = "\(used), waiting for new reset time"
    case .resetting:
        detail = "Resetting…"
        spoken = "\(used), resetting"
    case .notStarted:
        detail = severity == .normal ? "Starts with your next message" : "No reset time yet"
        spoken = "\(used), not started"
    case .upcoming(let remaining):
        let resetsAt = window.resetsAt ?? now
        let clock = UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone)
        if remaining >= dayLength {
            let when = UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone)
            detail = "Resets \(when)"
            spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(when)"
        } else {
            detail = "Resets at \(clock)"
            spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(clock)"
        }
    }

    return SessionStatusModel(
        detail: detail, trailing: trailing, severity: severity,
        accessibilityValue: spoken + spokenSuffix(severity))
}

private func weeklyRow(
    _ window: LimitWindow?, gaveUp: Bool, loading: Bool, now: Date, locale: Locale, timeZone: TimeZone
) -> LimitRowModel {
    let title = "Weekly", subtitle = "7-day"
    guard let window else {
        return LimitRowModel(
            title: title, subtitle: subtitle, percentText: "—", severity: nil,
            detail: loading ? "Loading…" : "No data yet",
            accessibilityValue: loading ? "Loading" : "No data yet")
    }

    let percent = displayPercent(window.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let phase = WindowPhase(window, now: now, gaveUp: gaveUp)
    let used = "\(percent) percent used"
    let word = severityWord(severity)

    var percentText = "\(percent)%"
    var detail: String
    var emphasis: String?
    var spoken: String

    switch phase {
    case .gaveUp:
        percentText += "?"
        detail = "Waiting for new reset time"
        spoken = "\(used), waiting for new reset time"
    case .resetting:
        detail = "Resetting…"
        spoken = "\(used), resetting"
    case .notStarted:
        if severity == .limit {
            detail = "Limit reached"
            emphasis = "Limit reached"
        } else {
            detail = "Not started"
        }
        spoken = "\(used), not started"
    case .upcoming(let remaining):
        let resetsAt = window.resetsAt ?? now
        let clock = UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone)
        let far = remaining >= dayLength
        let weekdayClock = UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone)
        if let word {
            let when = far
                ? "resets \(weekdayClock)"
                : "resets in \(UsageFormat.panelDuration(remaining)) (\(clock))"
            detail = "\(word) · \(when)"
            emphasis = word
        } else if far {
            detail = "Resets \(weekdayClock)"
        } else {
            detail = "Resets in \(UsageFormat.panelDuration(remaining)) · \(clock)"
        }
        spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(far ? weekdayClock : clock)"
    }

    return LimitRowModel(
        title: title, subtitle: subtitle, percentText: percentText, severity: severity,
        detail: detail, detailEmphasis: emphasis, accessibilityValue: spoken + spokenSuffix(severity))
}

public func presentToday(_ result: TodayScanResult?) -> TodayModel {
    switch result {
    case nil:
        return .loading
    case .noLogs:
        return .noLogs
    case .unreadable:
        return .unreadable
    case .stats(let stats):
        guard stats.messages > 0 else { return .noActivity }
        let noun = stats.messages == 1 ? "message" : "messages"
        return .stats(
            headline: "\(UsageFormat.tokens(stats.headlineTokens)) tokens · \(stats.messages) \(noun)",
            breakdown: "In \(UsageFormat.tokens(stats.input)) · Out \(UsageFormat.tokens(stats.output)) · Cache \(UsageFormat.tokens(stats.cacheTokens))",
            accessibility: "\(UsageFormat.spokenTokens(stats.headlineTokens)) tokens, \(stats.messages) \(noun)")
    }
}
