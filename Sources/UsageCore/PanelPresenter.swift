import Foundation

/// Whether the row of weekly items shows. `spaceOnly` keeps its room while loading.
public enum ItemsVisibility: Equatable, Sendable {
    case shown, spaceOnly, hidden
}

public struct LimitRowModel: Equatable, Sendable {
    public var title: String
    /// nil = no data.
    public var used: Int?
    public var percentText: String
    /// nil = no data.
    public var severity: UsageSeverity?
    /// `Warning`, `Critical` or `Limit`; nil when normal or without data.
    public var word: String?
    public var detail: String
    public var showsItems: ItemsVisibility
    public var accessibilityValue: String

    public init(
        title: String, used: Int?, percentText: String, severity: UsageSeverity?, word: String?,
        detail: String, showsItems: ItemsVisibility, accessibilityValue: String
    ) {
        self.title = title
        self.used = used
        self.percentText = percentText
        self.severity = severity
        self.word = word
        self.detail = detail
        self.showsItems = showsItems
        self.accessibilityValue = accessibilityValue
    }
}

public struct SessionStatusModel: Equatable, Sendable {
    public var accessibilityValue: String

    public init(accessibilityValue: String) {
        self.accessibilityValue = accessibilityValue
    }
}

/// Today's counts, already formatted.
public struct TodayFigures: Equatable, Sendable {
    public var total: String
    public var input: String
    public var output: String
    public var cache: String
    public var messages: String

    public init(total: String, input: String, output: String, cache: String, messages: String) {
        self.total = total
        self.input = input
        self.output = output
        self.cache = cache
        self.messages = messages
    }
}

public enum TodayModel: Equatable, Sendable {
    case loading
    case stats(TodayFigures, accessibility: String)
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

func severityWord(_ severity: UsageSeverity) -> String? {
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
        return SessionStatusModel(accessibilityValue: loading ? "Loading" : "No data yet")
    }

    let percent = displayPercent(window.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let used = "\(percent) percent used"

    let spoken: String
    switch WindowPhase(window, now: now, gaveUp: gaveUp) {
    case .gaveUp:
        spoken = "\(used), waiting for new reset time"
    case .resetting:
        spoken = "\(used), resetting"
    case .notStarted:
        spoken = "\(used), not started"
    case .upcoming(let remaining):
        let resetsAt = window.resetsAt ?? now
        let when = remaining >= dayLength
            ? UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone)
            : UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone)
        spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(when)"
    }

    return SessionStatusModel(accessibilityValue: spoken + spokenSuffix(severity))
}

private func weeklyRow(
    _ window: LimitWindow?, gaveUp: Bool, loading: Bool, now: Date, locale: Locale, timeZone: TimeZone
) -> LimitRowModel {
    let title = "Weekly"
    guard let window else {
        return LimitRowModel(
            title: title, used: nil, percentText: "—", severity: nil, word: nil,
            detail: loading ? "Loading…" : "No data yet",
            // Ten empty items without data would read as used up.
            showsItems: loading ? .spaceOnly : .hidden,
            accessibilityValue: loading ? "Loading" : "No data yet")
    }

    let percent = displayPercent(window.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let phase = WindowPhase(window, now: now, gaveUp: gaveUp)
    let used = "\(percent) percent used"
    // `Limit reached` does not fit beside a three digit percent.
    let word = severity == .limit ? "Limit" : severityWord(severity)

    var percentText = "\(percent)%"
    let detail: String
    let spoken: String

    switch phase {
    case .gaveUp:
        percentText += "?"
        detail = "Waiting for new reset time"
        spoken = "\(used), waiting for new reset time"
    case .resetting:
        detail = "Resetting…"
        spoken = "\(used), resetting"
    case .notStarted:
        detail = severity == .limit ? "No reset time yet" : "Not started"
        spoken = "\(used), not started"
    case .upcoming(let remaining):
        let resetsAt = window.resetsAt ?? now
        let clock = UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone)
        let far = remaining >= dayLength
        let weekdayClock = UsageFormat.weekdayClock(resetsAt, locale: locale, timeZone: timeZone)
        detail = far
            ? "Resets \(UsageFormat.shownWeekdayClock(resetsAt, locale: locale, timeZone: timeZone))"
            : "Resets in \(UsageFormat.panelDuration(remaining)) · \(clock)"
        spoken = "\(used), resets in \(UsageFormat.spokenDuration(remaining)), at \(far ? weekdayClock : clock)"
    }

    return LimitRowModel(
        title: title, used: percent, percentText: percentText, severity: severity, word: word,
        detail: detail, showsItems: .shown, accessibilityValue: spoken + spokenSuffix(severity))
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
            TodayFigures(
                total: UsageFormat.tokens(stats.headlineTokens), input: UsageFormat.slotTokens(stats.input),
                output: UsageFormat.slotTokens(stats.output), cache: UsageFormat.slotTokens(stats.cacheTokens),
                messages: UsageFormat.slotMessages(stats.messages)),
            accessibility: "\(UsageFormat.spokenTokens(stats.headlineTokens)) tokens, \(stats.messages) \(noun)")
    }
}
