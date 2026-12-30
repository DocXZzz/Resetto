import Foundation

public struct SpeechFact: Equatable, Sendable {
    /// Picks the icon; nil for none.
    public var severity: UsageSeverity?
    /// Shown bold, followed by ` · `.
    public var word: String?
    /// Inline markdown, as in `SignedOutModel`.
    public var text: String

    public init(severity: UsageSeverity? = nil, word: String? = nil, text: String) {
        self.severity = severity
        self.word = word
        self.text = text
    }
}

public struct SpeechModel: Equatable, Sendable {
    public var title: String
    public var facts: [SpeechFact]
    public var showsRetry: Bool
    /// VoiceOver speaks the box only then; otherwise the scene already says the value.
    public var isProblem: Bool

    public init(title: String, facts: [SpeechFact], showsRetry: Bool, isProblem: Bool) {
        self.title = title
        self.facts = facts
        self.showsRetry = showsRetry
        self.isProblem = isProblem
    }
}

/// What the speech box under the scene says. The first matching state wins.
public func presentSpeech(
    _ state: AppState, theme: ThemeID, now: Date, locale: Locale, timeZone: TimeZone
) -> SpeechModel {
    if let problem = state.signIn {
        let model = presentSignedOut(problem)
        let texts = [model.message] + (model.detail.map { [$0] } ?? [])
        return SpeechModel(
            title: model.title, facts: texts.map { SpeechFact(text: $0) }, showsRetry: true, isProblem: true)
    }

    let numbers = state.snapshot.map {
        usageSpeech(
            $0, gaveUp: state.resetGaveUp, theme: theme, now: now, locale: locale, timeZone: timeZone)
    }

    if let banner = state.banner {
        let model = presentBanner(banner)
        let after = numbers?.fact ?? SpeechFact(text: "No data yet")
        return SpeechModel(
            title: model.title, facts: [SpeechFact(severity: .warning, text: model.message), after],
            showsRetry: model.showsRetry, isProblem: true)
    }

    let title: String
    let fact: SpeechFact
    if let numbers {
        (title, fact) = numbers
    } else if state.isFetching || !state.attempted {
        (title, fact) = ("Let me check…", SpeechFact(text: "Loading usage…"))
    } else {
        (title, fact) = ("I have no numbers yet.", SpeechFact(text: "No data yet"))
    }
    return SpeechModel(title: title, facts: [fact], showsRetry: false, isProblem: false)
}

private func usageSpeech(
    _ snapshot: UsageSnapshot, gaveUp: Bool, theme: ThemeID, now: Date, locale: Locale, timeZone: TimeZone
) -> (title: String, fact: SpeechFact) {
    func resetText(_ window: LimitWindow) -> String {
        switch WindowPhase(window, now: now, gaveUp: gaveUp) {
        case .gaveUp: return "Waiting for new reset time"
        case .resetting: return "Resetting…"
        case .notStarted: return "No reset time yet"
        case .upcoming(let remaining):
            let resetsAt = window.resetsAt ?? now
            return remaining >= 86_400
                ? "Resets \(UsageFormat.shownWeekdayClock(resetsAt, locale: locale, timeZone: timeZone))"
                : "Resets at \(UsageFormat.clock(resetsAt, locale: locale, timeZone: timeZone))"
        }
    }

    let session = snapshot.session
    let percent = displayPercent(session.utilization)
    let severity = UsageSeverity(displayPercent: percent)
    let weeklySeverity = snapshot.weekly.map {
        UsageSeverity(displayPercent: displayPercent($0.utilization))
    }

    if let weekly = snapshot.weekly, weeklySeverity == .limit {
        // The session line stays only when the session is what keeps the user waiting longer.
        let sessionEndsLater = severity == .limit
            && (weekly.resetsAt ?? .distantPast) > now
            && (session.resetsAt ?? .distantPast) > (weekly.resetsAt ?? .distantFuture)
        if !sessionEndsLater {
            return (
                "That's it for this week.",
                SpeechFact(severity: .limit, word: "Weekly limit", text: resetText(weekly)))
        }
    }

    let fact: SpeechFact
    if let word = severityWord(severity) {
        fact = SpeechFact(severity: severity, word: word, text: resetText(session))
    } else {
        let text = switch WindowPhase(session, now: now, gaveUp: gaveUp) {
        case .upcoming: "Session \(resetText(session).lowercasingFirst)"
        case .notStarted: "Starts with your next message"
        case .resetting, .gaveUp: resetText(session)
        }
        fact = SpeechFact(text: text)
    }

    if severity == .normal, let weeklySeverity, weeklySeverity > .normal, weeklySeverity < .limit {
        return ("The week is wearing me out…", fact)
    }
    return (theme.line(sessionPercent: percent), fact)
}

private extension String {
    var lowercasingFirst: String {
        prefix(1).lowercased() + dropFirst()
    }
}

private extension ThemeID {
    func line(sessionPercent percent: Int) -> String {
        let lines = switch self {
        case .potion:
            [
                "Fresh brew. Go for it!", "Plenty of mana left.", "Mana is running low…",
                "Only a few drops left.", "The flask is dry.",
            ]
        case .moon:
            [
                "Full moon tonight!", "The night is still bright.", "The moon is thinning…",
                "Only a sliver left.", "New moon. Time to rest.",
            ]
        case .duck:
            [
                "A full tub. Jump in!", "The water is lovely.", "The tub is getting shallow…",
                "Barely a puddle left.", "The tub is empty.",
            ]
        case .sakura:
            [
                "Full bloom today!", "Plenty of blossoms left.", "Petals are falling fast…",
                "Only a few petals left.", "Bare branches. Rest now.",
            ]
        }
        // Untouched has a line of its own; the rest follow the severity.
        return lines[percent == 0 ? 0 : UsageSeverity(displayPercent: percent).rawValue + 1]
    }
}
