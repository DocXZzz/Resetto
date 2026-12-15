import Testing
@testable import UsageCore

@Suite struct PixelCanvasTests {
    @Test func rectClipsToCanvas() {
        var canvas = PixelCanvas(width: 4, height: 4)
        canvas.rect(-1, -1, 3, 3, .sky)
        #expect(canvas.rows == ["aa..", "aa..", "....", "...."])

        var outside = PixelCanvas(width: 4, height: 4)
        outside.rect(10, 10, 2, 2, .sky)
        #expect(outside == PixelCanvas(width: 4, height: 4))
    }

    @Test func fractionsRoundHalfUp() {
        var a = PixelCanvas(width: 4, height: 1)
        a.rect(0.5, 0, 1, 1, .sky)
        #expect(a.rows == [".a.."])

        var b = PixelCanvas(width: 4, height: 1)
        b.rect(1.49, 0, 1, 1, .sky)
        #expect(b.rows == [".a.."])

        var c = PixelCanvas(width: 4, height: 1)
        c.rect(-0.5, 0, 1, 1, .sky)
        #expect(c.rows == ["a..."])
    }

    @Test func nonFiniteCoordinatesDrawNothing() {
        var canvas = PixelCanvas(width: 4, height: 4)
        canvas.rect(.nan, 0, 2, 2, .sky)
        canvas.rect(0, .infinity, 2, 2, .sky)
        canvas.rect(1e300, 0, 2, 2, .sky)
        #expect(canvas == PixelCanvas(width: 4, height: 4))
    }

    @Test func spriteScalesAndSkipsDots() {
        var canvas = PixelCanvas(width: 4, height: 2)
        canvas.sprite(["w."], x: 0, y: 0, scale: 2)
        #expect(canvas.rows == ["ww..", "ww.."])
    }

    @Test func subscriptReadsAndRejectsOutside() {
        var canvas = PixelCanvas(width: 2, height: 2)
        canvas.rect(1, 1, 1, 1, .gold)
        #expect(canvas[1, 1] == .gold)
        #expect(canvas[0, 0] == nil)
        #expect(canvas[5, 5] == nil)
        #expect(canvas[-1, 0] == nil)
    }

    @Test func paletteMatchesSpec() {
        #expect(PixelColor.allCases.count == 22)
        #expect(Set(PixelColor.allCases.map(\.rawValue)).count == 22)
        #expect(PixelColor(rawValue: "n")?.rgb == 0x26215C)
        #expect(PixelColor(rawValue: "y")?.rgb == 0xFAC775)
        #expect(PixelColor(rawValue: "f")?.rgb == 0xFAEEDA)
        #expect(PixelColor.allCases.map(\.rawValue).sorted() == Array("abcdefghiklmnoprstuvwy").sorted())
    }

    @Test func rgbxLayout() {
        var canvas = PixelCanvas(width: 2, height: 1)
        canvas.rect(0, 0, 1, 1, .flame)
        #expect(PixelColor.flame.rgb == 0xD85A30)
        #expect(canvas.rgbx() == [0xD8, 0x5A, 0x30, 0xFF, 0, 0, 0, 0xFF])
    }
}
