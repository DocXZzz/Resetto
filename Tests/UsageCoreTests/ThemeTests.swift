import Foundation
import Testing
@testable import UsageCore

private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

private func minutes(_ n: Double) -> Date { now.addingTimeInterval(n * 60) }

private func state(session: Double, reset: Date?, weekly: Double? = 18) -> AppState {
    var s = AppState()
    s.apply(
        success: UsageSnapshot(
            session: LimitWindow(utilization: session, resetsAt: reset),
            weekly: weekly.map { LimitWindow(utilization: $0, resetsAt: minutes(5000)) },
            fetchedAt: now),
        at: now)
    return s
}

private func model(_ session: Double, _ minutesLeft: Double?, weekly: Double = 18) -> SceneModel {
    presentScene(state(session: session, reset: minutesLeft.map(minutes), weekly: weekly), now: now)
}

private struct GoldenCase: Sendable, CustomTestStringConvertible {
    let theme: ThemeID
    let name: String
    let model: SceneModel
    let frame: Int
    var testDescription: String { "\(theme.rawValue)-\(name)" }
}

private let goldenCases: [GoldenCase] = {
    var failed = AppState()
    failed.apply(error: .cliFailed(status: 1))
    let shared: [(String, SceneModel, Int)] = [
        ("normal", model(42, 133), 8),
        ("blink", model(42, 133), 36),
        ("later", model(42, 133), 61),
        ("drowsy", model(78, 80), 8),
        ("asleep", model(93, 48), 21),
        ("limit", model(103, 65), 8),
        ("full", model(0, nil), 8),
        ("resetting", presentScene(state(session: 42, reset: now.addingTimeInterval(-5)), now: now), 8),
        ("loading", presentScene(AppState(), now: now), 8),
        ("unknown", presentScene(failed, now: now), 8),
        ("weekly", model(42, 133, weekly: 95), 8),
    ]
    let moonOnly: [(String, SceneModel, Int)] = [
        ("rabbit-blink", model(42, 133), 20),
        ("rabbit-hop", model(42, 133), 202),
        ("rabbit-hop-drowsy", model(78, 80), 202),
        ("rabbit-still-asleep", model(93, 48), 202),
    ]
    return ThemeID.allCases.flatMap { theme in
        (shared + (theme == .moon ? moonOnly : [])).map {
            GoldenCase(theme: theme, name: $0.0, model: $0.1, frame: $0.2)
        }
    }
}()

private let numberBarCases: [(String, SceneModel)] = {
    var failed = AppState()
    failed.apply(error: .cliFailed(status: 1))
    var gaveUp = state(session: 42, reset: now.addingTimeInterval(-5))
    gaveUp.resetGaveUp = true
    return [
        ("normal", model(42, 133)),
        ("limit", model(103, 48)),
        ("loading", presentScene(AppState(), now: now)),
        ("unknown", presentScene(failed, now: now)),
        ("gave-up", presentScene(gaveUp, now: now)),
        ("resetting", presentScene(state(session: 42, reset: now.addingTimeInterval(-5)), now: now)),
    ]
}()

func golden(_ name: String) throws -> [String] {
    let url = try #require(
        Bundle.module.url(forResource: name, withExtension: "txt", subdirectory: "Fixtures/golden"))
    return try String(contentsOf: url, encoding: .utf8)
        .split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
}

func firstDifference(_ actual: [String], _ expected: [String]) -> String {
    if actual.count != expected.count { return "row count \(actual.count), expected \(expected.count)" }
    for (index, pair) in zip(actual, expected).enumerated() where pair.0 != pair.1 {
        return "row \(index)\nactual:   \(pair.0)\nexpected: \(pair.1)"
    }
    return ""
}

private func isFilled(_ canvas: PixelCanvas) -> Bool {
    (0..<canvas.height).allSatisfy { y in (0..<canvas.width).allSatisfy { x in canvas[x, y] != nil } }
}

/// CPU-heavy cases in parallel delay the wall-clock limits in `FoundationProcessRunnerTests`.
@Suite(.serialized) struct ThemeTests {
    @Test(arguments: goldenCases)
    fileprivate func goldenScenes(_ item: GoldenCase) throws {
        let expected = try golden("\(item.theme.rawValue)-\(item.name)")
        let actual = renderScene(item.theme.theme, item.model, frame: item.frame).rows
        #expect(actual == expected, Comment(rawValue: firstDifference(actual, expected)))
    }

    @Test(arguments: numberBarCases.map(\.0))
    func goldenNumberBar(name: String) throws {
        let model = try #require(numberBarCases.first { $0.0 == name }).1
        let expected = try golden("hud-\(name)")
        let actual = renderNumberBar(model).rows
        #expect(actual == expected, Comment(rawValue: firstDifference(actual, expected)))
    }

    @Test(arguments: ThemeID.allCases, [("0", Optional(0)), ("42", 42), ("74", 74), ("unknown", nil)])
    func goldenIcons(theme: ThemeID, level: (String, Int?)) throws {
        let expected = try golden("\(theme.rawValue)-icon-\(level.0)")
        let actual = theme.theme.icon(used: level.1).rows
        #expect(actual == expected, Comment(rawValue: firstDifference(actual, expected)))
    }

    @Test func iconSubscriptMatchesRows() {
        let icon = ThemeID.moon.theme.icon(used: 42)
        for y in 0..<IconBitmap.size {
            for x in 0..<IconBitmap.size {
                let row = Array(icon.rows[y])
                #expect(icon[x, y] == (row[x] == "#"))
            }
        }
    }

    @Test func moonOffsetIsMonotonic() {
        #expect(abs(moonOffset(used: 0) - 2) < 1e-6)
        #expect(moonOffset(used: 100) == 0)
        for used in 0..<100 {
            #expect(moonOffset(used: used) > moonOffset(used: used + 1))
        }
    }

    @Test(arguments: [10, 25, 50, 75, 90])
    func moonLitAreaMatchesQuotaLeft(used: Int) {
        var scene = SceneModel.sample
        scene.pictureUsed = used
        scene.time = nil
        let canvas = renderScene(ThemeID.moon.theme, scene, frame: 8)
        var disc = 0, lit = 0
        for y in -19...19 {
            for x in -19...19 where x * x + y * y <= 365 {
                disc += 1
                if [.cream, .white, .gold, .corkTop].contains(canvas[50 + x, 30 + y]) { lit += 1 }
            }
        }
        let litPercent = Double(lit) / Double(disc) * 100
        #expect(abs(litPercent - Double(100 - used)) <= 2)
    }

    @Test(arguments: [0, 1, 50, 99, 100])
    func blossomsMatchQuotaLeft(used: Int) {
        let shown = SakuraTheme.blossoms(used: used)
        #expect(shown.count == 100 - used)
        #expect(Set(shown).count == shown.count)
    }

    @Test func blossomsOnlyFallAsUsageGrows() {
        for used in 0..<100 {
            let after = Set(SakuraTheme.blossoms(used: used + 1))
            #expect(after.isSubset(of: SakuraTheme.blossoms(used: used)), "used \(used)")
        }
    }

    @Test(arguments: ThemeID.allCases, [0, 50, 100, nil] as [Int?])
    func noEmptyPixels(theme: ThemeID, used: Int?) {
        var scene = SceneModel.sample
        scene.pictureUsed = used
        scene.placeholder = used == nil ? .unknown : nil
        for frame in stride(from: 0, to: 700, by: 7) {
            let canvas = renderScene(theme.theme, scene, frame: frame)
            #expect(isFilled(canvas), "frame \(frame)")
        }
    }

    @Test(arguments: ThemeID.allCases)
    func everyInputDraws(theme: ThemeID) {
        for used in [-5, 0, 1, 99, 100, 150, nil] as [Int?] {
            for time in [nil, 0, 0.0001, 0.5, 1] as [Double?] {
                for mood in [SceneMood.awake, .drowsy, .asleep] {
                    var scene = SceneModel.sample
                    scene.pictureUsed = used
                    scene.time = time
                    scene.weeklyMood = mood
                    let canvas = renderScene(theme.theme, scene, frame: 8)
                    #expect(isFilled(canvas), "used \(String(describing: used)), time \(String(describing: time)), \(mood)")
                }
            }
        }
    }

    @Test(arguments: ThemeID.allCases)
    func oddFramesNeverTrap(theme: ThemeID) {
        var untimed = SceneModel.sample
        untimed.time = nil
        var loading = SceneModel.sample
        loading.pictureUsed = nil
        loading.placeholder = .loading
        for mood in [SceneMood.awake, .drowsy, .asleep] {
            for var scene in [SceneModel.sample, untimed, loading] {
                scene.weeklyMood = mood
                for frame in [-1, -37, Int.min / 4, 1_000_000] {
                    let canvas = renderScene(theme.theme, scene, frame: frame)
                    #expect(canvas.height == 76)
                }
            }
        }
    }

    @Test func unknownStoredThemeIsPotion() {
        #expect(ThemeID(stored: nil) == .potion)
        #expect(ThemeID(stored: "") == .potion)
        #expect(ThemeID(stored: "eclipse") == .potion)
        #expect(ThemeID(stored: "moon") == .moon)
        #expect(ThemeID(stored: "potion") == .potion)
        #expect(ThemeID(stored: "duck") == .duck)
        #expect(ThemeID(stored: "Duck") == .potion)
        #expect(ThemeID(stored: "sakura") == .sakura)
    }

    @Test func namesAndHelp() {
        #expect(ThemeID.potion.theme.name == "MP potion")
        #expect(ThemeID.moon.theme.name == "Moon")
        #expect(ThemeID.duck.theme.name == "Rubber duck")
        #expect(ThemeID.sakura.theme.name == "Sakura")
        #expect(ThemeID.potion.theme.help == "The potion is the session quota left. The campfire is the time until reset.")
        #expect(ThemeID.moon.theme.help == "The moon is the session quota left. The ring is the time until reset.")
        #expect(ThemeID.duck.theme.help == "The water is the session quota left. The candle is the time until reset.")
        #expect(ThemeID.sakura.theme.help == "The blossoms are the session quota left. The lanterns are the time until reset.")
    }
}
