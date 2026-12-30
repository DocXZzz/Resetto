import Foundation
import Testing
@testable import UsageCore

/// WCAG relative luminance.
private func luminance(_ color: PixelColor) -> Double {
    func linear(_ shift: UInt32) -> Double {
        let value = Double((color.rgb >> shift) & 0xFF) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
}

private func contrast(_ a: PixelColor, _ b: PixelColor) -> Double {
    let (la, lb) = (luminance(a), luminance(b))
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
}

private func isElevenSquare(_ rows: [String]) -> Bool {
    let allowed = Set("#." + String(PixelColor.allCases.map(\.rawValue)))
    return rows.count == 11 && rows.allSatisfy { $0.count == 11 && $0.allSatisfy(allowed.contains) }
}

@Suite struct PanelArtTests {
    @Test(arguments: ThemeID.allCases, [0, 1, 30, 50, 80, 100])
    func goldenWeeklyItems(theme: ThemeID, left: Int) throws {
        let expected = try golden("pip-\(theme.rawValue)-\(left)")
        let actual = weeklyItem(theme, left: left).rows
        #expect(actual == expected, Comment(rawValue: firstDifference(actual, expected)))
    }

    @Test(arguments: ThemeID.allCases)
    func goldenGrounds(theme: ThemeID) throws {
        let expected = try golden("ground-\(theme.rawValue)")
        let actual = groundTexture(theme).rows
        #expect(actual == expected, Comment(rawValue: firstDifference(actual, expected)))
    }

    @Test(arguments: ThemeID.allCases)
    func weeklyItemsAddUp(theme: ThemeID) {
        let full = weeklyItem(theme, left: 100), empty = weeklyItem(theme, left: 0)
        #expect(weeklyItems(theme, used: 0) == Array(repeating: full, count: 10))
        #expect(weeklyItems(theme, used: 100) == Array(repeating: empty, count: 10))
        #expect(weeklyItems(theme, used: 130) == Array(repeating: empty, count: 10))
        #expect(
            weeklyItems(theme, used: 18)
                == Array(repeating: full, count: 8) + [weeklyItem(theme, left: 20), empty])
    }

    @Test(arguments: PixelIcon.allCases)
    func iconsAreElevenSquare(icon: PixelIcon) {
        #expect(isElevenSquare(icon.rows))
    }

    @Test func busyDotsGoRound() {
        for step in -1...16 {
            let rows = PixelIcon.busyRows(step: step)
            #expect(isElevenSquare(rows), "step \(step)")
            #expect(rows == PixelIcon.busyRows(step: step + 8), "step \(step)")
            // Three lit dots of four pixels each.
            #expect(rows.joined().filter { $0 == "#" }.count == 12, "step \(step)")
        }
        #expect(Set((0..<8).map { PixelIcon.busyRows(step: $0) }).count == 8)
    }

    @Test func severityIcons() {
        #expect(UsageSeverity.normal.icon == nil)
        #expect(UsageSeverity.warning.icon == .warning)
        #expect(UsageSeverity.critical.icon == .critical)
        #expect(UsageSeverity.limit.icon == .limit)
    }

    @Test(arguments: ThemeID.allCases)
    func textIsReadable(theme: ThemeID) {
        let skin = theme.skin
        let text: [(PixelColor, [PixelColor])] = [
            (.cream, [skin.ground, skin.slot, skin.bar, skin.key]),
            (skin.secondary, [skin.ground, skin.slot, skin.bar]),
            (.ink, [skin.box]),
            (.brick, [skin.box]),
        ]
        for (color, backgrounds) in text {
            for background in backgrounds {
                #expect(contrast(color, background) >= 4.5, "\(color) on \(background)")
            }
        }
        // The pattern's own colors lie behind text on the ground.
        let texture = groundTexture(theme).rows.joined()
        for background in PixelColor.allCases where texture.contains(background.rawValue) {
            for color in [PixelColor.cream, skin.secondary] {
                #expect(contrast(color, background) >= 4.5, "\(color) on the ground's \(background)")
            }
        }
        for (color, background) in [(skin.accent, skin.ground), (skin.accent, skin.bar), (.ink, skin.box)] {
            #expect(contrast(color, background) >= 3, "\(color) on \(background)")
        }
    }

    @Test func themeConstants() {
        #expect(ThemeID.allCases.map(\.companion) == ["The wizard", "The rabbit", "The duck", "The cat"])
        #expect(ThemeID.allCases.map(\.tailColumn) == [6, 15, 45, 9])
        #expect(ThemeID.allCases.map(\.previewOrigin.x) == [0, 6, 6, 0])
        #expect(ThemeID.allCases.map(\.previewOrigin.y) == [37, 35, 21, 35])
    }

    @Test(arguments: ThemeID.allCases)
    func portraitsAreFilled(theme: ThemeID) {
        let canvas = portrait(theme)
        #expect(canvas.width == 18)
        #expect(canvas.height == 18)
        #expect(!canvas.rows.joined().contains("."))
    }

    /// At 80% used the scene's duck would be drowsy and off-center; the portrait keeps it awake.
    @Test func duckPortraitIsAwake() {
        let canvas = portrait(.duck)
        #expect(canvas[11, 6] == .white)
        #expect(canvas[12, 6] == .dark)
        #expect(canvas[12, 8] == .dark)
    }

    @Test func cropClips() {
        var canvas = PixelCanvas(width: 3, height: 2)
        canvas.rect(0, 0, 3, 2, .sky)
        #expect(canvas.cropped(x: 1, y: 0, width: 2, height: 2).rows == ["aa", "aa"])
        #expect(canvas.cropped(x: 2, y: 1, width: 3, height: 2).rows == ["a..", "..."])
        #expect(canvas.cropped(x: -1, y: -1, width: 2, height: 2).rows == ["..", ".a"])
        #expect(canvas.cropped(x: 10, y: 10, width: 1, height: 1).rows == ["."])
    }
}
