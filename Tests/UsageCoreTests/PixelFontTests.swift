import Testing
@testable import UsageCore

@Suite struct PixelFontTests {
    @Test(arguments: [
        ("100%", 30), ("103%?", 38), ("999%?", 38), ("4h59m", 38),
        ("<1m", 22), ("1d23h", 38), ("—", 6), ("…", 10),
    ])
    func widthsAtScaleTwo(text: String, width: Int) {
        #expect(PixelFont.width(text, scale: 2) == width)
    }

    @Test func widthsAtScaleOne() {
        #expect(PixelFont.width("USED", scale: 1) == 15)
        #expect(PixelFont.width("RESET IN", scale: 1) == 31)
        #expect(PixelFont.width("SESSION USED", scale: 1) == 47)
    }

    @Test func unknownCharactersTakeNoSpace() {
        #expect(PixelFont.width("", scale: 2) == 0)
        #expect(PixelFont.width("Z", scale: 2) == 0)
        #expect(PixelFont.width("1Z1", scale: 2) == PixelFont.width("11", scale: 2))
        var canvas = PixelCanvas(width: 10, height: 10)
        PixelFont.draw("Zq", x: 0, y: 0, scale: 1, color: .cream, on: &canvas)
        #expect(canvas == PixelCanvas(width: 10, height: 10))
    }

    @Test func drawsOneAtScaleOne() {
        var canvas = PixelCanvas(width: 4, height: 5)
        PixelFont.draw("1", x: 0, y: 0, scale: 1, color: .cream, on: &canvas)
        #expect(canvas.rows == [".f..", "ff..", ".f..", ".f..", "fff."])
    }

    @Test func ellipsisSitsOnTheBottomRow() {
        var canvas = PixelCanvas(width: 5, height: 5)
        PixelFont.draw("…", x: 0, y: 0, scale: 1, color: .cream, on: &canvas)
        #expect(canvas.rows == [".....", ".....", ".....", ".....", "f.f.f"])
    }

    @Test(arguments: [0.0, 59, 60, 3_599, 3_600, 17_999, 86_400, 600_000])
    func everyLabelDurationHasGlyphs(seconds: Double) {
        let text = UsageFormat.labelDuration(seconds)
        for character in text {
            #expect(PixelFont.hasGlyph(character), "no glyph for \(character) in \(text)")
        }
        #expect(PixelFont.width(text, scale: 2) <= 46)
    }
}
