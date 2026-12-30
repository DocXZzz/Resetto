import Foundation

/// The pattern drawn on the panel's ground, continuing the floor of the scene. Empty pixels
/// leave the ground color showing. The height is fixed, so the pattern does not move.
public func groundTexture(_ theme: ThemeID) -> PixelCanvas {
    let height = 240
    var canvas = PixelCanvas(width: SceneLayout.width, height: height)

    func scatter(_ n: Int) -> Double {
        floorRemainder(sin(Double(n) * 12.9898) * 43758.5453, 1)
    }

    switch theme {
    case .potion:
        for j in 0..<(height + 8) / 9 {
            for i in -1..<7 {
                let x = i * 17 + j % 2 * 8
                canvas.rect(Double(x), Double(j * 9 + 8), 17, 1, .ink)
                canvas.rect(Double(x + 16), Double(j * 9), 1, 9, .ink)
            }
        }
    case .moon:
        for i in 0..<Int((Double(height) * 0.42).rounded(.up)) {
            let y = (scatter(i) * Double(height)).rounded(.down)
            let width = 2 + Int(scatter(i + 99) * 3)
            canvas.rect((scatter(i + 7) * 100).rounded(.down), y, width, 1, .shadow)
        }
    case .duck:
        for j in 0..<(height + 9) / 10 {
            for i in 0..<50 { canvas.plot(i * 2 + 1, j * 10 + 9, .sky) }
            for i in 0..<10 {
                for k in stride(from: 1, to: 10, by: 2) { canvas.plot(i * 10 + 9, j * 10 + k, .sky) }
            }
        }
    case .sakura:
        for i in 0..<Int((Double(height) * 0.55).rounded(.up)) {
            let y = Int(scatter(i + 3) * Double(height))
            let x = Int(scatter(i + 50) * 100)
            canvas.rect(Double(x), Double(y), 2, 1, .brick)
            if i % 2 != 0 { canvas.plot(x + 1, y + 1, .brick) }
        }
    }
    return canvas
}
