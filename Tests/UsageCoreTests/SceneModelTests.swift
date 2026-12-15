import Foundation
import Testing
@testable import UsageCore

private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func minutes(_ n: Double) -> Date { now.addingTimeInterval(n * 60) }

private func state(
    session: Double = 42, reset: Date? = minutes(133), weekly: Double? = 18, gaveUp: Bool = false
) -> AppState {
    var s = AppState()
    s.apply(
        success: UsageSnapshot(
            session: LimitWindow(utilization: session, resetsAt: reset),
            weekly: weekly.map { LimitWindow(utilization: $0, resetsAt: minutes(5000)) },
            fetchedAt: now),
        at: now)
    s.resetGaveUp = gaveUp
    return s
}

private func scene(_ s: AppState) -> SceneModel { presentScene(s, now: now) }

@Suite struct SceneModelTests {
    @Test func loading() {
        for s in [AppState(), AppState(attempted: true, isFetching: true)] {
            let model = scene(s)
            #expect(model.usedText == "…")
            #expect(model.timeText == "…")
            #expect(model.pictureUsed == nil)
            #expect(model.time == nil)
            #expect(model.mood == .awake)
            #expect(model.placeholder == .loading)
        }
    }

    @Test func unknownAfterError() {
        var s = AppState()
        s.apply(error: .server(status: 503))
        let model = scene(s)
        #expect(model.usedText == "—")
        #expect(model.timeText == "—")
        #expect(model.pictureUsed == nil)
        #expect(model.time == nil)
        #expect(model.mood == .awake)
        #expect(model.placeholder == .unknown)
    }

    @Test(arguments: [SignInProblem.notSignedIn, .keychainDenied, .expired])
    func signedOutHidesOldValues(problem: SignInProblem) {
        var s = state(session: 93, weekly: 95)
        s.apply(error: .signIn(problem))
        let model = scene(s)
        #expect(model.usedText == "—")
        #expect(model.timeText == "—")
        #expect(model.pictureUsed == nil)
        #expect(model.time == nil)
        #expect(model.mood == .awake)
        #expect(model.placeholder == .unknown)
    }

    @Test func notStarted() {
        let model = scene(state(session: 0, reset: nil))
        #expect(model.usedText == "0%")
        #expect(model.timeText == "—")
        #expect(model.pictureUsed == 0)
        #expect(model.time == nil)
        #expect(model.placeholder == nil)
    }

    @Test func normal() {
        let model = scene(state())
        #expect(model.usedText == "42%")
        #expect(model.timeText == "2h13m")
        #expect(model.pictureUsed == 42)
        #expect(model.time == 133.0 / 300.0)
        #expect(model.mood == .awake)
        #expect(model.placeholder == nil)
    }

    @Test func warningCriticalAndLimit() {
        let warning = scene(state(session: 78, reset: minutes(80)))
        #expect(warning.usedText == "78%")
        #expect(warning.timeText == "1h20m")
        #expect(warning.mood == .drowsy)

        let critical = scene(state(session: 93, reset: minutes(48)))
        #expect(critical.usedText == "93%")
        #expect(critical.timeText == "48m")
        #expect(critical.mood == .asleep)

        let limit = scene(state(session: 103, reset: minutes(65)))
        #expect(limit.usedText == "103%")
        #expect(limit.timeText == "1h5m")
        #expect(limit.pictureUsed == 100)
        #expect(limit.mood == .asleep)
    }

    @Test func moodLimitsFollowTheDisplayedInteger() {
        #expect(scene(state(session: 74.9)).mood == .awake)
        #expect(scene(state(session: 75)).mood == .drowsy)
        #expect(scene(state(session: 89.9)).mood == .drowsy)
        #expect(scene(state(session: 90)).mood == .asleep)
    }

    @Test func limitWithoutResetTime() {
        let model = scene(state(session: 100, reset: nil))
        #expect(model.usedText == "100%")
        #expect(model.timeText == "—")
        #expect(model.time == nil)
        #expect(model.mood == .asleep)
    }

    @Test func resetting() {
        let model = scene(state(reset: now.addingTimeInterval(-5)))
        #expect(model.usedText == "42%")
        #expect(model.timeText == "…")
        #expect(model.time == 0)
        #expect(model.pictureUsed == 42)
    }

    @Test func gaveUp() {
        let model = scene(state(reset: now.addingTimeInterval(-5), gaveUp: true))
        #expect(model.usedText == "42%?")
        #expect(model.timeText == "—")
        #expect(model.time == nil)
        #expect(model.pictureUsed == 42)
    }

    @Test func underAMinute() {
        let model = scene(state(reset: now.addingTimeInterval(30)))
        #expect(model.timeText == "<1m")
        #expect(model.time == 30.0 / 18_000.0)
    }

    @Test func problemsKeepValues() {
        let normal = scene(state())
        for error in [UsageFetchError.offline, .formatChanged, .network, .rateLimited(retryAfter: nil)] {
            var s = state()
            s.apply(error: error)
            #expect(scene(s) == normal)
        }
        var stale = state()
        stale.lastSuccess = now.addingTimeInterval(-3_000)
        #expect(scene(stale) == normal)
    }

    @Test func weeklyDrivesMoodOnly() {
        let warning = scene(state(session: 12, weekly: 82))
        #expect(warning.mood == .drowsy)
        #expect(warning.weeklyMood == .drowsy)
        #expect(warning.usedText == "12%")
        #expect(warning.pictureUsed == 12)
        #expect(scene(state(session: 12, weekly: 100)).mood == .asleep)
        #expect(scene(state(session: 12, weekly: nil)).mood == .awake)
        #expect(scene(state(session: 93, weekly: 10)).mood == .asleep)
    }

    @Test func oddInput() {
        let nan = scene(state(session: .nan))
        #expect(nan.usedText == "0%")
        #expect(nan.pictureUsed == 0)
        #expect(scene(state(session: -5)).usedText == "0%")

        let huge = scene(state(session: 1e12))
        #expect(huge.usedText == "999%")
        #expect(huge.pictureUsed == 100)

        let far = scene(state(reset: minutes(47 * 60)))
        #expect(far.time == 1)
        #expect(far.timeText == "1d23h")
    }

    @Test func sampleIsTheDocumentedPreview() {
        #expect(SceneModel.sample.pictureUsed == 42)
        #expect(SceneModel.sample.usedText == "42%")
        #expect(SceneModel.sample.timeText == "2h13m")
        #expect(SceneModel.sample.weeklyMood == .awake)
    }

    @Test func refillSteps() throws {
        let refill = try #require(Refill(lastShown: 93, current: 5))
        #expect(refill.pictureUsed(step: 0) == 93)
        #expect(refill.pictureUsed(step: 1) == 89)
        #expect(refill.pictureUsed(step: 21) == 9)
        #expect(refill.pictureUsed(step: 22) == 5)
        #expect(refill.pictureUsed(step: 40) == 5)
        #expect(refill.pictureUsed(step: -3) == 93)
        #expect(!refill.isFinished(step: 21))
        #expect(refill.isFinished(step: 22))
        #expect(!refill.isFinished(step: -1))
    }

    @Test func refillFromOverTheLimitStartsAtOneHundred() throws {
        let refill = try #require(Refill(lastShown: 103, current: 0))
        #expect(refill.pictureUsed(step: 0) == 100)
        #expect(!refill.isFinished(step: 24))
        #expect(refill.isFinished(step: 25))
        #expect(refill.pictureUsed(step: 25) == 0)
    }

    @Test func refillOnlyWhenTheValueFalls() {
        #expect(Refill(lastShown: 42, current: 42) == nil)
        #expect(Refill(lastShown: 42, current: 60) == nil)
        #expect(Refill(lastShown: nil, current: 5) == nil)
        #expect(Refill(lastShown: 50, current: nil) == nil)
        #expect(Refill(lastShown: 120, current: 100) == nil)
        #expect(Refill(lastShown: 50, current: 49) != nil)
    }

    @Test func refillChangesPictureOnly() throws {
        let base = scene(state(session: 5, reset: minutes(299), weekly: 18))
        let refill = try #require(Refill(lastShown: 93, current: 5))
        var shown = base
        shown.pictureUsed = refill.pictureUsed(step: 0)
        #expect(shown.usedText == "5%")
        #expect(shown.mood == .asleep)
        shown.pictureUsed = refill.pictureUsed(step: 22)
        #expect(shown.mood == .awake)
        #expect(shown == base)
    }
}
