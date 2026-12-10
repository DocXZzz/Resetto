import Foundation

public struct LimitRowModel: Equatable, Sendable {
    public var title: String
    public var subtitle: String
    public var percentText: String
    /// 0...100 for the progress bar.
    public var barValue: Double
    /// nil = no data.
    public var severity: UsageSeverity?
    public var detail: String
    /// The part of `detail` shown in red when a limit is reached.
    public var detailEmphasis: String?
    public var accessibilityValue: String

    public init(
        title: String, subtitle: String, percentText: String, barValue: Double,
        severity: UsageSeverity?, detail: String, detailEmphasis: String? = nil,
        accessibilityValue: String
    ) {
        self.title = title
        self.subtitle = subtitle
        self.percentText = percentText
        self.barValue = barValue
        self.severity = severity
        self.detail = detail
        self.detailEmphasis = detailEmphasis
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
) -> (session: LimitRowModel, weekly: LimitRowModel) {
    let session = row(
        title: "Session", subtitle: "5-hour", window: state.snapshot?.session,
        notStartedDetail: "Not started · starts with your next message",
        gaveUp: state.resetGaveUp, loading: state.isFetching && state.snapshot == nil,
        now: now, locale: locale, timeZone: timeZone)
    let weekly = row(
        title: "Weekly", subtitle: "7-day", window: state.snapshot?.weekly,
        notStartedDetail: "Not started",
        gaveUp: state.resetGaveUp, loading: state.isFetching && state.snapshot == nil,
        now: now, locale: locale, timeZone: timeZone)
    return (session, weekly)
}

private let dayLength: TimeInterval = 86_400

private func row(
    title: String, subtitle: String, window: LimitWindow?, notStartedDetail: String,
    gaveUp: Bool, loading: Bool, now: Date, locale: Locale, timeZone: TimeZone
) -> LimitRowModel {
    guard let window else {
        return LimitRowModel(
            title: title, subtitle: subtitle, percentText: "—", barValue: 0, severity: nil,
            detail: loading ? "Loading…" : "No data yet",
            accessibilityValue: loading ? "Loading" : "No data yet")
    }

    let percent = displayPercent(window.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let phase = WindowPhase(window, now: now, gaveUp: gaveUp)
    let used = "\(percent) percent used"
    let atLimit = severity == .limit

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
        if atLimit {
            detail = "Limit reached"
            emphasis = "Limit reached"
        } else {
            detail = notStartedDetail
        }
        spoken = "\(used), not started"
    case .upcoming(let remaining):
        let resetsAt = window.resetsAt ?? now
        let clock = UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone)
        let far = remaining >= dayLength
        let when = far
            ? "resets \(UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone))"
            : "resets in \(UsageFormat.panelDuration(remaining)) (\(clock))"
        if atLimit {
            detail = "Limit reached · \(when)"
            emphasis = "Limit reached"
        } else if far {
            detail = "Resets \(UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone))"
        } else {
            detail = "Resets in \(UsageFormat.panelDuration(remaining)) · \(clock)"
        }
        let atTime = far
            ? UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone)
            : clock
        spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(atTime)"
    }

    switch severity {
    case .warning: spoken += ", warning"
    case .critical: spoken += ", critical"
    case .limit: spoken += ", limit reached"
    case .normal: break
    }

    return LimitRowModel(
        title: title, subtitle: subtitle, percentText: percentText,
        barValue: min(max(window.utilization, 0), 100), severity: severity,
        detail: detail, detailEmphasis: emphasis, accessibilityValue: spoken)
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
