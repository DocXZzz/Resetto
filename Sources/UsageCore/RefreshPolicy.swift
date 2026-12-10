import Foundation

public enum RefreshTrigger: Sendable, CaseIterable {
    case launch, timer, panelOpened, manual, wake, resetPassed
}

/// Pure timing decisions. The store only wires these to timers and notifications.
public struct RefreshPolicy: Sendable {
    public var interval: TimeInterval = 300
    public var minGap: TimeInterval = 60
    public var panelFreshness: TimeInterval = 60

    /// Upper bound for a server-provided retry delay. Keeps any deadline finite and sane.
    public static let maxRetryAfter: TimeInterval = 3600

    public init() {}

    private static let backoffSteps: [TimeInterval] = [120, 240, 480, 900]

    /// 0 failures: 0. Failures 1...4: 120, 240, 480, 900; then 900. Never below `retryAfter`.
    public func backoff(failures: Int, retryAfter: TimeInterval?) -> TimeInterval {
        guard failures > 0 else { return 0 }
        let step = Self.backoffSteps[min(failures, Self.backoffSteps.count) - 1]
        let hint = retryAfter.flatMap { $0.isFinite && $0 > 0 ? min($0, Self.maxRetryAfter) : nil } ?? 0
        return max(step, hint)
    }

    /// First delay is measured from the reset time, the others from the previous attempt.
    public func resetRetryDelays() -> [TimeInterval] { [10, 60, 120] }

    public func shouldFetch(
        _ trigger: RefreshTrigger, now: Date, lastAttempt: Date?, lastSuccess: Date?,
        backoffUntil: Date?, inFlight: Bool, paused: Bool
    ) -> Bool {
        if inFlight { return false }
        if paused { return trigger == .manual }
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
    /// Set after the Keychain was denied: only a manual refresh may fetch again.
    public var paused: Bool

    public init(
        lastAttempt: Date? = nil, lastSuccess: Date? = nil, failures: Int = 0,
        backoffUntil: Date? = nil, paused: Bool = false
    ) {
        self.lastAttempt = lastAttempt
        self.lastSuccess = lastSuccess
        self.failures = failures
        self.backoffUntil = backoffUntil
        self.paused = paused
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
        paused = false
    }

    public mutating func recordFailure(_ error: UsageFetchError, at time: Date, policy: RefreshPolicy) {
        lastAttempt = time
        switch error {
        case .signIn(.keychainDenied):
            paused = true
        case .signIn(.notSignedIn), .signIn(.expired):
            break
        case .rateLimited(let retryAfter):
            failures += 1
            backoffUntil = time.addingTimeInterval(policy.backoff(failures: failures, retryAfter: retryAfter))
        case .offline, .formatChanged, .server, .network:
            failures += 1
            backoffUntil = time.addingTimeInterval(policy.backoff(failures: failures, retryAfter: nil))
        }
    }

    /// nil while paused. Never attempted: `.distantPast` (due now).
    public func nextDue(policy: RefreshPolicy) -> Date? {
        if paused { return nil }
        guard let lastAttempt else { return .distantPast }
        let regular = lastAttempt.addingTimeInterval(policy.interval)
        let due = max(regular, backoffUntil ?? .distantPast)
        return min(due, regular.addingTimeInterval(RefreshPolicy.maxRetryAfter))
    }
}
