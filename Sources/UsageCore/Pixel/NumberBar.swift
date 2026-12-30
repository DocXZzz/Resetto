/// The session digits above the scene, on the pixel grid of the scene.
public func renderNumberBar(_ model: SceneModel) -> PixelCanvas {
    var canvas = PixelCanvas(width: SceneLayout.width, height: SceneLayout.numberBarHeight)
    canvas.rect(0, 0, canvas.width, canvas.height, .ink)
    let left = 5, right = 95

    func draw(_ text: String, rightAligned: Bool, y: Int, scale: Int, color: PixelColor) {
        let x = rightAligned ? right - PixelFont.width(text, scale: scale) : left
        PixelFont.draw(text, x: x, y: y, scale: scale, color: color, on: &canvas)
    }

    draw("SESSION USED", rightAligned: false, y: 3, scale: 1, color: .glass)
    draw("RESET IN", rightAligned: true, y: 3, scale: 1, color: .glass)
    draw(model.usedText, rightAligned: false, y: 9, scale: 2, color: .cream)
    draw(model.timeText, rightAligned: true, y: 9, scale: 2, color: .cream)
    return canvas
}
