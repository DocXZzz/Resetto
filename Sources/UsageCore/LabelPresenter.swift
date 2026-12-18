import Foundation

/// The theme meter stands in for the gauge: normal severity with fresh data, and loading.
public enum LabelIcon: Equatable, Sendable {
    /// `used` is the percent in the label; nil draws the outline only.
    case meter(used: Int?)
    case symbol(String)
}

public struct LabelModel: Equatable, Sendable {
    public var icon: LabelIcon
    public var text: String
    public var accessibility: String

    public init(icon: LabelIcon, text: String, accessibility: String) {
        self.icon = icon
        self.text = text
        self.accessibility = accessibility
    }
}

enum UsageSymbol {
    static let gauge = "gauge.with.dots.needle.33percent"
    static let signedOut = "person.crop.circle.badge.exclamationmark"
    static let cliMissing = "terminal"
    static let problem = "exclamationmark.arrow.circlepath"

    static func forSeverity(_ severity: UsageSeverity) -> String {
        severity.symbolName ?? gauge
    }
}

/// Where a limit window stands relative to its reset time.
enum WindowPhase: Equatable {
    case notStarted
    case upcoming(remaining: TimeInterval)
    case resetting
    case gaveUp

    init(_ window: LimitWindow, now: Date, gaveUp: Bool) {
        guard let resetsAt = window.resetsAt else {
            self = .notStarted
            return
        }
        if resetsAt > now {
            self = .upcoming(remaining: resetsAt.timeIntervalSince(now))
        } else {
            self = gaveUp ? .gaveUp : .resetting
        }
    }
}

private struct Candidate {
    var isWeekly: Bool
    var window: LimitWindow
    var percent: Int
    var severity: UsageSeverity

    init(_ window: LimitWindow, isWeekly: Bool) {
        self.window = window
        self.isWeekly = isWeekly
        percent = displayPercent(window.utilization)
        severity = UsageSeverity(displayPercent: percent)
    }

    var name: String { isWeekly ? "Weekly" : "Session" }
}

/// Decision 2: severity, then percent, tie goes to session. Both at limit: later reset.
/// Among normal limits the session always drives (an idle session must not hand the label to weekly).
private func drivingLimit(session: Candidate, weekly: Candidate?) -> Candidate {
    guard let weekly else { return session }
    if session.severity == .limit && weekly.severity == .limit {
        let sessionReset = session.window.resetsAt ?? .distantPast
        let weeklyReset = weekly.window.resetsAt ?? .distantPast
        return weeklyReset > sessionReset ? weekly : session
    }
    if weekly.severity != session.severity {
        return weekly.severity > session.severity ? weekly : session
    }
    if session.severity == .normal { return session }
    return weekly.percent > session.percent ? weekly : session
}

public func presentLabel(_ state: AppState, now: Date) -> LabelModel {
    if let problem = state.signIn {
        let (symbol, reason) = switch problem {
        case .notSignedIn: (UsageSymbol.signedOut, "Sign in to Claude Code.")
        case .cliNotFound: (UsageSymbol.cliMissing, "Claude Code command not found.")
        }
        return LabelModel(icon: .symbol(symbol), text: "—", accessibility: "Claude usage. \(reason)")
    }

    guard let snapshot = state.snapshot else {
        if state.issue != nil {
            return LabelModel(
                icon: .symbol(UsageSymbol.problem), text: "—",
                accessibility: "Claude usage. Couldn't update usage.")
        }
        return LabelModel(icon: .meter(used: nil), text: "…", accessibility: "Claude usage. Loading.")
    }

    let session = Candidate(snapshot.session, isWeekly: false)
    let weekly = snapshot.weekly.map { Candidate($0, isWeekly: true) }
    let driver = drivingLimit(session: session, weekly: weekly)
    let phase = WindowPhase(driver.window, now: now, gaveUp: state.resetGaveUp)

    // The `?` marks an error, not data age.
    let uncertain = state.issue != nil || phase == .gaveUp
    let mark = uncertain ? "?" : ""
    let prefix = driver.isWeekly ? "W " : ""
    let percent = "\(driver.percent)%"

    var text: String
    switch phase {
    case .gaveUp:
        text = "\(prefix)\(percent)?"
    case .resetting:
        text = driver.severity == .limit ? "\(prefix)…\(mark)" : "\(prefix)\(percent)\(mark) · …"
    case .upcoming(let remaining):
        let duration = UsageFormat.labelDuration(remaining)
        text = driver.severity == .limit
            ? "\(prefix)\(duration)\(mark)"
            : "\(prefix)\(percent)\(mark) · \(duration)"
    case .notStarted:
        text = "\(prefix)\(percent)\(mark)"
    }

    var alsoWeekly: Candidate?
    if !driver.isWeekly, let weekly, weekly.severity >= .warning {
        text += " · W \(weekly.percent)%"
        alsoWeekly = weekly
    }

    // Decision 4: critical and limit keep their own symbol; otherwise a problem symbol wins.
    let symbol = (uncertain && driver.severity < .critical)
        ? UsageSymbol.problem
        : UsageSymbol.forSeverity(driver.severity)

    return LabelModel(
        icon: symbol == UsageSymbol.gauge ? .meter(used: driver.percent) : .symbol(symbol), text: text,
        accessibility: accessibility(driver: driver, phase: phase, also: alsoWeekly, refreshFailed: state.issue != nil))
}

private func accessibility(
    driver: Candidate, phase: WindowPhase, also: Candidate?, refreshFailed: Bool
) -> String {
    var parts: [String]
    if driver.severity == .limit {
        parts = ["\(driver.name) limit reached"]
    } else {
        parts = ["\(driver.name) \(driver.percent) percent used"]
        if driver.severity == .warning { parts.append("warning") }
        if driver.severity == .critical { parts.append("critical") }
    }
    switch phase {
    case .notStarted: if driver.severity != .limit { parts.append("not started") }
    case .upcoming(let remaining): parts.append("resets in \(UsageFormat.spokenDuration(remaining))")
    case .resetting: parts.append("resetting")
    case .gaveUp: parts.append("waiting for new reset time")
    }
    var sentence = "Claude usage. " + parts.joined(separator: ", ") + "."
    if let also {
        sentence += " Weekly \(also.percent) percent used, \(also.severity == .warning ? "warning" : also.severity == .critical ? "critical" : "limit reached")."
    }
    if refreshFailed { sentence += " Couldn't refresh usage." }
    return sentence
}
