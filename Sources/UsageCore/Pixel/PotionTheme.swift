import Foundation

struct PotionTheme: PixelTheme {
    let name = "MP potion"
    let help = "The potion is the session quota left. The campfire is the time until reset."

    private static let wizard = [
        "..........vv.....", ".........vvve....", "........vvvee....", ".......vvvve.....",
        "......vvyvve.....", "......vyyyve.....", ".....vvvyvvee....", ".....vvvvvvee....",
        "....yyoyyoyyoo...", "..vvvvvvvvvvveee.", ".vvvvvvvvvvveeeee", "....ffffffffo....",
        "....fkkffkkfo....", "....fwkffwkfo....", "....fffppfffo....", "....wwwwwwwwg....",
        "...vwwwwwwwwge...", "..vvvwwwwwwgeee..", "..vvvwwwwwwgeee..", ".vvvvvwwwwgeeeee.",
        ".vvvvvvwwgveeeee.", ".ffvvvvvwveeeeff.", "...vvyyyyyyee....", "...vvvvvvveee....",
        "..vvvvvvvvveee...",
    ]

    private static let runes = [
        ["w.w", ".w.", "w.w"], ["www", "w..", ".ww"], [".w.", "www", ".w."],
        ["w..", "www", "..w"], ["ww.", ".w.", ".ww"], [".w.", "w.w", ".w."],
    ]

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let r = 1 - Double(pictureLevel(model)) / 100
        drawRoom(r: r, time: model.time, frame: f, on: &canvas)
        drawRunes(front: false, mood: model.mood, frame: f, on: &canvas)
        drawFlask(r: r, frame: f, on: &canvas)
        drawRunes(front: true, mood: model.mood, frame: f, on: &canvas)
        canvas.drawPlaceholder(model.placeholder, centerX: 50, centerY: 44, frame: f)
        drawWizard(mood: model.mood, frame: f, on: &canvas)
        drawFire(time: model.time, frame: f, on: &canvas)
    }

    private func drawRoom(r: Double, time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        for j in 0..<8 {
            for i in -1..<7 {
                let x = i * 17 + j % 2 * 8, y = j * 9 - 2
                canvas.rect(Double(x), Double(y), 16, 8, .wall)
                canvas.rect(Double(x), Double(y + 8), 17, 1, .ink)
                canvas.rect(Double(x + 16), Double(y), 1, 9, .ink)
                canvas.rect(Double(x + 1), Double(y), 13, 1, .brick)
                if (i * 3 + j * 5) % 4 == 0 {
                    for a in 3..<13 {
                        for b in 3..<6 where bayer(x + a, y + b) < 0.3 { canvas.plot(x + a, y + b, .brick) }
                    }
                }
                if (i + j * 2) % 5 == 0 { canvas.rect(Double(x + 5), Double(y + 5), 4, 1, .ink) }
            }
        }
        for y in 0..<22 {
            let shade = band(0.9 - Double(y) / 16)
            for x in 0..<100 where shade > bayer(x, y) { canvas.plot(x, y, .ink) }
        }

        drawShelves(on: &canvas)
        canvas.rect(0, 70, 100, 6, .dark)
        for x in stride(from: 5, to: 100, by: 16) { canvas.rect(Double(x), 71, 1, 5, .ink) }
        canvas.rect(0, 70, 100, 1, .floor)

        // The potion and the fire light the room.
        canvas.light(x: 50, y: 44, rx: 48, ry: 44, .cool, 0.35 + 1.5 * r)
        if let q = time {
            let grow = roundHalfUp(q * 6)
            let flicker = floorMod(f, 4) < 2 ? 0.08 : 0
            canvas.light(x: 86, y: 64, rx: 25 + grow, ry: 24 + grow, .warm, 1.3 + q * 1.1 + flicker)
        }
        canvas.mirror(rows: 71..<76, columns: 0..<100, squeeze: 4, opacity: 0.35, frame: f)
        let shimmer = (f - floorMod(f, 4)) / 4
        for x in 30..<71 {
            let glow = (1 - Double(abs(x - 50)) / 21) * r * 1.1
            for y in 71..<75 where r > 0 && glow > bayer(x + shimmer, y) {
                canvas.plot(x, y, y < 73 ? .liquid : .dim)
            }
        }
        canvas.rect(36, 68, 28, 2, .cork)
        canvas.rect(36, 68, 28, 1, .corkTop)
        canvas.rect(36, 69, 28, 1, .log)
        canvas.rect(38, 70, 3, 2, .log)
        canvas.rect(59, 70, 3, 2, .log)
    }

    private func drawShelves(on canvas: inout PixelCanvas) {
        for x in [2.0, 75] {
            canvas.rect(x, 25, 23, 1, .cork)
            canvas.rect(x, 26, 23, 2, .log)
            canvas.rect(x + 2, 28, 2, 2, .log)
            canvas.rect(x + 19, 28, 2, 2, .log)
        }
        let books: [(Int, Int, PixelColor, PixelColor)] = [
            (3, 11, .flame, .corkTop), (6, 9, .dim, .liquidTop), (9, 12, .cloud, .gold),
            (13, 10, .log, .corkTop), (16, 8, .robe, .white),
        ]
        for (x, h, body, edge) in books {
            canvas.rect(Double(x), Double(25 - h), 3, h, body)
            canvas.rect(Double(x), Double(25 - h), 1, h, edge)
            canvas.rect(Double(x + 1), Double(27 - h), 2, 1, .gold)
        }
        canvas.sprite([".yy", "yo.", "oo."], x: 20, y: 22, scale: 1)
        let jars: [(Int, PixelColor, PixelColor)] = [(77, .pink, .white), (84, .corkTop, .gold), (91, .liquidTop, .white)]
        for (x, fill, shine) in jars {
            canvas.rect(Double(x + 1), 16, 3, 1, .cork)
            canvas.rect(Double(x + 1), 17, 3, 1, .glass)
            canvas.rect(Double(x), 18, 5, 7, .glass)
            canvas.rect(Double(x + 1), 18, 3, 2, .ink)
            canvas.rect(Double(x + 1), 20, 3, 4, fill)
            canvas.rect(Double(x + 1), 20, 1, 2, shine)
        }
    }

    /// Runes circle the flask while the wizard is up; the far half is drawn first.
    private func drawRunes(front: Bool, mood: SceneMood, frame f: Int, on canvas: inout PixelCanvas) {
        let count = mood == .asleep ? 0 : mood == .drowsy ? 3 : 6
        for i in 0..<count {
            let a = Double(f) / 26 + Double(i) / Double(count) * 2 * Double.pi
            let s = sin(a)
            if (s > 0) != front { continue }
            let x = 50 + 29 * cos(a), y = 41 + 7 * s
            let glyph = Self.runes[i].map { $0.replacingOccurrences(of: "w", with: front ? "g" : "v") }
            canvas.sprite(glyph, x: roundHalfUp(x) - 1, y: roundHalfUp(y) - 1, scale: 1)
            if front { canvas.rect(x + 3 * s, y, 1, 1, .liquidTop) }
        }
    }

    /// A deep, starry liquid.
    private func drawFlask(r: Double, frame f: Int, on canvas: inout PixelCanvas) {
        let ff = Double(f)
        let top = 65 - 42 * r
        for y in -24...24 {
            for x in -24...24 {
                let d = x * x + y * y
                if d > 580 { continue }
                let row = 44 + y, column = 50 + x
                var color: PixelColor = d > 530 ? (x + y < -8 ? .white : x + y > 14 ? .liquidTop : .glass) : .glass
                if d <= 484 {
                    let surface = top + (sin((Double(x) + ff * 1.2) / 3) > 0 ? 1 : 0)
                    if r > 0 && Double(row) >= surface {
                        color = liquid(x: x, y: y, depth: Double(row) - surface, frame: f)
                    } else {
                        let glint = x + y > 8 ? 0.35 : x + y < -16 ? 0.12 : 0
                        color = d > 400 && glint > bayer(column, row) ? .shadow : .ink
                    }
                }
                canvas.plot(column, row, color)
            }
        }

        drawNeck(on: &canvas)
        drawBubbles(r: r, top: top, frame: f, on: &canvas)
        for (x, y, h) in [(31, 36, 8), (32, 33, 3), (33, 31, 2), (34, 30, 1), (31, 46, 2)] {
            canvas.rect(Double(x), Double(y), 1, h, .white)
        }
        canvas.rect(33, 37, 1, 5, .glass)
        for i in 0..<6 { canvas.plot(67 - i, 56 + i, .glass) }
    }

    /// One pixel of liquid, `depth` below the surface.
    private func liquid(x: Int, y: Int, depth e: Double, frame f: Int) -> PixelColor {
        let row = 44 + y
        let b = bayer(50 + x, row)
        let slant = (Double(x) * 0.8 + Double(y) * 1.5) / 6
        let wobble = sin(Double(y - x) / 8 + Double(f) / 10) * 2.2
        let swirl = sin(slant + wobble)
        let rim = x * x + y * y > 400 ? 0.25 : 0
        var color: PixelColor =
            e < 1 ? .white
            : e < 2 ? .glass
            : e < 5 ? (e / 5 > b ? .liquid : .liquidTop)
            : band(Double(row - 36) / 40 + rim) > b ? .dim : .liquid
        if e > 4 {
            if band((swirl - 0.35) * 1.1) > b { color = .liquidTop }
            if band((-swirl - 0.45) * 1.1) > b { color = .robe }
            if (x * 13 + y * 29 + 900) % 97 == 0 { color = floorMod(f + x * 3 + y, 20) < 5 ? .liquidTop : .white }
        }
        return color
    }

    private func drawNeck(on canvas: inout PixelCanvas) {
        canvas.rect(43, 9, 14, 14, .glass)
        canvas.rect(43, 9, 1, 14, .white)
        canvas.rect(56, 9, 1, 14, .liquidTop)
        canvas.rect(45, 9, 10, 15, .ink)
        canvas.rect(46, 11, 1, 9, .glass)
        canvas.rect(53, 12, 1, 6, .shadow)
        canvas.rect(41, 7, 18, 3, .glass)
        canvas.rect(41, 7, 18, 1, .white)
        canvas.rect(41, 9, 18, 1, .liquidTop)
        canvas.rect(45, 1, 10, 6, .cork)
        canvas.rect(45, 1, 10, 2, .corkTop)
        canvas.rect(46, 1, 6, 1, .gold)
        canvas.rect(54, 2, 1, 5, .log)
        for (x, y) in [(47, 4), (50, 5), (52, 3), (48, 6)] { canvas.plot(x, y, .log) }
        canvas.rect(43, 14, 14, 1, .cork)
        canvas.rect(56, 15, 1, 3, .cork)
        canvas.sprite([".yy.", "yffy", "yffy", "yooy"], x: 55, y: 18, scale: 1)
    }

    private func drawBubbles(r: Double, top: Double, frame f: Int, on canvas: inout PixelCanvas) {
        let span = 42 * r - 5
        if span > 3 {
            for i in 0..<9 {
                let b = floorRemainder(Double(f) * 0.8 + Double(i * 11), span)
                let x = 40 + (i * 7) % 21 + roundHalfUp((b / 3).rounded(.down)) % 2
                let y = 61 - b
                if i % 3 == 0 {
                    canvas.sprite([".g.", "g.w", ".g."], x: x, y: roundHalfUp(y - 1), scale: 1)
                } else {
                    let size = i % 2 == 1 ? 1 : 2
                    canvas.rect(Double(x), y, size, size, .glass)
                }
            }
        }
        if r > 0.1 {
            for (i, spot) in [(38, 54), (58, 50), (47, 58), (63, 46), (52, 38)].enumerated() {
                let phase = floorMod(f + i * 9, 28)
                if Double(spot.1) > top + 4 && phase < 6 {
                    let sparkle = phase < 2
                        ? [".g.", "gwg", ".g."]
                        : ["..w..", "..g..", "wgwgw", "..g..", "..w.."]
                    canvas.sprite(sparkle, x: spot.0 - 1, y: spot.1 - 1, scale: 1)
                }
            }
        }
    }

    /// An awake wizard feeds sparks from the staff to the flask.
    private func drawWizard(mood: SceneMood, frame f: Int, on canvas: inout PixelCanvas) {
        var wizard = Self.wizard
        let bob = mood < .asleep && floorMod(f, 12) < 6 ? 1 : 0
        let y = 44 + bob
        if mood == .asleep || floorMod(f, 36) < 2 {
            wizard[12] = "....ffffffffo...."
            wizard[13] = "....fkkffkkfo...."
        } else if mood == .drowsy {
            wizard[12] = "....fooffoofo...."
            wizard[13] = "....fkkffkkfo...."
        }
        canvas.rect(3, 68, 12, 1, .cloud)
        canvas.rect(5, 69, 3, 1, .dark)
        canvas.rect(11, 69, 3, 1, .dark)
        canvas.sprite(wizard, x: 1, y: y, scale: 1)
        canvas.rect(19, 48, 1, 22, .log)
        canvas.rect(20, 48, 1, 22, .cork)
        if mood < .asleep { canvas.light(x: 19.5, y: 44, rx: 9, ry: 9, .cool, 1.6) }
        let orb = mood == .asleep ? [".mm.", "mddm", "mdmm", ".mm."] : [".uu.", "uwgl", "ugll", ".ll."]
        canvas.sprite(orb, x: 18, y: 43, scale: 1)
        canvas.rect(17, 47, 1, 2, .cork)
        canvas.rect(22, 47, 1, 2, .cork)
        canvas.rect(18, 48, 4, 1, .log)
        canvas.rect(18, Double(y + 21), 3, 2, .cream)

        if mood == .awake {
            let colors: [PixelColor] = [.white, .glass, .liquidTop, .pink, .gold]
            for i in 0..<7 {
                let t = floorRemainder(Double(f) / 22 + Double(i) / 7, 1)
                let x = 21 + 27 * t
                let arc = 34 * sin(t * Double.pi * 0.62)
                let height = 42 - arc + sin(t * 9 + Double(i)) * 1.5
                canvas.rect(x, height, 1, 1, colors[i % 5])
                if i % 3 == 0 { canvas.rect(x - 1, height + 1, 1, 1, .dim) }
            }
        }
        if mood == .asleep { canvas.drawSleepZs(x: 15, y: 40, frame: f) }
    }

    private func drawFire(time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        if let q = time {
            let height = roundHalfUp(4 + q * 17) + (floorMod(f, 4) < 2 ? 1 : 0)
            let layers: [(PixelColor, Double, Double)] = [
                (.flame, 6, 1), (.corkTop, 4.4, 0.78), (.gold, 3, 0.55), (.white, 1.5, 0.28),
            ]
            for (color, a, b) in layers {
                let n = roundHalfUp(Double(height) * b)
                for i in 0..<max(n, 0) {
                    let t = Double(i) / Double(n)
                    let taper = t < 0.2 ? 0.8 + t : 1
                    let w = a * (1 - t).squareRoot() * taper
                    let sway = sin(Double(i) / 2.2 + Double(f) * 0.9) * t * 2
                    canvas.rect(86 - w + sway, Double(67 - i), max(1, roundHalfUp(w * 2)), 1, color)
                }
            }
            if q > 0.1 {
                for i in 0..<6 {
                    let p = floorRemainder(Double(f) * 0.9 + Double(i * 6), 34)
                    let x = Double(83 + (i * 3) % 8) + sin(p / 3 + Double(i)) * 3
                    canvas.rect(x, 60 - p, 1, 1, p < 12 ? .gold : p < 24 ? .corkTop : .flame)
                }
            }
        }
        canvas.sprite(
            [".hh........hh.", "hcch......hcch", ".hcchh..hhcch.", "...hccchccch..", "..hhcchhcchh..", ".hcch....hcch."],
            x: 79, y: 65, scale: 1)
        for (x, color) in [(76.0, PixelColor.floorEdge), (80, .floor), (89, .floorEdge), (93, .floor)] {
            canvas.rect(x, 70, 4, 2, color)
            canvas.rect(x, 70, 3, 1, .floorEdge)
        }
    }

    func icon(used: Int?) -> IconBitmap {
        let r = 1 - Double(min(max(used ?? 100, 0), 100)) / 100
        func inside(_ x: Int, _ y: Int) -> Bool {
            (y >= 0 && y <= 3 && abs(x - 5) <= 1) || (x - 5) * (x - 5) + (y - 7) * (y - 7) <= 13
        }
        return IconBitmap { x, y in
            inside(x, y)
                && (!inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1)
                    || Double(y) > 10 - 7 * r)
        }
    }
}
