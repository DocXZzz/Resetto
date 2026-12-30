import Foundation

/// One step brighter along the palette, so light never adds a color.
enum LightMap {
    case cool, warm, rose

    func step(_ color: PixelColor) -> PixelColor {
        switch self {
        case .cool: Self.coolSteps[color] ?? color
        case .warm: Self.warmSteps[color] ?? color
        case .rose: Self.roseSteps[color] ?? color
        }
    }

    private static let coolSteps: [PixelColor: PixelColor] = [
        .ink: .wall, .wall: .brick, .brick: .cloud, .cloud: .robe, .robe: .liquidTop, .sky: .shadow,
        .shadow: .dim, .dim: .liquid, .dark: .floor, .floor: .floorEdge, .log: .cork,
    ]
    private static let warmSteps: [PixelColor: PixelColor] = [
        .ink: .wall, .wall: .brick, .brick: .log, .cloud: .cork, .robe: .pink, .log: .cork,
        .cork: .corkTop, .corkTop: .gold, .sky: .wall, .shadow: .brick, .dim: .cloud, .dark: .log,
        .floor: .log, .floorEdge: .cork,
    ]
    private static let roseSteps: [PixelColor: PixelColor] = [
        .ink: .wall, .wall: .brick, .brick: .cloud, .cloud: .robe, .robe: .pink, .sky: .wall,
        .shadow: .cloud, .dim: .robe,
    ]
}

private let bayerMatrix = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

/// Dither threshold of a pixel, from a 4×4 ordered matrix.
func bayer(_ x: Int, _ y: Int) -> Double {
    (Double(bayerMatrix[(y & 3) * 4 + (x & 3)]) + 0.5) / 16
}

/// Narrows a blend, so dithering shows only near the edge between two tones.
func band(_ value: Double) -> Double {
    (value - 0.5) * 3.2 + 0.5
}

extension PixelCanvas {
    /// Top to bottom through the colors, dithered between neighbours.
    mutating func gradient(x: Int, y: Int, width: Int, height: Int, _ colors: [PixelColor]) {
        for row in 0..<height {
            let t = Double(row) / Double(height - 1) * Double(colors.count - 1)
            let i = min(colors.count - 2, Int(t.rounded(.down)))
            let blend = band(t - Double(i))
            for column in 0..<width {
                let next = blend > bayer(x + column, y + row) ? 1 : 0
                plot(x + column, y + row, colors[i + next])
            }
        }
    }

    /// Brightens one scene pixel; a fraction of a step is dithered.
    mutating func lift(_ x: Int, _ y: Int, _ map: LightMap, _ strength: Double) {
        guard x >= 0, y >= 0, x < SceneLayout.width, y < SceneLayout.sceneHeight,
              var color = self[x, y]
        else { return }
        var left = strength
        while left > 0 && (left >= 1 || band(left) > bayer(x, y)) {
            color = map.step(color)
            left -= 1
        }
        plot(x, y, color)
    }

    /// A glow that fades from the middle of an ellipse.
    mutating func light(x: Double, y: Double, rx: Int, ry: Int, _ map: LightMap, _ strength: Double) {
        if strength <= 0 { return }
        let centerX = roundHalfUp(x), centerY = roundHalfUp(y)
        for dy in -ry...ry {
            for dx in -rx...rx {
                let a = Double(dx) / Double(rx), b = Double(dy) / Double(ry)
                let d = (a * a + b * b).squareRoot()
                if d < 1 { lift(centerX + dx, centerY + dy, map, strength * (1 - d)) }
            }
        }
    }

    /// A shaft of light; `angle` is clockwise from straight up, `from` and `to` are half widths.
    mutating func beam(
        x: Double, y: Double, angle: Double, length: Double, from: Double, to: Double,
        _ map: LightMap, _ strength: Double
    ) {
        let dx = sin(angle), dy = -cos(angle)
        for row in 0..<SceneLayout.sceneHeight {
            for column in 0..<SceneLayout.width {
                let px = Double(column) - x, py = Double(row) - y
                let t = px * dx + py * dy
                let d = abs(px * dy - py * dx)
                let w = from + (to - from) * t / length
                if t > 0 && t < length && d < w {
                    let across = d / w
                    let fade = strength * (1 - t / length)
                    lift(column, row, map, fade * (1 - across * across * 0.6))
                }
            }
        }
    }

    /// A rippling reflection, in `rows`, of what is above them.
    mutating func mirror(rows: Range<Int>, columns: Range<Int>, squeeze: Double, opacity: Double, frame: Int) {
        let drift = Double(frame) * 0.25
        for y in rows {
            for x in columns {
                let ripple = sin(Double(y) * 1.9 + drift)
                let sx = max(columns.lowerBound, min(columns.upperBound - 1, x + roundHalfUp(ripple)))
                let sy = rows.lowerBound - 2 - roundHalfUp(Double(y - rows.lowerBound) * squeeze)
                let depth = Double(y - rows.lowerBound) / Double(rows.count)
                if opacity * (1 - depth * 0.5) > bayer(x, y), let color = self[sx, sy] {
                    plot(x, y, color)
                }
            }
        }
    }

    /// Shaded ellipse: light from the upper left, dithered between the tones (light to dark).
    mutating func blob(
        x: Int, y: Int, rx: Int, ry: Int, _ tones: [PixelColor],
        where keep: (Int, Int) -> Bool = { _, _ in true }
    ) {
        for dy in -ry...ry {
            for dx in -rx...rx {
                let a = Double(dx) / (Double(rx) + 0.3), b = Double(dy) / (Double(ry) + 0.3)
                let d = a * a + b * b
                if d > 1 || !keep(dx, dy) { continue }
                let checker = floorMod(dx + dy, 2) != 0 ? 0.05 : -0.05
                let shade = 0.5 - 0.42 * a - 0.62 * b
                let level = shade + 0.25 * (1 - d) + checker
                let i = Int(((1 - level) * Double(tones.count)).rounded(.down))
                plot(x + dx, y + dy, tones[max(0, min(tones.count - 1, i))])
            }
        }
    }

    /// Twinkling stars; every `bigEvery`th one is a small cross.
    mutating func stars(count: Int, height: Int, bigEvery: Int, frame: Int) {
        for i in 0..<count {
            let x = (i * 37 + 6) % 100, y = (i * 17 + 3) % height
            let dimmed = floorMod(frame + i * 7, 30) < 4
            plot(x, y, dimmed ? .dim : i % 3 != 0 ? .liquidTop : .white)
            if i % bigEvery == 3 && !dimmed {
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { plot(x + dx, y + dy, .dim) }
            }
        }
    }

    /// Crosses the sky once every `period` frames, leaving a fading tail.
    mutating func shootingStar(period: Int, x: Int, y: Int, frame: Int) {
        let p = floorMod(frame, period)
        guard p < 12 else { return }
        let tail: [PixelColor] = [
            .white, .white, .glass, .liquidTop, .liquidTop, .liquid, .liquid, .dim, .dim, .shadow,
        ]
        for i in (0...9).reversed() {
            let t = p * 3 - i
            if t > 0 { rect(Double(x + t), Double(y) + Double(t) * 0.45, 1, 1, tail[i]) }
        }
    }
}
