import SwiftUI
import UsageCore

/// What a control sits on.
enum PixelSurface {
    case ground, box
}

/// A rectangle whose four corners each miss one 3 pt square.
struct PixelFrame: Shape {
    func path(in rect: CGRect) -> Path {
        let (left, right, top, bottom) = (rect.minX, rect.maxX, rect.minY, rect.maxY)
        var path = Path()
        path.addLines([
            CGPoint(x: left + 3, y: top), CGPoint(x: right - 3, y: top),
            CGPoint(x: right - 3, y: top + 3), CGPoint(x: right, y: top + 3),
            CGPoint(x: right, y: bottom - 3), CGPoint(x: right - 3, y: bottom - 3),
            CGPoint(x: right - 3, y: bottom), CGPoint(x: left + 3, y: bottom),
            CGPoint(x: left + 3, y: bottom - 3), CGPoint(x: left, y: bottom - 3),
            CGPoint(x: left, y: top + 3), CGPoint(x: left + 3, y: top + 3),
        ])
        path.closeSubpath()
        return path
    }
}

extension View {
    /// A fill with a 3 pt border around it. Like a shadow, the border takes no layout space.
    func pixelFrame(fill: PixelColor, border: PixelColor) -> some View {
        background {
            ZStack {
                PixelFrame().fill(Color(border)).padding(-3)
                Rectangle().fill(Color(fill))
            }
        }
    }
}

/// A dashed rule, 6 pt on and 6 pt off, over the content width.
struct PixelRule: View {
    @Environment(\.skin) private var skin

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<23, id: \.self) { _ in Color(skin.rule).frame(width: 6, height: 3) }
        }
    }
}

/// Each texture is drawn once, not on every pass of the panel.
private let groundImages = Dictionary(
    uniqueKeysWithValues: ThemeID.allCases.map { ($0, CGImage.pixelImage(groundTexture($0))) })

extension View {
    /// The theme's ground with its pattern, anchored to the top of the panel.
    func panelGround(_ theme: ThemeID) -> some View {
        background {
            Color(theme.skin.ground)
                .overlay(alignment: .top) {
                    if let image = groundImages[theme] ?? nil {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .interpolation(.none)
                            .frame(width: 300, height: CGFloat(image.height) * 3)
                    }
                }
                .clipped()
        }
    }
}

#Preview("Frames") {
    EverySkin {
        FramePreview()
    }
}

private struct FramePreview: View {
    @Environment(\.skin) private var skin

    var body: some View {
        VStack(spacing: 15) {
            Color.clear.frame(width: 120, height: 45).pixelFrame(fill: skin.box, border: .ink)
            Color.clear.frame(width: 120, height: 45).pixelFrame(fill: skin.slot, border: skin.slot)
            Color.clear.frame(width: 120, height: 45).pixelFrame(fill: skin.ground, border: skin.previewFrame)
            Color.clear.frame(width: 54, height: 54).pixelFrame(fill: skin.slot, border: skin.accent)
        }
    }
}
