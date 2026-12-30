/// One tenth of the weekly quota; `left` is the percent of this item that remains.
public func weeklyItem(_ theme: ThemeID, left: Int) -> PixelCanvas {
    let left = min(max(left, 0), 100)
    var canvas = PixelCanvas(width: 7, height: 7)
    switch theme {
    case .potion: drawFlask(left: left, on: &canvas)
    case .moon: drawSmallMoon(left: left, on: &canvas)
    case .duck: drawSinking(duckling, empty: ducklingShadow, left: left, on: &canvas)
    case .sakura: drawSinking(blossom, empty: blossomShadow, left: left, on: &canvas)
    }
    return canvas
}

/// The ten items of the weekly row, emptying from the right.
public func weeklyItems(_ theme: ThemeID, used: Int) -> [PixelCanvas] {
    let left = 100 - min(max(used, 0), 100)
    return (0..<10).map { weeklyItem(theme, left: (left - $0 * 10) * 10) }
}

private let flask = ["..ccc..", "..g.g..", "..g.g..", ".g...g.", "g.....g", "g.....g", ".ggggg."]
private let flaskShadow = ["..eee..", "..e.e..", "..e.e..", ".e...e.", "e.....e", "e.....e", ".eeeee."]
private let duckling = ["...yyy.", "...ykyo", "y..yyy.", "yyyyyy.", "yyooyy.", ".yyyyy.", "..ooo.."]
private let ducklingShadow = ["...aaa.", "...aaaa", "a..aaa.", "aaaaaa.", "aaaaaa.", ".aaaaa.", "..aaa.."]
private let blossom = [".pp.pp.", "pwppwpp", "pppyppp", ".pyoyp.", "pppyppp", "ppp.ppp", ".p...p."]
private let blossomShadow = [".bb.bb.", "bbbbbbb", "bbbbbbb", ".bbbbb.", "bbbbbbb", "bbb.bbb", ".b...b."]

/// The color drains from the top down.
private func drawSinking(_ full: [String], empty: [String], left: Int, on canvas: inout PixelCanvas) {
    let cut = 7 - roundHalfUp(Double(left) / 100 * 7)
    let rows = (0..<full.count).map { $0 >= cut ? full[$0] : empty[$0] }
    canvas.sprite(rows, x: 0, y: 0, scale: 1)
}

private func drawFlask(left: Int, on canvas: inout PixelCanvas) {
    canvas.sprite(left > 0 ? flask : flaskShadow, x: 0, y: 0, scale: 1)
    let level = roundHalfUp(Double(left) / 100 * 4)
    // The liquid from the bottom row up, inside the glass.
    let spans = [(row: 5, x: 1, width: 5), (row: 4, x: 1, width: 5), (row: 3, x: 2, width: 3), (row: 2, x: 3, width: 1)]
    for (index, span) in spans.prefix(level).enumerated() {
        canvas.rect(Double(span.x), Double(span.row), span.width, 1, index == level - 1 ? .liquidTop : .liquid)
    }
}

private func drawSmallMoon(left: Int, on canvas: inout PixelCanvas) {
    let shadow = moonOffset(used: 100 - left) * 3.2
    for y in -3...3 {
        for x in -3...3 where x * x + y * y <= 11 {
            let dx = Double(x) - shadow
            let lit = left > 0 && (left >= 100 || dx * dx + Double(y * y) > 10.6)
            let color: PixelColor = lit ? (x + y > 2 ? .gold : .cream) : (x * x + y * y >= 9 ? .dim : .shadow)
            canvas.plot(x + 3, y + 3, color)
        }
    }
}
