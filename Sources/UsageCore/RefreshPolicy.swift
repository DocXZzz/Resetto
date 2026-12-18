import Foundation

public enum RefreshTrigger: Sendable, CaseIterable {
    case launch, timer, panelOpened, manual, wake, resetPassed
}

/// Pure timing decisions. The store only wires these to timers and notifications.
public struct RefreshPolicy: Sendable {
    public var interval: TimeInterval = 300
    public var minGap: TimeInterval = 60
    public var panelFreshness: TimeInterval = 60

    public init() {}

    private static let backoffSteps: [TimeInterval] = [120, 240, 480, 900]

    /// 0 failures: 0. Failures 1...4: 120, 240, 480, 900; then 900.
    public func backoff(failures: Int) -> TimeInterval {
        guard failures > 0 else { return 0 }
        return Self.backoffSteps[min(failures, Self.backoffSteps.count) - 1]
    }

    /// First delay is measured from the reset time, the others from the previous attempt.
    public func resetRetryDelays() -> [TimeInterval] { [10, 60, 120] }

    public func shouldFetch(
        _ trigger: RefreshTrigger, now: Date, lastAttempt: Date?, lastSuccess: Date?,
        backoffUntil: Date?, inFlight: Bool
    ) -> Bool {
        if inFlight { return false }
        if trigger == .manual { return true }

        if let backoffUntil, backoffUntil > now { return false }

        if trigger != .resetPassed, let lastAttempt, now.timeIntervalSince(lastAttempt) < minGap {
            return false
        }

        if trigger == .panelOpened, let lastSuccess, now.timeIntervalSince(lastSuccess) <= panelFreshness {
            return false
        }
        return true
    }
}

public struct RefreshSchedule: Equatable, Sendable {
    public var lastAttempt: Date?
    public var lastSuccess: Date?
    public var failures: Int
    public var backoffUntil: Date?

    public init(
        lastAttempt: Date? = nil, lastSuccess: Date? = nil, failures: Int = 0,
        backoffUntil: Date? = nil
    ) {
        self.lastAttempt = lastAttempt
        self.lastSuccess = lastSuccess
        self.failures = failures
        self.backoffUntil = backoffUntil
    }

    public mutating func recordAttempt(at time: Date) {
        lastAttempt = time
    }

    /// Completion also counts as the latest attempt, so the interval runs from the end of a fetch.
    public mutating func recordSuccess(at time: Date) {
        lastAttempt = time
        lastSuccess = time
        failures = 0
        backoffUntil = nil
    }

    public mutating func recordFailure(_ error: UsageFetchError, at time: Date, policy: RefreshPolicy) {
        lastAttempt = time
        switch error {
        case .signIn:
            break
        case .formatChanged, .cliFailed:
            failures += 1
            backoffUntil = time.addingTimeInterval(policy.backoff(failures: failures))
        }
    }

    /// Never attempted: `.distantPast` (due now).
    public func nextDue(policy: RefreshPolicy) -> Date {
        guard let lastAttempt else { return .distantPast }
        let regular = lastAttempt.addingTimeInterval(policy.interval)
        return max(regular, backoffUntil ?? .distantPast)
    }
}
