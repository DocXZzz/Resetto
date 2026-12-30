import Foundation
import Testing
@testable import UsageCore

private let now = ISO8601DateFormatter().date(from: "2026-12-10T13:27:00Z")!
private let locale = Locale(identifier: "en_GB")
private let utc = TimeZone(identifier: "UTC")!

private let in2h13m = now.addingTimeInterval(2 * 3600 + 13 * 60)  // 15:40
private let in5h20m = now.addingTimeInterval(5 * 3600 + 20 * 60)  // 18:47
private let nextMonday = ISO8601DateFormatter().date(from: "2026-12-14T07:00:00Z")!
private let past = now.addingTimeInterval(-5)

private func state(
    session: Double = 42, sessionReset: Date? = in2h13m,
    weekly: Double? = 18, weeklyReset: Date? = nextMonday, gaveUp: Bool = false
) -> AppState {
    var s = AppState()
    s.apply(
        success: UsageSnapshot(
            session: LimitWindow(utilization: session, resetsAt: sessionReset),
            weekly: weekly.map { LimitWindow(utilization: $0, resetsAt: weeklyReset) },
            fetchedAt: now),
        at: now)
    s.resetGaveUp = gaveUp
    return s
}

private func failed(_ error: UsageFetchError, _ base: AppState = AppState()) -> AppState {
    var s = base
    s.apply(error: error)
    return s
}

private func speech(_ state: AppState, _ theme: ThemeID = .potion) -> SpeechModel {
    presentSpeech(state, theme: theme, now: now, locale: locale, timeZone: utc)
}

/// What the box says while nothing is wrong.
private func said(_ title: String, _ fact: SpeechFact) -> SpeechModel {
    SpeechModel(title: title, facts: [fact], showsRetry: false, isProblem: false)
}

private let sessionFact = SpeechFact(text: "Session resets at 15:40")

private func weeklyLimitFact(_ text: String) -> SpeechFact {
    SpeechFact(severity: .limit, word: "Weekly limit", text: text)
}

private func warned(_ severity: UsageSeverity, _ text: String) -> SpeechFact {
    let word = switch severity {
    case .normal: ""
    case .warning: "Warning"
    case .critical: "Critical"
    case .limit: "Limit reached"
    }
    return SpeechFact(severity: severity, word: word, text: text)
}

private let lines: [ThemeID: [String]] = [
    .potion: [
        "Fresh brew. Go for it!", "Plenty of mana left.", "Mana is running low…", "Only a few drops left.",
        "The flask is dry.",
    ],
    .moon: [
        "Full moon tonight!", "The night is still bright.", "The moon is thinning…", "Only a sliver left.",
        "New moon. Time to rest.",
    ],
    .duck: [
        "A full tub. Jump in!", "The water is lovely.", "The tub is getting shallow…", "Barely a puddle left.",
        "The tub is empty.",
    ],
    .sakura: [
        "Full bloom today!", "Plenty of blossoms left.", "Petals are falling fast…", "Only a few petals left.",
        "Bare branches. Rest now.",
    ],
]

@Suite struct SpeechPresenterTests {
    @Test func weeklyTimeFollowsTimeZone() {
        let model = presentSpeech(
            state(session: 20, weekly: 100), theme: .potion, now: now, locale: locale,
            timeZone: TimeZone(identifier: "Asia/Bangkok")!)
        #expect(model.facts == [weeklyLimitFact("Resets Mon\u{00A0}14:00")])
    }

    @Test(arguments: ThemeID.allCases)
    func sessionLines(theme: ThemeID) throws {
        let expected = try #require(lines[theme])
        let facts = [
            sessionFact, sessionFact, warned(.warning, "Resets at 15:40"), warned(.critical, "Resets at 15:40"),
            warned(.limit, "Resets at 15:40"),
        ]
        for (index, session) in [0.0, 42, 78, 93, 103].enumerated() {
            #expect(speech(state(session: session), theme) == said(expected[index], facts[index]), "\(session)")
        }
    }

    @Test func sessionWithoutResetTime() {
        #expect(
            speech(state(session: 0, sessionReset: nil))
                == said("Fresh brew. Go for it!", SpeechFact(text: "Starts with your next message")))
        #expect(
            speech(state(session: 93, sessionReset: nil))
                == said("Only a few drops left.", warned(.critical, "No reset time yet")))
    }

    @Test(arguments: [78.0, 100])
    func sessionWithoutResetTimeAboveNormalSaysSo(percent: Double) {
        let box = speech(state(session: percent, sessionReset: nil))
        #expect(box.facts.map(\.text) == ["No reset time yet"])
    }

    @Test func sessionResettingAtTheLimit() {
        #expect(speech(state(session: 100, sessionReset: past)).facts == [warned(.limit, "Resetting…")])
    }

    @Test func sessionResetExactlyNowCountsAsPassed() {
        #expect(speech(state(sessionReset: now)).facts == [SpeechFact(text: "Resetting…")])
    }

    @Test func sessionClockFollowsTimeZone() {
        let box = presentSpeech(
            state(), theme: .potion, now: now, locale: locale, timeZone: TimeZone(identifier: "Asia/Bangkok")!)
        #expect(box.facts == [SpeechFact(text: "Session resets at 22:40")])
    }

    @Test(arguments: [(false, "Resetting…"), (true, "Waiting for new reset time")])
    func sessionPastReset(gaveUp: Bool, text: String) {
        #expect(
            speech(state(sessionReset: past, gaveUp: gaveUp))
                == said("Plenty of mana left.", SpeechFact(text: text)))
        #expect(
            speech(state(session: 78, sessionReset: past, gaveUp: gaveUp))
                == said("Mana is running low…", warned(.warning, text)))
    }

    @Test func sessionResetOverADayAway() {
        #expect(
            speech(state(sessionReset: nextMonday))
                == said("Plenty of mana left.", SpeechFact(text: "Session resets Mon\u{00A0}07:00")))
        #expect(
            speech(state(session: 78, sessionReset: nextMonday))
                == said("Mana is running low…", warned(.warning, "Resets Mon\u{00A0}07:00")))
    }

    @Test(arguments: [82.0, 94])
    func weeklyRunningLow(weekly: Double) {
        #expect(speech(state(weekly: weekly)) == said("The week is wearing me out…", sessionFact))
    }

    @Test func weeklyRunningLowYieldsToTheSession() {
        #expect(
            speech(state(session: 93, weekly: 94))
                == said("Only a few drops left.", warned(.critical, "Resets at 15:40")))
    }

    @Test func weeklyLimit() {
        #expect(
            speech(state(session: 20, weekly: 100))
                == said("That's it for this week.", weeklyLimitFact("Resets Mon\u{00A0}07:00")))
    }

    @Test(arguments: [
        (Optional(in5h20m), false, "Resets at 18:47"),
        (past, false, "Resetting…"),
        (past, true, "Waiting for new reset time"),
        (nil, false, "No reset time yet"),
    ])
    func weeklyLimitResetTimes(reset: Date?, gaveUp: Bool, text: String) {
        #expect(
            speech(state(session: 20, weekly: 100, weeklyReset: reset, gaveUp: gaveUp))
                == said("That's it for this week.", weeklyLimitFact(text)))
    }

    @Test func bothAtLimitShowsTheLaterReset() {
        #expect(
            speech(state(session: 100, weekly: 100))
                == said("That's it for this week.", weeklyLimitFact("Resets Mon\u{00A0}07:00")))
        #expect(
            speech(state(session: 100, weekly: 100, weeklyReset: in2h13m))
                == said("That's it for this week.", weeklyLimitFact("Resets at 15:40")))
        #expect(
            speech(state(session: 100, sessionReset: in5h20m, weekly: 100, weeklyReset: in2h13m))
                == said("The flask is dry.", warned(.limit, "Resets at 18:47")))
    }

    @Test(arguments: [
        (nil, Optional(in2h13m), "Resets at 15:40"),
        (past, in2h13m, "Resets at 15:40"),
        (in5h20m, nil, "No reset time yet"),
        (in5h20m, past, "Resetting…"),
    ])
    func bothAtLimitWithoutBothTimes(sessionReset: Date?, weeklyReset: Date?, text: String) {
        let box = speech(
            state(session: 100, sessionReset: sessionReset, weekly: 100, weeklyReset: weeklyReset))
        #expect(box == said("That's it for this week.", weeklyLimitFact(text)))
    }

    @Test func notSignedIn() {
        #expect(
            speech(failed(.signIn(.notSignedIn), state()))
                == SpeechModel(
                    title: "Sign in to Claude Code",
                    facts: [SpeechFact(text: "Run `claude` in Terminal and log in, then try again.")],
                    showsRetry: true, isProblem: true))
    }

    @Test func commandNotFound() {
        #expect(
            speech(failed(.signIn(.cliNotFound)))
                == SpeechModel(
                    title: "Claude Code command not found",
                    facts: [
                        SpeechFact(text: "Resetto reads your usage through the Claude Code command-line tool. Install it, then try again."),
                        SpeechFact(text: "Looks in `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin` and `/usr/local/bin`."),
                    ],
                    showsRetry: true, isProblem: true))
    }

    @Test(arguments: [
        (124, "Claude Code took too long to answer. Try again."),
        (3, "Claude Code couldn't read your usage (error 3). Try again."),
    ])
    func failedUpdate(status: Int, message: String) {
        #expect(
            speech(failed(.cliFailed(status: status), state()))
                == SpeechModel(
                    title: "Couldn't update usage",
                    facts: [SpeechFact(severity: .warning, text: message), sessionFact],
                    showsRetry: true, isProblem: true))
    }

    @Test func formatChanged() {
        #expect(
            speech(failed(.formatChanged, state()))
                == SpeechModel(
                    title: "Usage data format changed",
                    facts: [
                        SpeechFact(severity: .warning, text: "Claude Code's usage data changed. Resetto needs an update."),
                        sessionFact,
                    ],
                    showsRetry: false, isProblem: true))
    }

    @Test func failedUpdateKeepsTheNumbersFact() {
        let message = SpeechFact(severity: .warning, text: "Claude Code took too long to answer. Try again.")
        func facts(_ base: AppState) -> [SpeechFact] { speech(failed(.cliFailed(status: 124), base)).facts }
        #expect(facts(state(session: 78)) == [message, warned(.warning, "Resets at 15:40")])
        #expect(facts(state(session: 20, weekly: 100)) == [message, weeklyLimitFact("Resets Mon\u{00A0}07:00")])
        #expect(facts(AppState()) == [message, SpeechFact(text: "No data yet")])
    }

    @Test func loading() {
        let box = said("Let me check…", SpeechFact(text: "Loading usage…"))
        #expect(speech(AppState()) == box)
        #expect(speech(AppState(attempted: true, isFetching: true)) == box)
    }

    @Test func noData() {
        #expect(
            speech(AppState(attempted: true))
                == said("I have no numbers yet.", SpeechFact(text: "No data yet")))
    }

    @Test func noWeeklyWindow() {
        #expect(speech(state(weekly: nil)) == said("Plenty of mana left.", sessionFact))
    }
}
