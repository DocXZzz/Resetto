import Foundation

public enum Issue: Equatable, Sendable {
    case offline, formatChanged, server(status: Int), rateLimited, network
}

/// `since` is the time of the last successful update (the data the panel still shows).
public enum Banner: Equatable, Sendable {
    case offline(since: Date?)
    case formatChanged
    case error(status: Int?, since: Date?)
    case stale(lastSuccess: Date)
}

public struct AppState: Equatable, Sendable {
    public var snapshot: UsageSnapshot?
    public var lastSuccess: Date?
    public var attempted: Bool
    public var isFetching: Bool
    public var issue: Issue?
    public var signIn: SignInProblem?
    public var today: TodayScanResult?
    public var resetGaveUp: Bool

    public init(
        snapshot: UsageSnapshot? = nil, lastSuccess: Date? = nil, attempted: Bool = false,
        isFetching: Bool = false, issue: Issue? = nil, signIn: SignInProblem? = nil,
        today: TodayScanResult? = nil, resetGaveUp: Bool = false
    ) {
        self.snapshot = snapshot
        self.lastSuccess = lastSuccess
        self.attempted = attempted
        self.isFetching = isFetching
        self.issue = issue
        self.signIn = signIn
        self.today = today
        self.resetGaveUp = resetGaveUp
    }

    public static let staleAfter: TimeInterval = 600

    public mutating func apply(success snapshot: UsageSnapshot, at time: Date) {
        self.snapshot = snapshot
        lastSuccess = time
        issue = nil
        signIn = nil
        attempted = true
        if resetGaveUp {
            let windows = [snapshot.session] + (snapshot.weekly.map { [$0] } ?? [])
            resetGaveUp = windows.contains { ($0.resetsAt ?? .distantFuture) <= time }
        }
    }

    public mutating func apply(error: UsageFetchError) {
        attempted = true
        switch error {
        case .signIn(let problem):
            signIn = problem
            issue = nil
        case .offline:
            signIn = nil
            issue = .offline
        case .formatChanged:
            signIn = nil
            issue = .formatChanged
        case .server(let status):
            signIn = nil
            issue = .server(status: status)
        case .rateLimited:
            signIn = nil
            issue = .rateLimited
        case .network:
            signIn = nil
            issue = .network
        }
    }

    public func isStale(now: Date) -> Bool {
        guard let lastSuccess else { return false }
        return now.timeIntervalSince(lastSuccess) > Self.staleAfter
    }

    /// Signed-out states replace the rows and take precedence over every banner.
    /// Priority: offline > format changed > endpoint error > stale.
    public func banner(now: Date) -> Banner? {
        if signIn != nil { return nil }
        switch issue {
        case .offline:
            return .offline(since: lastSuccess)
        case .formatChanged:
            return .formatChanged
        case .server(let status):
            return .error(status: status, since: lastSuccess)
        case .rateLimited, .network:
            return .error(status: nil, since: lastSuccess)
        case nil:
            if let lastSuccess, isStale(now: now) { return .stale(lastSuccess: lastSuccess) }
            return nil
        }
    }
}
