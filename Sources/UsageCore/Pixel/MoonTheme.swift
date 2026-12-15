import Foundation

struct MoonTheme: PixelTheme {
    let name = "Moon"
    let help = "The moon is the session quota left. The ring is the time until reset."

    private static let rabbit = [
        ".ww..ww.", ".ww..ww.", ".wp..pw.", ".wwwwww.", "wwkwwkww",
        "wwwwwwww", ".wwppww.", "wwwwwwww", "wwwwwwww", ".ww..ww.",
    ]

    func draw(_ model: SceneModel, frame f: Int, on canvas: inout PixelCanvas) {
        let ff = Double(f)
        let used = pictureLevel(model)
        let shift = moonOffset(used: used) * 19
        let mood = model.mood

        canvas.rect(0, 0, 100, 76, .sky)
        for y in 40..<76 {
            for x in 0..<100 where y > 56 || (x + y) % 2 == 1 {
                canvas.plot(x, y, .wall)
            }
        }

        for i in 0..<14 {
            let twinkling = floorMod(f + i * 7, 30) < 4
            canvas.plot((i * 37 + 6) % 100, (i * 17 + 5) % 48, twinkling ? .dim : .white)
        }

        for y in -19...19 {
            for x in -19...19 where x * x + y * y <= 365 {
                let dx = Double(x) - shift
                canvas.plot(50 + x, 30 + y, dx * dx + Double(y * y) <= 365 ? .shadow : .cream)
            }
        }
        for crater in [(40, 22, 3, 3), (36, 32, 4, 3), (44, 40, 3, 2)] {
            let dx = Double(crater.0 - 50) - shift, dy = Double(crater.1 - 30)
            if dx * dx + dy * dy > 400 {
                canvas.rect(Double(crater.0), Double(crater.1), crater.2, crater.3, .gold)
            }
        }

        canvas.drawPlaceholder(model.placeholder, centerY: 30)

        let lit = Int(((model.time ?? 0) * 40).rounded(.up)) - 1
        for i in 0..<40 {
            let angle = Double(i) / 40 * 2 * Double.pi
            let on = i < lit || (i == lit && floorMod(f, 8) < 5)
            canvas.rect(49.5 - 25 * sin(angle), 29.5 - 25 * cos(angle), 2, 2, on ? .gold : .dim)
        }

        for (y, speed, start, color) in [(44, 0.25, 50.0, PixelColor.cloud), (18, 0.15, 110.0, .brick)] {
            let x = floorRemainder(ff * speed + start, 140) - 30
            canvas.rect(x, Double(y), 22, 3, color)
            canvas.rect(x + 5, Double(y - 3), 11, 3, color)
        }

        canvas.rect(0, 68, 44, 8, .ink)
        canvas.rect(4, 66, 36, 2, .cloud)
        canvas.rect(44, 72, 56, 4, .ink)
        canvas.rect(70, 62, 18, 12, .ink)
        canvas.rect(74, 66, 3, 3, .gold)
        canvas.rect(81, 66, 3, 3, floorMod(f, 50) < 3 ? .log : .gold)

        let slot = floorMod(f, 40)
        let heights = mood == .drowsy ? [1, 2, 1] : [2, 5, 2]
        let hop = mood == .asleep ? 0 : slot < 2 ? heights[0] : slot < 5 ? heights[1] : slot < 7 ? heights[2] : 0
        let y = 46 - hop
        var rabbit = Self.rabbit
        if mood == .asleep || floorMod(f + 17, 36) < 2 { rabbit[4] = "wwwwwwww" }
        canvas.sprite(rabbit, x: 12, y: y, scale: 2)
        if mood == .drowsy {
            canvas.rect(16, Double(y + 8), 2, 1, .white)
            canvas.rect(22, Double(y + 8), 2, 1, .white)
        }
        if mood == .asleep {
            canvas.rect(14, 55, 4, 1, .dark)
            canvas.rect(22, 55, 4, 1, .dark)
            canvas.drawSleepZs(x: 22, y: 40, frame: f)
        }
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
