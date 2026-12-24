import Testing
@testable import UsageCore

@Suite struct PixelLightTests {
    private func filled() -> PixelCanvas {
        var canvas = PixelCanvas(width: 100, height: 96)
        canvas.rect(0, 0, 100, 96, .ink)
        return canvas
    }

    @Test func bayerThresholdsRepeatEveryFourPixels() {
        #expect(bayer(0, 0) == 0.5 / 16)
        #expect(bayer(1, 0) == 8.5 / 16)
        #expect(bayer(-1, -1) == bayer(3, 3))
    }

    @Test func lightMapsStepAlongThePalette() {
        #expect(LightMap.cool.step(.ink) == .wall)
        #expect(LightMap.warm.step(.log) == .cork)
        #expect(LightMap.rose.step(.robe) == .pink)
        #expect(LightMap.cool.step(.cream) == .cream)
    }

    @Test func lightOfNoStrengthChangesNothing() {
        var canvas = filled()
        canvas.light(x: 50, y: 30, rx: 10, ry: 10, .cool, 0)
        #expect(canvas == filled())
    }

    @Test func liftStopsAboveTheStrip() {
        var canvas = filled()
        canvas.lift(0, 76, .cool, 1)
        #expect(canvas == filled())
        canvas.lift(0, 75, .cool, 1)
        #expect(canvas[0, 75] == .wall)
    }
}
