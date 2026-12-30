extension ThemeID {
    /// The top left corner of the Settings preview in the scene.
    public var previewOrigin: (x: Int, y: Int) {
        switch self {
        case .potion: (0, 37)
        case .moon: (6, 35)
        case .duck: (6, 21)
        case .sakura: (0, 35)
        }
    }

    fileprivate var portraitOrigin: (x: Int, y: Int) {
        switch self {
        case .potion: (0, 46)
        case .moon: (10, 39)
        case .duck: (50, 36)
        case .sakura: (4, 39)
        }
    }
}

/// The character's face, cut from a still scene.
public func portrait(_ theme: ThemeID) -> PixelCanvas {
    var model = SceneModel.sample
    // The duck sits low enough to be in its crop only when the tub is nearly empty.
    model.pictureUsed = theme == .duck ? 80 : 42
    model.time = 0.44
    model.forcedMood = .awake
    let origin = theme.portraitOrigin
    return renderScene(theme.theme, model, frame: SceneFrame.still)
        .cropped(x: origin.x, y: origin.y, width: 18, height: 18)
}
