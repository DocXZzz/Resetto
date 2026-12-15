import Foundation

struct PotionTheme: PixelTheme {
    let name = "MP potion"
    let help = "The potion is the session quota left. The campfire is the time until reset."

    private static let wizard = [
        ".....vv.....", "....vvvv....", "...vvvvvv...", "..vvyyyyvv..", "vvvvvvvvvvvv",
        "..ffffffff..", "..fkffffkf..", "..fkffffkf..", "..ffffffff..", "..vvvvvvvv..",
        ".vvvvvvvvvv.", ".fvvvvvvvvf.", "..vvvvvvvv..", "..kk....kk..",
    ]

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let ff = Double(f)
        let r = 1 - Double(pictureLevel(model)) / 100
        let mood = model.mood

        canvas.rect(0, 0, 100, 76, .wall)
        for i in 0..<26 {
            canvas.rect(Double((i * 37) % 100), Double((i * 23) % 60), 4, 2, .brick)
        }
        canvas.rect(0, 70, 100, 6, .floor)
        canvas.rect(0, 70, 100, 1, .floorEdge)

        let top = 65 - 42 * r
        for y in -24...24 {
            for x in -24...24 {
                let d = x * x + y * y
                if d > 580 { continue }
                let row = 44 + y
                var color = PixelColor.glass
                if d <= 484 {
                    let surface = top + (sin((Double(x) + ff * 1.2) / 3) > 0 ? 1 : 0)
                    if r > 0 && Double(row) >= surface {
                        color = Double(row) < surface + 2 ? .liquidTop : .liquid
                    } else {
                        color = .ink
                    }
                }
                canvas.plot(50 + x, row, color)
            }
        }

        canvas.rect(43, 8, 14, 15, .glass)
        canvas.rect(45, 8, 10, 16, .ink)
        canvas.rect(41, 7, 18, 3, .glass)
        canvas.rect(45, 2, 10, 6, .cork)
        canvas.rect(45, 2, 10, 2, .corkTop)

        let span = 42 * r - 5
        if span > 3 {
            for i in 0..<6 {
                let b = floorRemainder(ff * 0.8 + Double(i * 11), span)
                let size = i % 2 == 1 ? 1 : 2
                canvas.rect(
                    Double(41 + (i * 7) % 19 + Int(b / 3) % 2), 61 - b, size, size, .glass)
            }
        }

        canvas.rect(33, 35, 2, 8, .white)
        canvas.rect(34, 33, 2, 2, .white)

        canvas.drawPlaceholder(model.placeholder, centerY: 44)

        var wizard = Self.wizard
        if mood > .awake || floorMod(f, 36) < 2 { wizard[6] = "..ffffffff.." }
        if mood == .asleep { wizard[7] = "..kkffffkk.." }
        let bob = mood != .asleep && floorMod(f, 12) < 6 ? 1 : 0
        canvas.sprite(wizard, x: 7, y: 57 + bob, scale: 1)
        if mood == .asleep { canvas.drawSleepZs(x: 18, y: 51, frame: f) }

        if let q = model.time {
            let h = roundHalfUp(3 + q * 13 + (floorMod(f, 4) < 2 ? 1 : 0))
            for i in 0..<max(h, 0) {
                let w = max(1, roundHalfUp(5 * (1 - Double(i) / Double(h))))
                let j = i > 2 && floorMod(f + i, 4) < 2 ? 1 : 0
                canvas.rect(Double(86 - w + j), Double(69 - i), w * 2, 1, .flame)
                if Double(i) < Double(h) * 0.6 && w > 2 {
                    canvas.rect(Double(88 - w + j), Double(69 - i), w * 2 - 4, 1, .gold)
                }
            }
        }
        canvas.rect(79, 69, 14, 2, .log)

        if let q = model.time, q > 0.2 {
            canvas.rect(Double(85 + floorMod(f, 5)), Double(52 - floorMod(f, 12)), 1, 1, .corkTop)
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
