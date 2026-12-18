import Foundation

public enum Issue: Equatable, Sendable {
    case formatChanged, cliFailed(status: Int)
}

public enum Banner: Equatable, Sendable {
    case formatChanged
    case cliFailed(status: Int)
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

    /// `lastSuccess` is when the numbers were produced, not when they were applied: an offline
    /// run serves an old cache, and the footer must show its real age.
    public mutating func apply(success snapshot: UsageSnapshot, at time: Date) {
        update(snapshot: snapshot, at: time)
        issue = nil
        signIn = nil
        attempted = true
    }

    /// New numbers from the statusline: they do not prove the CLI refresh works, so any
    /// error that is showing stays.
    public mutating func update(snapshot: UsageSnapshot, at time: Date) {
        self.snapshot = snapshot
        lastSuccess = snapshot.fetchedAt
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
        case .formatChanged:
            signIn = nil
            issue = .formatChanged
        case .cliFailed(let status):
            signIn = nil
            issue = .cliFailed(status: status)
        }
    }

    /// Signed-out states replace the rows and take precedence over every banner.
    /// Old data is normal and never raises a banner.
    public var banner: Banner? {
        if signIn != nil { return nil }
        switch issue {
        case .formatChanged: return .formatChanged
        case .cliFailed(let status): return .cliFailed(status: status)
        case nil: return nil
        }
    }
}
