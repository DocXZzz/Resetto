/// The colors of everything around the scene, one set per theme.
public struct PanelSkin: Equatable, Sendable {
    public var ground: PixelColor
    public var secondary: PixelColor
    public var accent: PixelColor
    public var slot: PixelColor
    public var rule: PixelColor
    public var previewFrame: PixelColor
    /// The footer and the Settings header.
    public var bar: PixelColor
    public var box: PixelColor
    public var boxEdge: PixelColor
    public var key: PixelColor
    public var keyTop: PixelColor
    public var keyBottom: PixelColor
}

extension ThemeID {
    public var skin: PanelSkin {
        switch self {
        case .potion:
            PanelSkin(
                ground: .wall, secondary: .glass, accent: .corkTop, slot: .ink, rule: .log,
                previewFrame: .cork, bar: .ink, box: .cream, boxEdge: .gold,
                key: .cloud, keyTop: .robe, keyBottom: .ink)
        case .moon:
            PanelSkin(
                ground: .sky, secondary: .liquidTop, accent: .gold, slot: .ink, rule: .cloud,
                previewFrame: .robe, bar: .ink, box: .white, boxEdge: .glass,
                key: .dim, keyTop: .liquid, keyBottom: .ink)
        case .duck:
            PanelSkin(
                ground: .shadow, secondary: .glass, accent: .gold, slot: .sky, rule: .corkTop,
                previewFrame: .gold, bar: .ink, box: .white, boxEdge: .liquidTop,
                key: .dim, keyTop: .liquid, keyBottom: .sky)
        case .sakura:
            PanelSkin(
                ground: .ink, secondary: .pink, accent: .pink, slot: .wall, rule: .cloud,
                previewFrame: .pink, bar: .wall, box: .cream, boxEdge: .pink,
                key: .cloud, keyTop: .robe, keyBottom: .wall)
        }
    }

    /// Who lives in the scene.
    public var companion: String {
        switch self {
        case .potion: "The wizard"
        case .moon: "The rabbit"
        case .duck: "The duck"
        case .sakura: "The cat"
        }
    }

    /// The scene column the speech box points at, counted from 0.
    public var tailColumn: Int {
        switch self {
        case .potion: 6
        case .moon: 15
        case .duck: 45
        case .sakura: 9
        }
    }
}
