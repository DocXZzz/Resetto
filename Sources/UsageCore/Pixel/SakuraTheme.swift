import Foundation

struct SakuraTheme: PixelTheme {
    let name = "Sakura"
    let help = "The blossoms are the session quota left. The lanterns are the time until reset."

    /// Where each of the 100 blossoms sits: a golden angle spiral filling the crown.
    private static let spots: [(x: Int, y: Int)] = (0..<100).map { i in
        let a = Double(i) * 2.39996
        let r = ((Double(i) + 0.5) / 100).squareRoot()
        let x = 46 + 32 * r * cos(a)
        let y = 24 + 18 * r * sin(a) + 2 * cos(a * 3)
        return (roundHalfUp(x), roundHalfUp(y))
    }

    /// The order blossoms fall in: the highest rank goes first.
    private static let fallRank = [
        40, 55, 45, 54, 76, 68, 12, 93, 88, 83, 89, 22, 37, 53, 94, 73, 84, 49, 4, 24,
        95, 30, 85, 35, 65, 44, 80, 8, 74, 59, 9, 90, 25, 50, 14, 13, 28, 11, 86, 81,
        38, 34, 36, 1, 51, 29, 43, 31, 61, 21, 26, 6, 56, 66, 7, 15, 64, 72, 99, 16,
        52, 0, 46, 18, 69, 47, 98, 39, 60, 19, 96, 41, 87, 20, 23, 32, 33, 78, 5, 63,
        3, 79, 91, 58, 82, 2, 48, 70, 75, 10, 92, 17, 27, 62, 67, 97, 77, 57, 42, 71,
    ]

    /// The blossoms still on the tree, one per percent left, in drawing order.
    static func blossoms(used: Int) -> [Int] {
        (0..<100).filter { fallRank[$0] < 100 - used }.sorted { a, b in
            (a % 3 == 0 ? 0 : 1, spots[a].y, a) < (b % 3 == 0 ? 0 : 1, spots[b].y, b)
        }
    }

    private static let backBlossom = ["..v.v..", ".vpvpv.", ".vpvpvv", "..vpv..", ".vv.v.."]
    private static let flowers = [
        [".pp.pp.", ".pwpwp.", "ppwywpp", ".pwowp.", "..pwpp.", "..pp..."],
        ["..ww...", ".wwfww.", "wwpypww", ".wfpfw.", ".ww.ww."],
        [".pp.pp.", "ppwpwpp", ".pwyp..", "ppwpwp.", ".pp.pp."],
    ]

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let used = pictureLevel(model)
        drawSky(frame: f, on: &canvas)
        drawLand(on: &canvas)
        drawGlow(used: used, time: model.time, on: &canvas)
        drawPond(on: &canvas)
        drawTree(on: &canvas)
        drawBlossoms(used: used, frame: f, on: &canvas)
        if model.placeholder == nil { drawFallenPetals(used: used, frame: f, on: &canvas) }
        canvas.drawPlaceholder(model.placeholder, centerX: 46, centerY: 24, frame: f)
        if used < 100 { drawGust(frame: f, on: &canvas) }
        drawLanterns(time: model.time, frame: f, on: &canvas)
        canvas.mirror(rows: 70..<76, columns: 0..<100, squeeze: 5, opacity: 0.4, frame: f)
        drawCat(x: 13, mood: model.mood, frame: f, on: &canvas)
    }

    private func drawSky(frame f: Int, on canvas: inout PixelCanvas) {
        canvas.gradient(
            x: 0, y: 0, width: 100, height: 68,
            [.ink, .sky, .wall, .brick, .cloud, .robe, .pink, .pink])
        canvas.stars(count: 20, height: 30, bigEvery: 7, frame: f)
        canvas.shootingStar(period: 120, x: 8, y: 3, frame: f)
        // Long thin clouds lit from below.
        for (x, y, w) in [(4, 41, 24), (60, 37, 30), (30, 46, 22), (78, 45, 20)] {
            let a = roundHalfUp(floorRemainder(Double(x) + Double(f) * 0.05, 130) - 15)
            canvas.rect(Double(a), Double(y), w, 1, .robe)
            canvas.rect(Double(a + 3), Double(y + 1), w - 5, 1, .pink)
            canvas.rect(Double(a + 5), Double(y - 1), w - 12, 1, .cloud)
        }
    }

    /// Snow-capped mountain, hills and pagoda.
    private func drawLand(on canvas: inout PixelCanvas) {
        for y in 33..<60 {
            let drop = y - 33
            let w = 3 + Double(drop) * 1.25 + Double(drop * drop) * 0.022
            for x in roundHalfUp(70 - w)...Int((70 + w).rounded(.down)) {
                let jag = 2.6 * Double(abs(floorMod(x, 6) - 3)) * 0.7
                let snow = Double(y) < 39 + jag + (x > 70 ? 1 : 0)
                let color: PixelColor
                if snow {
                    color = Double(x) > 71 + Double(drop) * 0.2 ? .glass : .white
                } else {
                    color = Double(x - 70) / w * 0.5 + 0.4 > bayer(x, y) ? .brick : .cloud
                }
                canvas.plot(x, y, color)
            }
        }
        for x in 0..<100 {
            let tall = 4 * sin(Double(x) / 13 + 2)
            let b = roundHalfUp(57 - tall - sin(Double(x) / 4))
            let low = 2 * sin(Double(x) / 9)
            let c = roundHalfUp(62 - low - sin(Double(x) / 3))
            canvas.rect(Double(x), Double(b), 1, 70 - b, .brick)
            canvas.plot(x, b, .robe)
            if bayer(x, b + 1) < 0.4 { canvas.plot(x, b + 1, .cloud) }
            canvas.rect(Double(x), Double(c), 1, 70 - c, .wall)
            canvas.plot(x, c, .cloud)
        }
        canvas.sprite(
            [
                ".....i.....", "....iii....", "..iiiiiii..", "....iyi....", ".iiiiiiiii.", "...iyiyi...",
                "iiiiiiiiiii", "..iiyiyii..", "..iiiiiii..", "..iyiiiyi..",
            ], x: 70, y: 51, scale: 1)
    }

    /// The crown glows with the blossoms, the post with the lanterns.
    private func drawGlow(used: Int, time: Double?, on canvas: inout PixelCanvas) {
        let lit = (time ?? 0) * 10
        canvas.light(x: 45, y: 26, rx: 44, ry: 36, .rose, 0.9 * Double(100 - used) / 100)
        if lit > 0 {
            canvas.light(x: 92, y: 66 - lit * 3, rx: 20, ry: roundHalfUp(10 + lit * 3.4), .rose, 1.7)
        }
    }

    private func drawPond(on canvas: inout PixelCanvas) {
        canvas.gradient(x: 0, y: 67, width: 100, height: 9, [.wall, .ink])
        canvas.rect(0, 67, 100, 1, .robe)
        for i in 0..<34 {
            let x = (i * 31 + 3) % 100
            canvas.rect(Double(x), Double(66 - i % 2), 1, 1 + i % 2, i % 3 != 0 ? .cloud : .robe)
        }
    }

    private func drawTree(on canvas: inout PixelCanvas) {
        let branches: [([Double], Double, Double)] = [
            ([46, 46, 34, 34, 20, 27], 5, 1), ([47, 46, 60, 36, 75, 25], 5, 1),
            ([46, 44, 44, 30, 49, 9], 4, 1), ([34, 36, 28, 26, 30, 12], 3, 1),
            ([59, 37, 62, 24, 62, 11], 3, 1), ([27, 31, 20, 32, 15, 33], 2, 1),
            ([66, 31, 74, 32, 78, 32], 2, 1), ([46, 30, 40, 20, 39, 14], 2, 1),
        ]
        for (curve, from, to) in branches { drawBranch(curve, from: from, to: to, on: &canvas) }
        for y in 42..<68 {
            let t = Double(y - 42) / 25
            let waist = 2 * sin(t * Double.pi)
            let root = y > 62 ? Double(y - 62) * 1.6 : 0
            let w = roundHalfUp(7 - waist + root)
            let lean = 1.6 * sin(Double(y) / 6)
            let x = roundHalfUp(46.5 + lean - Double(w) / 2)
            canvas.rect(Double(x), Double(y), w, 1, .log)
            canvas.rect(Double(x + 1), Double(y), 2, 1, .cork)
            canvas.plot(x, y, .dark)
            canvas.plot(x + w - 1, y, .corkTop)
            if floorMod(y * 7, 5) < 2 { canvas.plot(x + 3 + y % 2, y, .dark) }
        }
        canvas.sprite([".kk.", "khhk", ".kk."], x: 45, y: 52, scale: 1)
    }

    /// A tapering quadratic curve: start, control and end point.
    private func drawBranch(_ p: [Double], from: Double, to: Double, on canvas: inout PixelCanvas) {
        for i in 0...60 {
            let t = Double(i) / 60, s = 1 - t
            let x = s * s * p[0] + 2 * s * t * p[2] + t * t * p[4]
            let y = s * s * p[1] + 2 * s * t * p[3] + t * t * p[5]
            let w = max(1, roundHalfUp(from + (to - from) * t))
            let left = x - Double(w) / 2
            canvas.rect(left, y, w, max(1, w - 1), .log)
            canvas.rect(left, y - (w > 2 ? 1 : 0), max(1, w - 2), 1, w > 1 ? .cork : .log)
        }
    }

    private func drawBlossoms(used: Int, frame f: Int, on canvas: inout PixelCanvas) {
        for i in Self.blossoms(used: used) {
            let spot = Self.spots[i]
            let sway = floorMod(f + spot.x, 26) < 7 ? 1 : 0
            let rows = i % 3 == 0 ? Self.backBlossom : Self.flowers[i % 5 % 3]
            canvas.sprite(rows, x: spot.x - 3 + sway, y: spot.y - 2, scale: 1)
        }
    }

    private func drawFallenPetals(used: Int, frame f: Int, on canvas: inout PixelCanvas) {
        let colors: [PixelColor] = [.pink, .white, .robe, .pink]
        for i in 0..<140 where Double(i) < Double(used) * 1.4 {
            let x = (i * 29 + 11) % 86
            let scatter = floorRemainder(sin(Double(i) * 12.9898) * 43758.5453, 1)
            let y = 68 + roundHalfUp((scatter * 7).rounded(.down))
            let drift = y > 70 ? roundHalfUp(sin(Double(f) / 12 + Double(i))) : 0
            canvas.rect(Double(x + drift), Double(y), i % 4 != 0 ? 1 : 2, 1, colors[i % 4])
        }
    }

    /// Petals ride a gust across the picture.
    private func drawGust(frame f: Int, on canvas: inout PixelCanvas) {
        for i in 0..<16 {
            let t = floorRemainder(Double(f) / 70 + Double(i) / 16, 1)
            let x = 20 + 88 * t + sin(Double(i * 3)) * 8
            let fall = Double(12 + (i * 7) % 22) + 44 * t * t
            let y = fall + sin(t * 12 + Double(i)) * 4
            if y < 75 {
                let flat = floorMod(f + i * 3, 8) < 4
                canvas.rect(x, y, flat ? 2 : 1, 1, i % 3 != 0 ? .pink : .white)
                if !flat { canvas.rect(x, y + 1, 1, 1, .pink) }
            }
        }
    }

    private func drawLanterns(time: Double?, frame f: Int, on canvas: inout PixelCanvas) {
        let lit = (time ?? 0) * 10
        canvas.rect(85, 2, 14, 1, .cork)
        canvas.rect(85, 3, 14, 1, .log)
        canvas.rect(92, 4, 1, 62, .log)
        canvas.rect(97, 3, 1, 64, .log)
        canvas.rect(98, 3, 1, 64, .dark)
        canvas.rect(96, 66, 4, 1, .log)
        let whole = roundHalfUp(lit.rounded(.down))
        for i in 0..<10 {
            let k = 9 - i
            let blinking = k == whole && lit > Double(whole) && floorMod(f, 8) < 5
            let rows = k < whole || blinking
                ? ["..ccc..", ".royor.", "royfyor", ".royor.", "..ccc.."]
                : ["..hhh..", ".beeeb.", "beeeeeb", ".bebeb.", "..hhh.."]
            canvas.sprite(rows, x: 89, y: 5 + i * 6, scale: 1)
        }
    }

    private func drawCat(x: Int, mood: SceneMood, frame f: Int, on canvas: inout PixelCanvas) {
        let ground = 67
        let fur: [PixelColor] = [.white, .white, .cream, .glass]
        let patch: [PixelColor] = [.gold, .corkTop, .corkTop]

        if mood == .asleep {
            // Curled up.
            canvas.blob(x: x + 4, y: ground - 5, rx: 12, ry: 5, fur)
            canvas.blob(x: x + 8, y: ground - 8, rx: 3, ry: 2, patch)
            canvas.blob(x: x + 13, y: ground - 5, rx: 2, ry: 2, patch)
            canvas.rect(Double(x - 7), Double(ground), 24, 1, .glass)
            for i in 0..<13 {
                let curl = i > 9 ? i - 9 : 0
                canvas.rect(Double(x + 3 + i), Double(ground - 1 - curl), 1, 2, i < 4 ? .corkTop : .white)
            }
            canvas.sprite(["p.......p", "wp.....ow", "www...oow"], x: x - 9, y: ground - 12, scale: 1)
            canvas.blob(x: x - 5, y: ground - 5, rx: 6, ry: 5, fur)
            canvas.blob(x: x - 2, y: ground - 9, rx: 2, ry: 1, [.gold, .corkTop])
            canvas.rect(Double(x - 9), Double(ground - 5), 3, 1, .dark)
            canvas.rect(Double(x - 3), Double(ground - 5), 3, 1, .dark)
            canvas.rect(Double(x - 6), Double(ground - 3), 2, 1, .pink)
            canvas.rect(Double(x - 12), Double(ground - 3), 2, 1, .floorEdge)
            canvas.drawSleepZs(x: x + 5, y: ground - 15, frame: f)
            return
        }

        // Tail, body, legs.
        let s = floorMod(f, 24) < 12 ? 0 : 1
        let tail = [
            (7, -1), (8, -1), (9, -2), (10, -3), (11, -4), (11, -5), (11 + s, -6), (11 + s, -7),
            (10 + 2 * s, -8), (10 + 2 * s, -9),
        ]
        for (dx, dy) in tail {
            canvas.rect(Double(x + dx), Double(ground + dy - 1), 2, 2, dy < -6 ? .corkTop : .white)
        }
        canvas.blob(x: x, y: ground - 7, rx: 7, ry: 7, fur)
        canvas.blob(x: x + 4, y: ground - 7, rx: 2, ry: 3, patch)
        canvas.rect(Double(x - 5), Double(ground - 1), 4, 1, .white)
        canvas.rect(Double(x + 1), Double(ground - 1), 4, 1, .white)
        canvas.rect(Double(x - 1), Double(ground - 4), 1, 4, .glass)
        canvas.plot(x - 4, ground - 1, .glass)
        canvas.plot(x + 2, ground - 1, .glass)

        let head = ground - 18
        canvas.sprite(
            ["w.........o", "ww.......oo", "wpw.....opo", "wppwwwwoopo"], x: x - 5, y: head - 8, scale: 1)
        canvas.blob(x: x, y: head, rx: 7, ry: 5, fur)
        canvas.sprite([".ooo", "oooo", "ooo.", "oo.."], x: x + 2, y: head - 5, scale: 1)
        let shut = floorMod(f + 17, 36) < 2
        for eye in [x - 4, x + 2] {
            if shut {
                canvas.rect(Double(eye), Double(head + 1), 3, 1, .dark)
            } else if mood == .drowsy {
                canvas.rect(Double(eye), Double(head), 3, 1, .floorEdge)
                canvas.plot(eye + 1, head + 1, .dark)
                canvas.plot(eye, head + 1, .dark)
            } else {
                canvas.rect(Double(eye), Double(head - 1), 2, 3, .dark)
                canvas.plot(eye, head - 1, .white)
            }
        }
        canvas.rect(Double(x - 1), Double(head + 2), 2, 1, .pink)
        canvas.plot(x - 2, head + 3, .floorEdge)
        canvas.plot(x + 1, head + 3, .floorEdge)
        canvas.plot(x - 6, head + 3, .pink)
        canvas.plot(x + 5, head + 3, .pink)
        for (dx, dy) in [(-9, 1), (-9, 3), (8, 1), (8, 3)] {
            canvas.rect(Double(x + dx), Double(head + dy), 2, 1, .floorEdge)
        }
        canvas.rect(Double(x - 4), Double(head + 5), 9, 1, .flame)
        canvas.rect(Double(x), Double(head + 6), 2, 2, .gold)
    }

    func icon(used: Int?) -> IconBitmap {
        let r = 1 - Double(min(max(used ?? 100, 0), 100)) / 100
        let shape = [
            "#.........#", "##.......##", "###.....###", "###########", "###########", "###########",
            "###########", "###########", ".#########.", "..#######..", "...........",
        ].map(Array.init)
        func inside(_ x: Int, _ y: Int) -> Bool {
            shape.indices.contains(y) && shape[y].indices.contains(x) && shape[y][x] == "#"
        }
        return IconBitmap { x, y in
            let full = Double(y) >= 10 - 10 * r
            let eye = (x == 3 || x == 7) && (y == 5 || y == 6)
            let edge = !inside(x - 1, y) || !inside(x + 1, y) || !inside(x, y - 1) || !inside(x, y + 1)
            return inside(x, y) && (eye ? !full : full || edge)
        }
    }
}
