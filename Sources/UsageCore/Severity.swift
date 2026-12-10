public enum UsageSeverity: Int, Comparable, Sendable {
    case normal, warning, critical, limit

    public static func < (lhs: UsageSeverity, rhs: UsageSeverity) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Whole-number percent shown in the UI: floor, never below 0. No upper clamp.
public func displayPercent(_ utilization: Double) -> Int {
    guard !utilization.isNaN else { return 0 }
    let bounded = min(max(utilization, 0), 1_000_000_000)
    return Int(bounded.rounded(.down))
}

public extension UsageSeverity {
    /// Thresholds are applied to the displayed integer.
    init(displayPercent: Int) {
        switch displayPercent {
        case ..<75: self = .normal
        case 75..<90: self = .warning
        case 90..<100: self = .critical
        default: self = .limit
        }
    }

    /// Symbol shown next to the percent in the panel. `nil` for normal.
    var symbolName: String? {
        switch self {
        case .normal: nil
        case .warning: "exclamationmark.triangle.fill"
        case .critical: "exclamationmark.octagon.fill"
        case .limit: "hourglass"
        }
    }
}
