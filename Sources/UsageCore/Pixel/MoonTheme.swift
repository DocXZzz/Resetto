import Foundation

struct MoonTheme: PixelTheme {
    let name = "Moon"
    let help = "The moon is the session quota left. The ring is the time until reset."

    private static let craters = [
        (-9, -7, 4), (-13, 3, 3), (-4, 10, 4), (5, -11, 3), (8, 5, 5), (-2, -1, 2),
        (13, -4, 2), (3, 15, 2), (-7, -14, 2), (1, 3, 1), (-15, -4, 1), (10, -9, 1),
    ]

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let used = pictureLevel(model)
        let left = 1 - Double(used) / 100
        drawSky(left: left, frame: f, on: &canvas)
        drawDisc(used: used, on: &canvas)
        drawRing(time: model.time, frame: f, on: &canvas)
        canvas.drawPlaceholder(model.placeholder, centerX: 50, centerY: 30, frame: f)
        drawValley(frame: f, on: &canvas)
        drawLake(left: left, frame: f, on: &canvas)
        drawRabbit(mood: model.mood, frame: f, on: &canvas)
    }

    private func drawSky(left: Double, frame f: Int, on canvas: inout PixelCanvas) {
        canvas.gradient(x: 0, y: 0, width: 100, height: 66, [.ink, .sky, .sky, .wall, .brick, .cloud])
        // Milky way.
        for y in 0..<60 {
            for x in 0..<100 {
                let slope = Double(x - 10) * 0.52 - Double(y - 4)
                let wide = sin(Double(x) / 6 + Double(y) / 5) * 0.25
                let fine = sin(Double(x) / 3.1 - Double(y) / 4) * 0.12
                let d = abs(slope) / 9 + wide + fine
                if d < 1 && band((1 - d) * 0.95) > bayer(x, y), let color = canvas[x, y] {
                    canvas.plot(x, y, LightMap.cool.step(color))
                }
            }
        }
        canvas.stars(count: 34, height: 54, bigEvery: 8, frame: f)
        canvas.shootingStar(period: 96, x: 60, y: 4, frame: f)
        canvas.light(x: 50, y: 30, rx: 46, ry: 42, .cool, 0.3 + 1.1 * left)
        // Clouds come before the disc, so they never cover the level.
        drawCloud(y: 15, speed: 0.15, start: 118, .cloud, .brick, frame: f, on: &canvas)
        drawCloud(y: 49, speed: 0.2, start: 44, .robe, .cloud, frame: f, on: &canvas)
    }

    private func drawCloud(
        y: Int, speed: Double, start: Double, _ top: PixelColor, _ bottom: PixelColor,
        frame f: Int, on canvas: inout PixelCanvas
    ) {
        let x = roundHalfUp(floorRemainder(Double(f) * speed + start, 150) - 35)
        for (a, b, r) in [(3, 1, 2), (8, -1, 3), (14, -2, 4), (20, 0, 3), (25, 1, 2)] {
            canvas.blob(x: x + a, y: y + b, rx: r + 2, ry: r, [top, top, bottom])
        }
        canvas.rect(Double(x - 1), Double(y + 2), 30, 1, bottom)
        for i in 2..<27 where floorMod(x + i, 2) != 0 { canvas.plot(x + i, y + 3, bottom) }
    }

    private func drawDisc(used: Int, on canvas: inout PixelCanvas) {
        let shift = moonOffset(used: used) * 19
        for y in -19...19 {
            for x in -19...19 where x * x + y * y <= 365 {
                let d = x * x + y * y
                let dx = Double(x) - shift
                let beyond = dx * dx + Double(y * y)
                let on = beyond > 365
                let b = bayer(50 + x, 30 + y)
                var color: PixelColor = on ? .cream : .shadow
                if on {
                    if band(Double(-x - y - 2) / 24) > b { color = .white }
                    let limb = Double(d - 190) / 260 + Double(x + y) / 60
                    if band(limb) > b && x + y > 0 { color = .gold }
                    if used > 0 && 1 - (beyond - 365) / 110 > b { color = .gold }
                } else {
                    color = d > 335 ? .dim : band(Double(x + y + 4) / 44) > b ? .sky : .shadow
                }
                for (a, c, r) in Self.craters {
                    let e = (x - a) * (x - a) + (y - c) * (y - c)
                    let side = x - a + y - c
                    if e <= r * r {
                        let shaded = Double(side) < Double(-r) * 0.5
                        color = on ? (shaded ? .corkTop : .gold) : (shaded ? .ink : .sky)
                    } else if e <= (r + 1) * (r + 1) && Double(side) > Double(r) * 0.8 {
                        color = on ? .white : .dim
                    }
                }
                canvas.plot(50 + x, 30 + y, color)
            }
        }
    }

    private func drawRing(time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        let lit = Int(((time ?? 0) * 40).rounded(.up)) - 1
        for i in 0..<40 {
            let angle = Double(i) / 40 * 2 * Double.pi
            let x = roundHalfUp(49.5 - 25 * sin(angle)), y = roundHalfUp(29.5 - 25 * cos(angle))
            let on = i < lit || (i == lit && floorMod(f, 8) < 5)
            canvas.rect(Double(x), Double(y), 2, 2, on ? .gold : .dim)
            canvas.plot(x, y, on ? .white : .liquid)
            if on { canvas.plot(x + 1, y + 1, .corkTop) }
            if on && floorMod(f - i, 40) == 0 {
                canvas.rect(Double(x - 1), Double(y), 4, 1, .white)
                canvas.rect(Double(x), Double(y - 1), 1, 4, .white)
            }
        }
    }

    /// Mountains, forest and village.
    private func drawValley(frame f: Int, on canvas: inout PixelCanvas) {
        for x in 0..<100 {
            let ridge = 7 * abs(sin(Double(x) / 15 + 0.9))
            let a = roundHalfUp(57 - ridge - 1.5 * sin(Double(x) / 3.3))
            let swell = 2 * sin(Double(x) / 12 + 1)
            let h = roundHalfUp(62 - swell - sin(Double(x) / 4))
            canvas.rect(Double(x), Double(a), 1, 76 - a, .brick)
            canvas.plot(x, a, .robe)
            if bayer(x, a + 1) < 0.5 { canvas.plot(x, a + 1, .cloud) }
            canvas.rect(Double(x), Double(h), 1, 76 - h, .wall)
            canvas.plot(x, h, .cloud)
        }
        for (x, base, h) in [(47, 71, 12), (52, 70, 15), (58, 71, 10), (62, 71, 7), (96, 71, 16), (92, 71, 10)] {
            for i in 0..<h {
                let spread = Double(i % 4 + 1) + Double(i) * 0.35
                let w = roundHalfUp(spread * 0.8)
                canvas.rect(Double(x - w), Double(base - h + i), w * 2 + 1, 1, .ink)
                if i % 4 > 1 { canvas.plot(x - w, base - h + i, .cloud) }
            }
        }
        canvas.light(x: 78, y: 67, rx: 20, ry: 11, .warm, 1.1)
        for (x, w, y) in [(66, 13, 61), (81, 10, 63)] {
            for i in 0..<5 {
                canvas.rect(Double(x - 2 + i), Double(y - i), w + 4 - 2 * i, 1, i == 4 ? .robe : .cloud)
                canvas.plot(x - 2 + i, y - i, .liquidTop)
            }
            for i in stride(from: 0, to: w, by: 3) { canvas.rect(Double(x + i), Double(y - 1), 2, 1, .brick) }
            canvas.rect(Double(x), Double(y + 1), w, 70 - y, .dark)
            canvas.rect(Double(x), Double(y + 1), 1, 70 - y, .floor)
        }
        canvas.rect(75, 54, 2, 5, .floor)
        canvas.rect(75, 54, 2, 1, .liquidTop)
        for i in 0..<4 {
            let p = floorRemainder(Double(f) * 0.3 + Double(i * 5), 20)
            let x = 75 + sin(p / 3) * 2 + p / 4
            canvas.rect(x, 53 - p, p > 8 ? 1 : 2, 1, p > 12 ? .cloud : .robe)
        }
        let flickering: PixelColor = floorMod(f, 50) < 3 ? .cork : .gold
        for (x, y, color) in [(68, 64, PixelColor.gold), (74, 64, flickering), (83, 66, flickering), (87, 66, .gold)] {
            canvas.rect(Double(x), Double(y), 3, 3, color)
            canvas.rect(Double(x + 1), Double(y), 1, 3, .cork)
            canvas.plot(x, y, .white)
        }
        canvas.rect(71, 66, 2, 5, .log)
    }

    /// The lake with the moon in it, the near bank and the fireflies.
    private func drawLake(left: Double, frame f: Int, on canvas: inout PixelCanvas) {
        let ff = Double(f)
        canvas.gradient(x: 36, y: 71, width: 64, height: 5, [.sky, .ink])
        canvas.mirror(rows: 71..<76, columns: 36..<100, squeeze: 2.6, opacity: 0.62, frame: f)
        canvas.rect(36, 70, 64, 1, .cloud)
        let widths = [5.0, 2, 6, 3, 4]
        for y in 71..<76 {
            let w = roundHalfUp(widths[y - 71] * left.squareRoot())
            let s = roundHalfUp(sin(Double(y * 2) + ff * 0.3) * 1.5)
            if left > 0.03 { canvas.rect(Double(56 - w + s), Double(y), w * 2, 1, y % 2 != 0 ? .cream : .gold) }
        }
        for x in 0..<44 {
            let y = x < 34 ? 66 : min(72, 66 + roundHalfUp(Double(x - 34) / 1.6))
            canvas.rect(Double(x), Double(y), 1, 76 - y, .ink)
            canvas.plot(x, y, left > 0.3 ? .liquidTop : .robe)
            canvas.plot(x, y + 1, .cloud)
            if x % 5 == 1 { canvas.plot(x, y - 1, .robe) }
            if x % 7 == 3 { canvas.rect(Double(x), Double(y + 3), 2, 1, .brick) }
        }
        canvas.sprite([".p.", "pyp", ".p.", ".e.", ".e."], x: 34, y: 61, scale: 1)
        canvas.sprite([".w.", "wyw", ".w.", ".e."], x: 3, y: 62, scale: 1)
        canvas.sprite(["p.", "ye"], x: 30, y: 64, scale: 1)
        for i in 0..<5 where floorMod(f + i * 13, 40) < 18 {
            let x = Double(6 + i * 9) + sin(ff / 9 + Double(i)) * 3
            let y = Double(60 - i % 3 * 3) + cos(ff / 7 + Double(i * 2)) * 2
            canvas.rect(x, y, 1, 1, .gold)
        }
    }

    private func drawRabbit(mood: SceneMood, frame f: Int, on canvas: inout PixelCanvas) {
        let slot = floorMod(f, 40)
        let heights = mood == .drowsy ? [1, 2, 1] : [2, 5, 2]
        let hop = mood == .asleep ? 0 : slot < 2 ? heights[0] : slot < 5 ? heights[1] : slot < 7 ? heights[2] : 0
        let x = 19, ground = 65 - hop
        let shut = floorMod(f + 17, 36) < 2
        let fur: [PixelColor] = [.white, .white, .cream, .glass]

        canvas.blob(x: x + 8, y: ground - 3, rx: 2, ry: 2, [.white, .cream, .glass])
        canvas.blob(x: x + 1, y: ground - 6, rx: 7, ry: 6, fur)
        canvas.blob(x: x + 4, y: ground - 4, rx: 4, ry: 4, [.white, .cream, .cream, .glass])
        canvas.rect(Double(x - 5), Double(ground - 1), 5, 2, .white)
        canvas.rect(Double(x + 1), Double(ground - 1), 6, 2, .white)
        canvas.rect(Double(x - 5), Double(ground), 5, 1, .cream)
        canvas.rect(Double(x + 1), Double(ground), 6, 1, .glass)

        let head = ground - 15 + (mood == .asleep ? 2 : 0)
        // Ears: up when awake, one folded when drowsy, both back when asleep.
        if mood == .asleep {
            canvas.sprite(["..wwwwwww", ".wwppppwg", "..wffffg."], x: x + 3, y: head - 3, scale: 1)
            canvas.sprite(["wwwwww.", "wpppwwg", ".ffffg."], x: x + 4, y: head, scale: 1)
        } else {
            canvas.sprite(
                [".ww.", "wwwg", "wppg", "wppg", "wppg", "wppg", "wppg", "wwpg", "wwwg", ".wwg"],
                x: x - 5, y: head - 13, scale: 1)
            if mood == .drowsy {
                canvas.sprite([".wwwww..", "wwpppwg.", "wwg.wppg", ".wg..wpg", "......g."], x: x + 1, y: head - 8, scale: 1)
            } else {
                canvas.sprite(
                    [".ww.", "wwwg", "wppg", "wppg", "wppg", "wppg", "wppg", "wpwg", "wwwg", "wwg."],
                    x: x + 1, y: head - 13, scale: 1)
            }
        }
        canvas.blob(x: x - 1, y: head, rx: 7, ry: 5, fur)
        for eye in [x - 5, x + 1] {
            if mood == .asleep || shut {
                canvas.rect(Double(eye), Double(head + 1), 3, 1, .dark)
            } else if mood == .drowsy {
                canvas.rect(Double(eye), Double(head), 3, 1, .floorEdge)
                canvas.rect(Double(eye + 1), Double(head + 1), 2, 1, .dark)
            } else {
                canvas.rect(Double(eye + 1), Double(head - 1), 2, 3, .dark)
                canvas.plot(eye + 1, head - 1, .white)
            }
        }
        canvas.rect(Double(x - 2), Double(head + 2), 2, 1, .pink)
        canvas.plot(x - 2, head + 3, .floorEdge)
        canvas.rect(Double(x - 7), Double(head + 3), 2, 1, .pink)
        canvas.rect(Double(x + 4), Double(head + 3), 2, 1, .pink)

        if mood == .asleep { canvas.drawSleepZs(x: 27, y: 42, frame: f) }
    }

    func icon(used: Int?) -> IconBitmap {
        let shift = moonOffset(used: min(max(used ?? 100, 0), 100)) * 5
        return IconBitmap { x, y in
            let dx = x - 5, dy = y - 5
            let k = dx * dx + dy * dy
            let offsetX = Double(dx) - shift
            return k <= 27 && (k >= 18 || offsetX * offsetX + Double(dy * dy) > 27)
        }
    }
}
