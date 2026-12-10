import Foundation
import Testing
@testable import UsageCore

private let t = Date(timeIntervalSince1970: 1_796_880_000)
private let policy = RefreshPolicy()

private func should(
    _ trigger: RefreshTrigger, now: Date = t,
    lastAttempt: Date? = nil, lastSuccess: Date? = nil, backoffUntil: Date? = nil,
    inFlight: Bool = false, paused: Bool = false
) -> Bool {
    policy.shouldFetch(
        trigger, now: now, lastAttempt: lastAttempt, lastSuccess: lastSuccess,
        backoffUntil: backoffUntil, inFlight: inFlight, paused: paused)
}

@Suite struct RefreshPolicyTests {
    @Test func defaults() {
        #expect(policy.interval == 300)
        #expect(policy.minGap == 60)
        #expect(policy.panelFreshness == 60)
        #expect(policy.resetRetryDelays() == [10, 60, 120])
    }

    static let backoffCases: [(Int, Double?, Double)] = [
        (0, nil, 0), (1, nil, 120), (2, nil, 240), (3, nil, 480), (4, nil, 900), (5, nil, 900),
        (9, nil, 900), (1, 600, 600), (4, 60, 900), (0, 600, 0),
    ]

    @Test(arguments: backoffCases)
    func backoff(failures: Int, retryAfter: Double?, expected: Double) {
        #expect(policy.backoff(failures: failures, retryAfter: retryAfter) == expected)
    }

    @Test func nothingFetchesWhileInFlight() {
        for trigger in RefreshTrigger.allCases {
            #expect(should(trigger, inFlight: true) == false)
        }
    }

    @Test func manualBypassesMinGapAndBackoff() {
        #expect(should(.manual, lastAttempt: t.addingTimeInterval(-5)))
        #expect(should(.manual, lastAttempt: t.addingTimeInterval(-5), backoffUntil: t.addingTimeInterval(500)))
    }

    @Test func timerRespectsMinGap() {
        #expect(should(.timer, lastAttempt: t.addingTimeInterval(-30)) == false)
        #expect(should(.timer, lastAttempt: t.addingTimeInterval(-61)))
    }

    @Test func panelOpenedNeedsStaleDataAndNoBackoff() {
        #expect(should(.panelOpened, lastAttempt: t.addingTimeInterval(-30), lastSuccess: t.addingTimeInterval(-30)) == false)
        #expect(should(.panelOpened, lastAttempt: t.addingTimeInterval(-90), lastSuccess: t.addingTimeInterval(-90)))
        #expect(should(
            .panelOpened, lastAttempt: t.addingTimeInterval(-90), lastSuccess: t.addingTimeInterval(-90),
            backoffUntil: t.addingTimeInterval(60)) == false)
    }

    @Test func panelOpenedWithExactlyFreshWindowDoesNotFetch() {
        #expect(should(.panelOpened, lastAttempt: t.addingTimeInterval(-60), lastSuccess: t.addingTimeInterval(-60)) == false)
    }

    @Test func panelOpenedWithoutAnySuccessFetches() {
        #expect(should(.panelOpened, lastAttempt: t.addingTimeInterval(-120)))
    }

    @Test func backoffBlocksAutomaticTriggers() {
        let until = t.addingTimeInterval(60)
        for trigger in [RefreshTrigger.wake, .timer, .resetPassed, .launch, .panelOpened] {
            #expect(should(trigger, lastAttempt: t.addingTimeInterval(-300), backoffUntil: until) == false)
        }
    }

    @Test func expiredBackoffNoLongerBlocks() {
        #expect(should(.timer, lastAttempt: t.addingTimeInterval(-300), backoffUntil: t.addingTimeInterval(-1)))
    }

    @Test func launchWithNothingRecordedFetches() {
        #expect(should(.launch))
    }

    @Test func resetPassedIgnoresMinGap() {
        #expect(should(.resetPassed, lastAttempt: t.addingTimeInterval(-50)))
        #expect(should(.timer, lastAttempt: t.addingTimeInterval(-50)) == false)
    }

    @Test func pausedAllowsOnlyManual() {
        for trigger in [RefreshTrigger.timer, .wake, .panelOpened, .resetPassed, .launch] {
            #expect(should(trigger, paused: true) == false)
        }
        #expect(should(.manual, paused: true))
    }

    @Test func wakeBurstProducesExactlyOneFetch() {
        var schedule = RefreshSchedule()
        schedule.recordAttempt(at: t)
        let woke = t.addingTimeInterval(3 * 3600)
        #expect(policy.shouldFetch(
            .wake, now: woke, lastAttempt: schedule.lastAttempt, lastSuccess: schedule.lastSuccess,
            backoffUntil: schedule.backoffUntil, inFlight: false, paused: schedule.paused))
        schedule.recordAttempt(at: woke)
        #expect(policy.shouldFetch(
            .timer, now: woke.addingTimeInterval(1), lastAttempt: schedule.lastAttempt,
            lastSuccess: schedule.lastSuccess, backoffUntil: schedule.backoffUntil,
            inFlight: false, paused: schedule.paused) == false)
    }
}

@Suite struct RefreshClampTests {
    @Test(arguments: [Double.infinity, .nan, -5, 1e300])
    func backoffNeverExceedsOneHourOrGoesNonFinite(retryAfter: Double) {
        let value = RefreshPolicy().backoff(failures: 1, retryAfter: retryAfter)
        #expect(value.isFinite)
        #expect(value >= 120)
        #expect(value <= 3600)
    }

    @Test func nextDueStaysFiniteForAbsurdBackoffUntil() {
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        let schedule = RefreshSchedule(lastAttempt: t, backoffUntil: .distantFuture)
        let due = schedule.nextDue(policy: RefreshPolicy())
        #expect(due == t.addingTimeInterval(300 + 3600))
    }
}

@Suite struct RefreshScheduleTests {
    @Test func freshScheduleIsDueImmediately() {
        let schedule = RefreshSchedule()
        #expect(schedule.nextDue(policy: policy) == .distantPast)
    }

    @Test func attemptSetsNextDueToInterval() {
        var schedule = RefreshSchedule()
        schedule.recordAttempt(at: t)
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(300))
    }

    @Test func twoFailuresBackOffFourMinutesButIntervalWins() {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.server(status: 503), at: t, policy: policy)
        schedule.recordFailure(.server(status: 503), at: t, policy: policy)
        #expect(schedule.failures == 2)
        #expect(schedule.backoffUntil == t.addingTimeInterval(240))
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(300))
    }

    @Test func fourFailuresBackOffFifteenMinutes() {
        var schedule = RefreshSchedule()
        for _ in 0..<4 { schedule.recordFailure(.network, at: t, policy: policy) }
        #expect(schedule.backoffUntil == t.addingTimeInterval(900))
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(900))
    }

    @Test func successResetsFailuresAndBackoff() {
        var schedule = RefreshSchedule()
        for _ in 0..<3 { schedule.recordFailure(.network, at: t, policy: policy) }
        schedule.recordSuccess(at: t)
        #expect(schedule.failures == 0)
        #expect(schedule.backoffUntil == nil)
        #expect(schedule.paused == false)
        #expect(schedule.lastSuccess == t)
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(300))
    }

    @Test func keychainDeniedPausesWithoutBackoff() {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.signIn(.keychainDenied), at: t, policy: policy)
        #expect(schedule.paused)
        #expect(schedule.backoffUntil == nil)
        #expect(schedule.nextDue(policy: policy) == nil)
    }

    @Test func successUnpauses() {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.signIn(.keychainDenied), at: t, policy: policy)
        schedule.recordSuccess(at: t.addingTimeInterval(10))
        #expect(schedule.paused == false)
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(310))
    }

    @Test(arguments: [SignInProblem.notSignedIn, .expired])
    func otherSignInProblemsKeepPollingWithoutBackoff(problem: SignInProblem) {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.signIn(problem), at: t, policy: policy)
        #expect(schedule.paused == false)
        #expect(schedule.backoffUntil == nil)
        #expect(schedule.failures == 0)
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(300))
    }

    @Test func rateLimitedUsesRetryAfterWhenLarger() {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.rateLimited(retryAfter: 1200), at: t, policy: policy)
        #expect(schedule.backoffUntil == t.addingTimeInterval(1200))
        #expect(schedule.nextDue(policy: policy) == t.addingTimeInterval(1200))
    }

    @Test func rateLimitedWithSmallRetryAfterKeepsBackoff() {
        var schedule = RefreshSchedule()
        schedule.recordFailure(.rateLimited(retryAfter: 5), at: t, policy: policy)
        #expect(schedule.backoffUntil == t.addingTimeInterval(120))
    }
}
