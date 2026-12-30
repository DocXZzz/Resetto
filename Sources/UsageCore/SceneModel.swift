import Foundation

public enum SceneMood: Int, Comparable, Sendable {
    case awake, drowsy, asleep

    public static func < (lhs: SceneMood, rhs: SceneMood) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    init(_ severity: UsageSeverity) {
        switch severity {
        case .normal: self = .awake
        case .warning: self = .drowsy
        case .critical, .limit: self = .asleep
        }
    }
}

/// What the scene draws in the middle while there is no value.
public enum ScenePlaceholder: Sendable {
    case loading, unknown
}

public struct SceneModel: Equatable, Sendable {
    /// Session percent used, 0...100. nil = unknown.
    public var pictureUsed: Int?
    /// Fraction of the 5-hour window left, 0...1. nil = no reset time; 0 = resetting.
    public var time: Double?
    public var weeklyMood: SceneMood
    public var usedText: String
    public var timeText: String
    public var placeholder: ScenePlaceholder?
    /// Replaces the mood that the numbers would give; portraits stay awake.
    var forcedMood: SceneMood?

    public init(
        pictureUsed: Int?, time: Double?, weeklyMood: SceneMood, usedText: String,
        timeText: String, placeholder: ScenePlaceholder?
    ) {
        self.pictureUsed = pictureUsed
        self.time = time
        self.weeklyMood = weeklyMood
        self.usedText = usedText
        self.timeText = timeText
        self.placeholder = placeholder
    }

    /// The worse of the session picture and the weekly limit.
    public var mood: SceneMood {
        if let forcedMood { return forcedMood }
        let picture = pictureUsed.map { SceneMood(UsageSeverity(displayPercent: $0)) } ?? .awake
        return max(picture, weeklyMood)
    }

    /// Shown in Settings while there is no data.
    public static let sample = SceneModel(
        pictureUsed: 42, time: 133.0 / 300.0, weeklyMood: .awake, usedText: "42%",
        timeText: "2h13m", placeholder: nil)
}

private let sessionLength: TimeInterval = 5 * 3600

public func presentScene(_ state: AppState, now: Date) -> SceneModel {
    func blank(_ text: String, _ placeholder: ScenePlaceholder) -> SceneModel {
        SceneModel(
            pictureUsed: nil, time: nil, weeklyMood: .awake, usedText: text, timeText: text,
            placeholder: placeholder)
    }

    if state.signIn != nil { return blank("—", .unknown) }
    guard let snapshot = state.snapshot else {
        return state.attempted && !state.isFetching ? blank("—", .unknown) : blank("…", .loading)
    }

    let percent = displayPercent(snapshot.session.utilization)
    let phase = WindowPhase(snapshot.session, now: now, gaveUp: state.resetGaveUp)
    let weeklyMood = snapshot.weekly.map {
        SceneMood(UsageSeverity(displayPercent: displayPercent($0.utilization)))
    } ?? .awake

    var usedText = "\(min(percent, 999))%"
    let timeText: String
    let time: Double?
    switch phase {
    case .upcoming(let remaining):
        timeText = UsageFormat.labelDuration(remaining)
        time = min(max(remaining / sessionLength, 0), 1)
    case .resetting:
        timeText = "…"
        time = 0
    case .notStarted:
        timeText = "—"
        time = nil
    case .gaveUp:
        usedText += "?"
        timeText = "—"
        time = nil
    }

    return SceneModel(
        pictureUsed: min(percent, 100), time: time, weeklyMood: weeklyMood,
        usedText: usedText, timeText: timeText, placeholder: nil)
}

/// The picture drains from the old level to the new one, 4 points per frame.
public struct Refill: Equatable, Sendable {
    private let start: Int
    private let end: Int

    public init?(lastShown: Int?, current: Int?) {
        guard let lastShown, let current, current < min(lastShown, 100) else { return nil }
        start = min(lastShown, 100)
        end = current
    }

    public func pictureUsed(step: Int) -> Int {
        max(end, start - 4 * max(step, 0))
    }

    public func isFinished(step: Int) -> Bool {
        pictureUsed(step: step) == end
    }
}

/// What decides whether a drop in usage still has to be played as a refill.
public struct PanelGlance: Equatable, Sendable {
    public var visible: Bool
    public var percent: Int?
    public var motionAllowed: Bool

    public init(visible: Bool, percent: Int?, motionAllowed: Bool) {
        self.visible = visible
        self.percent = percent
        self.motionAllowed = motionAllowed
    }
}

/// The percent to remember as last shown. It stays at the old value while a refill is due
/// or playing; closing the panel counts as shown.
public func lastShownUsed(after new: PanelGlance, from old: PanelGlance, lastShown: Int?) -> Int? {
    guard let percent = new.percent else { return lastShown }
    if new.visible {
        let refillDue = new.motionAllowed && Refill(lastShown: lastShown, current: percent) != nil
        return refillDue ? lastShown : percent
    }
    return old.visible ? percent : lastShown
}
