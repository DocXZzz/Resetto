import Foundation

public struct LimitWindow: Equatable, Sendable {
    public var utilization: Double
    public var resetsAt: Date?

    public init(utilization: Double, resetsAt: Date?) {
        self.utilization = utilization
        self.resetsAt = resetsAt
    }
}

public struct UsageSnapshot: Equatable, Sendable {
    public var session: LimitWindow
    public var weekly: LimitWindow?
    public var fetchedAt: Date

    public init(session: LimitWindow, weekly: LimitWindow?, fetchedAt: Date) {
        self.session = session
        self.weekly = weekly
        self.fetchedAt = fetchedAt
    }
}
