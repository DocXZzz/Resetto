import Foundation

/// What one source (the CLI cache or the statusline file) knows. Either window may be missing.
public struct UsageReading: Equatable, Sendable {
    public var session: LimitWindow?
    public var weekly: LimitWindow?
    /// When the numbers were produced (cache) or received (statusline).
    public var at: Date

    public init(session: LimitWindow?, weekly: LimitWindow?, at: Date) {
        self.session = session
        self.weekly = weekly
        self.at = at
    }

    public init(_ snapshot: UsageSnapshot) {
        self.init(session: snapshot.session, weekly: snapshot.weekly, at: snapshot.fetchedAt)
    }

    /// Drops windows whose reset time has passed. Claude Code stops sending a window once it
    /// resets, so the statusline file can keep one that would otherwise beat a fresh cache.
    public func unexpired(at now: Date) -> UsageReading {
        func live(_ window: LimitWindow?) -> LimitWindow? {
            guard let window else { return nil }
            if let resetsAt = window.resetsAt, resetsAt <= now { return nil }
            return window
        }
        return UsageReading(session: live(session), weekly: live(weekly), at: at)
    }
}

/// Merges two sources window by window. The statusline `receivedAt` says when the bridge ran,
/// not how old its numbers are (an idle CLI session re-sends old limits), so it never decides.
public enum SourcePicker {
    /// Reset times this close are the same window.
    private static let sameWindow: TimeInterval = 60

    public static func merge(_ first: UsageReading?, _ second: UsageReading?) -> UsageSnapshot? {
        guard let first else { return second.flatMap(snapshot) }
        guard let second else { return snapshot(first) }
        let session = pick(first.session, first.at, second.session, second.at)
        let weekly = pick(first.weekly, first.at, second.weekly, second.at)
        guard let window = session?.window else { return nil }
        let times = [session?.at, weekly?.at].compactMap { $0 }
        return UsageSnapshot(session: window, weekly: weekly?.window, fetchedAt: times.max() ?? first.at)
    }

    /// The cache is trusted as is; the statusline file first loses windows that already reset.
    public static func merge(cache: UsageReading?, statusline: UsageReading?, now: Date) -> UsageSnapshot? {
        merge(cache, statusline?.unexpired(at: now))
    }

    private static func snapshot(_ reading: UsageReading) -> UsageSnapshot? {
        reading.session.map { UsageSnapshot(session: $0, weekly: reading.weekly, fetchedAt: reading.at) }
    }

    /// A tie goes to the first source.
    private static func pick(
        _ a: LimitWindow?, _ aTime: Date, _ b: LimitWindow?, _ bTime: Date
    ) -> (window: LimitWindow, at: Date)? {
        guard let a else { return b.map { ($0, bTime) } }
        guard let b else { return (a, aTime) }
        let aReset = a.resetsAt ?? .distantPast
        let bReset = b.resetsAt ?? .distantPast
        let sameReset = (a.resetsAt == nil && b.resetsAt == nil)
            || (a.resetsAt != nil && b.resetsAt != nil && abs(aReset.timeIntervalSince(bReset)) <= sameWindow)
        let bWins = sameReset ? b.utilization > a.utilization : bReset > aReset
        return bWins ? (b, bTime) : (a, aTime)
    }
}
