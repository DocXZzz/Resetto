import CoreText
import SwiftUI
import UsageCore

/// The pixel font. One font pixel is a tenth of the size: 1.5 pt for text, 3 pt for big numbers.
enum PixelType {
    static let regular = font("ResettoPixel-Regular", size: 15)
    static let bold = font("ResettoPixel-Bold", size: 15)
    static let big = font("ResettoPixel-Regular", size: 30)

    private static func font(_ name: String, size: CGFloat) -> Font {
        #if DEBUG
        _ = registered
        #endif
        return .custom(name, fixedSize: size)
    }

    #if DEBUG
    /// Previews and `swift run` have no bundle that names the fonts, so they come from the sources.
    private static let registered: Void = {
        var root = URL(filePath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        let folder = root.appending(path: "Resources/Fonts")
        let fonts = ["Regular", "Bold"].map { folder.appending(path: "ResettoPixel-\($0).ttf") }
        CTFontManagerRegisterFontURLs(fonts as CFArray, .process, true, nil)
    }()
    #endif
}

/// The exact line height holds the line when a character falls back to a system font, but it
/// moves the baseline. The offset puts it back: 13 pt below the top of a text line, 24 pt for
/// big numbers.
extension Text {
    /// Text on its 18 pt line.
    func pixelText(bold: Bool = false) -> some View {
        font(bold ? PixelType.bold : PixelType.regular)
            .lineHeight(.exact(points: 18))
            .offset(y: -2)
    }

    /// Big numbers.
    func pixelNumber() -> some View {
        font(PixelType.big)
            .lineHeight(.exact(points: 30))
            .offset(y: -6)
    }
}

extension EnvironmentValues {
    /// The theme's colors. Set at the panel root.
    @Entry var skin = ThemeID.potion.skin
}

extension Color {
    init(_ pixel: PixelColor) {
        func channel(_ shift: UInt32) -> Double { Double((pixel.rgb >> shift) & 0xFF) / 255 }
        self.init(.sRGB, red: channel(16), green: channel(8), blue: channel(0))
    }
}

/// A big number with its unit, both on the number's baseline.
struct PixelTotal: View {
    let value: String
    let unit: String?

    @Environment(\.skin) private var skin

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(value).pixelNumber().foregroundStyle(Color(PixelColor.cream))
            if let unit {
                // The two baselines are 11 pt apart from the top of their lines.
                Text(unit).pixelText().foregroundStyle(Color(skin.secondary)).padding(.top, 11)
            }
        }
    }
}

/// For previews: the content once per theme, on that theme's ground.
struct EverySkin<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(ThemeID.allCases) { theme in
                content()
                    .padding(15)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Color(theme.skin.ground))
                    .environment(\.skin, theme.skin)
            }
        }
        .fixedSize()
        .focusEffectDisabled()
    }
}

#Preview("Type") {
    EverySkin {
        VStack(alignment: .leading, spacing: 9) {
            Text("Resets at 17:38").pixelText()
            Text("Plenty of mana left.").pixelText(bold: true)
            Text("306K").pixelNumber()
        }
        .foregroundStyle(Color(PixelColor.cream))
    }
}
