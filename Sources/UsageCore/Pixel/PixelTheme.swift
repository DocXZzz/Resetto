import Foundation

/// An 11×11 monochrome menu bar icon.
public struct IconBitmap: Equatable, Sendable {
    public static let size = 11
    /// `#` is drawn, `.` is empty.
    public let rows: [String]

    init(_ isOn: (_ x: Int, _ y: Int) -> Bool) {
        rows = (0..<Self.size).map { y in
            String((0..<Self.size).map { x in isOn(x, y) ? "#" : "." })
        }
    }

    public subscript(x: Int, y: Int) -> Bool {
        guard x >= 0, y >= 0, x < Self.size, y < Self.size else { return false }
        return Array(rows[y])[x] == "#"
    }
}

public protocol PixelTheme: Sendable {
    var name: String { get }
    /// The scene tooltip.
    var help: String { get }
    /// Draws the scene into rows 0..<76.
    func draw(_ model: SceneModel, frame: Int, on canvas: inout PixelCanvas)
    /// `nil` draws the outline only.
    func icon(used: Int?) -> IconBitmap
}

public enum ThemeID: String, CaseIterable, Identifiable, Sendable {
    case potion, moon, duck, sakura

    public var id: String { rawValue }

    /// An unknown or missing stored value reads as `.potion`.
    public init(stored: String?) {
        self = stored.flatMap(ThemeID.init(rawValue:)) ?? .potion
    }

    public var theme: any PixelTheme {
        switch self {
        case .potion: PotionTheme()
        case .moon: MoonTheme()
        case .duck: DuckTheme()
        case .sakura: SakuraTheme()
        }
    }
}

public enum SceneFrame {
    /// Eyes open, everything on the ground: what a still picture shows.
    public static let still = 8
    public static let duration = 0.125
}

public func renderScene(
    _ theme: any PixelTheme, _ model: SceneModel, frame: Int, strip: Bool
) -> PixelCanvas {
    var canvas = PixelCanvas(width: SceneLayout.width, height: strip ? SceneLayout.heightWithStrip : SceneLayout.sceneHeight)
    theme.draw(model, frame: frame, on: &canvas)
    if strip { drawStrip(model, on: &canvas) }
    return canvas
}

enum SceneLayout {
    static let width = 100
    static let sceneHeight = 76
    static let stripHeight = 20
    static let heightWithStrip = sceneHeight + stripHeight
}

private func drawStrip(_ model: SceneModel, on canvas: inout PixelCanvas) {
    let top = SceneLayout.sceneHeight
    canvas.rect(0, Double(top), SceneLayout.width, SceneLayout.stripHeight, .ink)
    PixelFont.draw("USED", x: 5, y: top + 2, scale: 1, color: .glass, on: &canvas)
    PixelFont.draw(
        "RESET IN", x: 95 - PixelFont.width("RESET IN", scale: 1), y: top + 2, scale: 1,
        color: .glass, on: &canvas)
    PixelFont.draw(model.usedText, x: 5, y: top + 8, scale: 2, color: .cream, on: &canvas)
    PixelFont.draw(
        model.timeText, x: 95 - PixelFont.width(model.timeText, scale: 2), y: top + 8, scale: 2,
        color: .cream, on: &canvas)
}

// MARK: helpers shared by the themes

extension PixelCanvas {
    /// One pixel, clipped.
    mutating func plot(_ x: Int, _ y: Int, _ color: PixelColor) {
        rect(Double(x), Double(y), 1, 1, color)
    }

    /// `?` or `…` when there is no value, outlined to read on any background.
    mutating func drawPlaceholder(_ placeholder: ScenePlaceholder?, centerX: Int, centerY: Int, frame: Int) {
        guard let placeholder else { return }
        let glyph = placeholder == .unknown
            ? [".www.", "w...w", "....w", "..ww.", "..w..", ".....", "..w.."]
            : ["ww.ww.ww", "ww.ww.ww"]
        let left = centerX - glyph[0].count / 2, top = centerY - glyph.count / 2
        let passes: [(Int, Int, PixelColor)] = [
            (-1, 0, .ink), (1, 0, .ink), (0, -1, .ink), (0, 1, .ink), (1, 1, .ink), (-1, -1, .ink), (0, 0, .cream),
        ]
        for (dx, dy, color) in passes {
            for (j, row) in glyph.enumerated() {
                for (i, key) in row.enumerated() where key == "w" {
                    // The dots appear one by one.
                    if placeholder == .unknown || floorMod(frame, 12) >= i / 3 * 3 {
                        plot(left + i + dx, top + j + dy, color)
                    }
                }
            }
        }
    }

    /// Two rising Z letters.
    mutating func drawSleepZs(x: Int, y: Int, frame: Int) {
        for i in 0..<2 {
            let p = floorRemainder(Double(frame) / 2 + Double(i * 8), 16)
            let X = roundHalfUp(Double(x) + p / 3), Y = roundHalfUp(Double(y) - p)
            rect(Double(X), Double(Y), 4, 1, .white)
            rect(Double(X + 2), Double(Y + 1), 1, 1, .white)
            rect(Double(X + 1), Double(Y + 2), 1, 1, .white)
            rect(Double(X), Double(Y + 3), 4, 1, .white)
        }
    }
}

/// Floor-based, so a negative frame never gives a negative index.
func floorMod(_ value: Int, _ modulus: Int) -> Int {
    let remainder = value % modulus
    return remainder < 0 ? remainder + modulus : remainder
}

/// Built on the exact remainder: dividing first is off by a last bit and moves pixels near a threshold.
func floorRemainder(_ value: Double, _ modulus: Double) -> Double {
    (value.truncatingRemainder(dividingBy: modulus) + modulus).truncatingRemainder(dividingBy: modulus)
}

func roundHalfUp(_ value: Double) -> Int {
    let shifted = (value + 0.5).rounded(.down)
    guard shifted.isFinite else { return 0 }
    return Int(max(min(shifted, 1e9), -1e9))
}

/// The session percent the picture shows; unknown reads as full usage (empty).
func pictureLevel(_ model: SceneModel) -> Int {
    min(max(model.pictureUsed ?? 100, 0), 100)
}

/// Shadow distance in moon radii, so that the lit area equals the quota left.
func moonOffset(used: Int) -> Double {
    if used >= 100 { return 0 }
    let target = Double(max(used, 0)) / 100
    var lower = 0.0, upper = 2.0
    for _ in 0..<30 {
        let x = (lower + upper) / 2
        let overlap = (2 * acos(x / 2) - x / 2 * (4 - x * x).squareRoot()) / Double.pi
        if overlap > target { lower = x } else { upper = x }
    }
    return lower
}
