import Foundation

/// Pure helpers for the "reset time passed" sequence. The store only wires them to sleeps.
public enum ResetWatch {
    /// True when any window's reset time is at or before `now`.
    public static func hasPassed(_ snapshot: UsageSnapshot?, now: Date) -> Bool {
        resetTimes(snapshot).contains { $0 <= now }
    }

    /// The earliest reset time worth waiting for. After giving up, reset times already
    /// in the past are ignored so the sequence does not restart for them.
    public static func nextTarget(_ snapshot: UsageSnapshot?, now: Date, gaveUp: Bool) -> Date? {
        resetTimes(snapshot).filter { !gaveUp || $0 > now }.min()
    }

    private static func resetTimes(_ snapshot: UsageSnapshot?) -> [Date] {
        guard let snapshot else { return [] }
        return [snapshot.session.resetsAt, snapshot.weekly?.resetsAt].compactMap { $0 }
    }
}
