import Foundation

struct DuckTheme: PixelTheme {
    let name = "Rubber duck"
    let help = "The water is the session quota left. The candle is the time until reset."

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let left = 1 - Double(pictureLevel(model)) / 100
        let mood = model.mood
        drawWall(on: &canvas)
        drawWindow(frame: f, on: &canvas)
        drawFloor(on: &canvas)
        if mood == .awake && left > 0.2 { drawRainbow(on: &canvas) }
        drawLight(left: left, time: model.time, frame: f, on: &canvas)
        drawShelf(on: &canvas)
        drawTubFeet(on: &canvas)
        drawTub(on: &canvas)

        let top = 66 - 34 * left
        drawWater(left: left, top: top, frame: f, on: &canvas)
        let duck = drawDuckAfloat(left: left, top: top, mood: mood, frame: f, on: &canvas)
        canvas.drawPlaceholder(model.placeholder, centerX: 50, centerY: 40, frame: f)
        drawTubRimAndTap(top: top, frame: f, on: &canvas)
        if mood < .asleep { drawBubblesAndSteam(left: left, top: top, frame: f, on: &canvas) }
        if mood == .asleep { canvas.drawSleepZs(x: duck.x + 19, y: duck.y - 15, frame: f) }
        drawCandle(time: model.time, frame: f, on: &canvas)
        canvas.mirror(rows: 71..<76, columns: 0..<100, squeeze: 3, opacity: 0.45, frame: f)
    }

    /// Glazed tiles.
    private func drawWall(on canvas: inout PixelCanvas) {
        for r in 0..<9 {
            for i in 0..<13 {
                let x = i * 8, y = r * 8 - 2
                canvas.rect(Double(x), Double(y), 8, 8, .ink)
                canvas.rect(Double(x), Double(y), 7, 7, (i * 5 + r * 3) % 11 == 0 ? .brick : .wall)
                canvas.rect(Double(x), Double(y), 7, 1, .brick)
                canvas.rect(Double(x), Double(y), 1, 7, .brick)
                canvas.rect(Double(x + 1), Double(y + 1), 2, 1, (i + r) % 3 != 0 ? .brick : .cloud)
            }
        }
        canvas.rect(0, 46, 100, 1, .cloud)
        canvas.rect(0, 47, 100, 3, .brick)
        for x in stride(from: 0, to: 100, by: 6) {
            canvas.sprite([".u.", "uwu", ".u."], x: x + 1, y: 47, scale: 1)
        }
        canvas.rect(0, 50, 100, 1, .ink)
    }

    private func drawWindow(frame f: Int, on canvas: inout PixelCanvas) {
        canvas.rect(3, 5, 20, 22, .log)
        canvas.rect(3, 5, 20, 1, .cork)
        canvas.gradient(x: 5, y: 7, width: 16, height: 18, [.ink, .sky, .shadow, .dim])
        for (x, y) in [(7, 9), (19, 10), (8, 18), (17, 20), (6, 14)] {
            canvas.plot(x, y, floorMod(f + x * 7, 30) < 4 ? .dim : .white)
        }
        for y in -3...3 {
            for x in -3...3 where x * x + y * y <= 10 && (x - 2) * (x - 2) + (y + 1) * (y + 1) > 7 {
                canvas.plot(15 + x, 13 + y, .cream)
            }
        }
        for x in 5..<21 {
            let h = roundHalfUp(2 + 2 * abs(sin(Double(x) / 3)))
            canvas.rect(Double(x), Double(25 - h), 1, h, .ink)
        }
        canvas.rect(12, 7, 2, 18, .log)
        canvas.rect(5, 16, 16, 1, .log)
        canvas.rect(2, 27, 22, 2, .cork)
        canvas.rect(2, 28, 22, 1, .log)
    }

    private func drawFloor(on canvas: inout PixelCanvas) {
        canvas.rect(0, 70, 100, 6, .wall)
        for i in 0..<13 {
            for j in 0..<2 where (i + j) % 2 != 0 {
                canvas.rect(Double(i * 8 + (j != 0 ? -2 : 0)), Double(70 + j * 3), 8, 3, .cloud)
            }
        }
        canvas.rect(0, 70, 100, 1, .robe)
    }

    /// In the steam.
    private func drawRainbow(on canvas: inout PixelCanvas) {
        let bands: [PixelColor] = [.robe, .liquidTop, .gold, .corkTop, .pink]
        for y in 0..<26 {
            for x in 20..<82 {
                let dx = Double(x - 50), dy = Double(y - 32) * 1.12
                let d = (dx * dx + dy * dy).squareRoot()
                let i = Int(((d - 25) / 1.6).rounded(.down))
                if i >= 0 && i < 5 && bayer(x, y) < 0.42 { canvas.plot(x, y, bands[i]) }
            }
        }
    }

    /// Moonlight from the window, the glow of the water and of the candle.
    private func drawLight(left: Double, time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        canvas.beam(x: 13, y: 14, angle: 2.45, length: 60, from: 7, to: 15, .cool, 1.15)
        canvas.light(x: 50, y: 50, rx: 46, ry: 34, .cool, 0.9 * left)
        if let q = time {
            let flicker = floorMod(f, 4) < 2 ? 0.12 : 0
            canvas.light(x: 92, y: Double(roundHalfUp(60 - 34 * q)), rx: 40, ry: 38, .warm, 1.7 + flicker)
        }
    }

    private func drawShelf(on canvas: inout PixelCanvas) {
        canvas.rect(1, 57, 14, 1, .cork)
        canvas.rect(1, 58, 14, 1, .log)
        canvas.rect(3, 50, 4, 7, .cloud)
        canvas.rect(3, 50, 1, 7, .robe)
        canvas.rect(4, 48, 2, 2, .white)
        canvas.rect(3, 53, 4, 2, .cream)
        canvas.rect(9, 52, 4, 5, .pink)
        canvas.rect(9, 52, 1, 5, .white)
        canvas.rect(10, 50, 2, 2, .cream)
    }

    private func drawTubFeet(on canvas: inout PixelCanvas) {
        for (x, d) in [(25, -1), (71, 1)] {
            let out = d > 0 ? 1 : 0
            canvas.rect(Double(x), 67, 5, 1, .gold)
            canvas.rect(Double(x + out), 68, 4, 1, .corkTop)
            canvas.rect(Double(x + d + out), 69, 4, 1, .cork)
        }
    }

    /// How far the glass wall bends in at this row.
    private func edge(_ y: Int) -> Int {
        y > 56 ? roundHalfUp(Double((y - 56) * (y - 56)) / 18) : 0
    }

    private func drawTub(on canvas: inout PixelCanvas) {
        for y in 28..<68 {
            let e = edge(y)
            canvas.rect(Double(19 + e), Double(y), 62 - 2 * e, 1, .liquidTop)
            canvas.rect(Double(20 + e), Double(y), 60 - 2 * e, 1, .glass)
            if y < 66 {
                let shade = Double(y - 28) / 60
                for x in (21 + e)..<(79 - e) { canvas.plot(x, y, shade > bayer(x, y) ? .sky : .ink) }
            }
        }
    }

    /// `front` draws only part of the water, so the duck shows through below the surface.
    private func water(
        _ x: Int, _ y: Int, left: Double, top: Double, front: Bool, frame f: Int, on canvas: inout PixelCanvas
    ) {
        let ff = Double(f)
        let surface = roundHalfUp(top) + (sin((Double(x) + ff * 1.2) / 4) > 0 ? 1 : 0)
        if left <= 0 || y < surface { return }
        let d = y - surface
        let b = bayer(x, y)
        let wobble = sin(Double(y) / 4 + ff / 11) * 1.8
        let across = sin(Double(x) / 3.4 + wobble)
        let slant = Double(y) / 2.6 - Double(x) / 9
        let caustic = across * sin(slant + ff / 14)
        var color: PixelColor
        if d == 0 {
            color = floorMod(x + (f - floorMod(f, 3)) / 3, 7) > 2 ? .glass : .white
        } else if d < 2 {
            color = .liquidTop
        } else if d < 6 {
            color = Double(d) / 6 > b ? .liquid : .liquidTop
        } else {
            color = Double(y - 48) / 22 > b ? .dim : .liquid
        }
        if d > 2 && caustic > 0.5 && (caustic - 0.4) * 1.7 > b { color = y > 58 ? .liquid : .liquidTop }
        if d > 2 && caustic > 0.9 { color = .glass }
        if !front || d < 2 || b > 0.45 { canvas.plot(x, y, color) }
    }

    private func drawWater(left: Double, top: Double, frame f: Int, on canvas: inout PixelCanvas) {
        for y in 30..<66 {
            let e = edge(y)
            for x in (21 + e)..<(79 - e) {
                water(x, y, left: left, top: top, front: false, frame: f, on: &canvas)
            }
        }
        if left > 0.15 {
            let height = 66 - top - 5
            for i in 0..<7 {
                let p = floorRemainder(Double(f) * 0.6 + Double(i * 9), height)
                let x = 26 + (i * 23) % 48 + roundHalfUp((p / 4).rounded(.down)) % 2
                let size = i % 3 != 0 ? 1 : 2
                canvas.rect(Double(x), 64 - p, size, size, .glass)
            }
        }
    }

    /// Returns where the duck is, for what is drawn around it later.
    private func drawDuckAfloat(
        left: Double, top: Double, mood: SceneMood, frame f: Int, on canvas: inout PixelCanvas
    ) -> (x: Int, y: Int) {
        let drift = mood != .awake ? 0 : roundHalfUp(5 * sin(Double(f) / 14))
        let bob = mood < .asleep && floorMod(f, 16) < 8 ? 1 : 0
        let x = 48 + drift, y = min(roundHalfUp(top) - 3 + bob, 59)
        drawDuck(x: x, y: y, mood: mood, shut: floorMod(f, 36) < 2, on: &canvas)
        if left > 0 {
            for row in (y + 1)...(y + 8) {
                for column in (x - 15)..<(x + 16) where row < 66 {
                    water(column, row, left: left, top: top, front: true, frame: f, on: &canvas)
                }
            }
        }
        if left > 0.1 {
            let foam = [
                (24, 0, 2), (28, -1, 3), (33, 0, 2), (76, 0, 2), (72, -1, 3), (67, 0, 2),
                (25, -3, 1), (74, -4, 1), (30, -4, 1),
            ]
            for (column, offset, r) in foam {
                canvas.blob(
                    x: column, y: roundHalfUp(top) + offset, rx: r, ry: r,
                    [.white, .white, .cream, .glass, .pink])
            }
        }
        return (x, y)
    }

    private func drawDuck(x: Int, y: Int, mood: SceneMood, shut: Bool, on canvas: inout PixelCanvas) {
        canvas.sprite(
            ["oy.....", "yyo....", "yyyo...", ".yyyo..", "..yyyy.", "...yyyy"], x: x - 17, y: y - 8, scale: 1)
        canvas.blob(x: x, y: y, rx: 14, ry: 8, [.cream, .gold, .gold, .corkTop, .cork]) { _, dy in dy < 7 }
        canvas.blob(x: x + 8, y: y - 11, rx: 7, ry: 7, [.cream, .gold, .gold, .gold, .corkTop])
        canvas.rect(Double(x + 4), Double(y - 5), 8, 1, .corkTop)
        canvas.rect(Double(x + 5), Double(y - 4), 6, 1, .gold)
        // Tuft, wing, cheek.
        canvas.sprite([".y.", "y..", "yy."], x: x + 7, y: y - 20, scale: 1)
        canvas.blob(x: x - 3, y: y - 1, rx: 7, ry: 4, [.cream, .gold, .corkTop, .corkTop]) { dx, dy in
            dy > -3 || dx < 4
        }
        canvas.sprite(["c......c", ".cc..cc.", "...cc..."], x: x - 7, y: y + 1, scale: 1)
        canvas.rect(Double(x + 3), Double(y - 3), 1, 3, .cork)
        canvas.rect(Double(x + 8), Double(y - 9), 3, 2, .pink)
        // Beak.
        canvas.sprite([".ooo..", "oooooo", "rrrrrr", ".rrr.."], x: x + 13, y: y - 12, scale: 1)
        canvas.rect(Double(x + 14), Double(y - 12), 2, 1, .gold)
        let eyeX = x + 10, eyeY = y - 14
        if mood == .asleep || shut {
            canvas.rect(Double(eyeX - 1), Double(eyeY + 2), 4, 1, .dark)
            canvas.plot(eyeX - 2, eyeY + 1, .dark)
        } else if mood == .drowsy {
            canvas.rect(Double(eyeX - 1), Double(eyeY), 4, 1, .cork)
            canvas.rect(Double(eyeX), Double(eyeY + 1), 2, 2, .dark)
        } else {
            canvas.rect(Double(eyeX), Double(eyeY), 2, 3, .dark)
            canvas.plot(eyeX, eyeY, .white)
        }
    }

    private func drawTubRimAndTap(top: Double, frame f: Int, on canvas: inout PixelCanvas) {
        canvas.rect(17, 26, 66, 1, .white)
        canvas.rect(17, 27, 66, 1, .glass)
        canvas.rect(18, 28, 64, 1, .liquidTop)
        canvas.rect(23, 32, 1, 14, .white)
        canvas.rect(23, 48, 1, 3, .white)
        canvas.rect(25, 32, 1, 6, .glass)
        canvas.rect(76, 34, 1, 8, .glass)

        canvas.rect(79, 17, 3, 9, .corkTop)
        canvas.rect(79, 17, 1, 9, .gold)
        canvas.rect(72, 16, 9, 2, .corkTop)
        canvas.rect(72, 16, 9, 1, .gold)
        canvas.rect(72, 18, 2, 2, .cork)
        canvas.rect(78, 14, 5, 1, .gold)
        canvas.rect(80, 15, 1, 1, .cork)
        let drip = floorMod(f, 20)
        if drip < 12 { canvas.rect(72, 20 + Double(drip) * (top - 20) / 12, 1, 2, .glass) }
    }

    /// Soap bubbles with a rainbow edge, thin steam.
    private func drawBubblesAndSteam(left: Double, top: Double, frame f: Int, on canvas: inout PixelCanvas) {
        let ff = Double(f)
        let columns = [30, 62, 38, 68, 53, 45]
        for i in 0..<6 {
            let p = floorRemainder(ff * 0.4 + Double(i * 11), 54)
            let x = columns[i] + roundHalfUp(sin(p / 5) * 3)
            let y = roundHalfUp(26 - p)
            if y > -6 {
                let bubble = i % 3 == 0
                    ? ["..gg..", ".g..p.", "gw...v", "g....v", ".u..v.", "..uu.."]
                    : i % 3 == 1 ? [".gp.", "gw.v", "u..v", ".uv."] : [".g.", "g.p", ".u."]
                canvas.sprite(bubble, x: x, y: y, scale: 1)
            }
        }
        if left > 0.3 {
            for i in 0..<3 {
                for j in 0..<14 {
                    let wave = sin(Double(j) / 3 + ff / 8 + Double(i * 2)) * 2.5
                    let x = Double(32 + i * 16) + wave
                    let y = top - 3 - Double(j)
                    let density = (1 - Double(j) / 14) * 0.8
                    if y < 26 && density > bayer(roundHalfUp(x), roundHalfUp(y)) { canvas.rect(x, y, 1, 1, .liquidTop) }
                }
            }
        }
    }

    private func drawCandle(time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        let h = roundHalfUp(3 + (time ?? 0) * 34)
        let y = 66 - h
        canvas.rect(86, 66, 13, 1, .gold)
        canvas.rect(87, 67, 11, 1, .corkTop)
        canvas.rect(89, 68, 7, 2, .cork)
        canvas.rect(98, 64, 1, 2, .corkTop)

        canvas.rect(89, Double(y), 7, h, .cream)
        canvas.rect(89, Double(y), 1, h, .white)
        for row in y..<(y + h) {
            for column in 92..<96 where Double(column - 91) / 5 > bayer(column, row) {
                canvas.plot(column, row, column > 94 ? .corkTop : .gold)
            }
        }
        canvas.rect(90, Double(y), 5, 1, .gold)
        if h > 8 {
            canvas.rect(88, Double(y + 1), 1, 4, .cream)
            canvas.rect(91, Double(y + 1), 1, 5, .white)
            canvas.rect(96, Double(y + 2), 1, 3, .gold)
        }
        canvas.rect(92, Double(y - 2), 1, 2, .dark)
        if time != nil {
            let flame = floorMod(f, 4) < 2
                ? ["...o.", "..r..", ".rr..", ".ryr.", ".rwr.", "..y.."]
                : [".o...", "..r..", "..rr.", ".ryr.", ".rwr.", "..y.."]
            canvas.sprite(flame, x: 90, y: y - 7, scale: 1)
        }
    }

    func icon(used: Int?) -> IconBitmap {
        let r = 1 - Double(min(max(used ?? 100, 0), 100)) / 100
        let shape = [
            ".....####..", "....######.", "....#######", "#...#######", "##..#####..", "##########.",
            "###########", "###########", ".#########.", "..#######..", "...........",
        ].map(Array.init)
        func inside(_ x: Int, _ y: Int) -> Bool {
            shape.indices.contains(y) && shape[y].indices.contains(x) && shape[y][x] == "#"
        }
        return IconBitmap { x, y in
            inside(x, y)
                && (!inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1)
                    || Double(y) >= 10 - 10 * r)
        }
    }
}
