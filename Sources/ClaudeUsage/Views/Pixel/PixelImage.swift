import SwiftUI
import UsageCore

/// A canvas drawn with hard edges, `pixel` points to each of its pixels.
struct PixelImage: View {
    let canvas: PixelCanvas
    let pixel: CGFloat

    var body: some View {
        if let image = CGImage.pixelImage(canvas) {
            Image(decorative: image, scale: 1)
                .resizable()
                .interpolation(.none)
                .frame(width: CGFloat(canvas.width) * pixel, height: CGFloat(canvas.height) * pixel)
                .accessibilityHidden(true)
        }
    }
}

/// A small sprite, at text size unless told otherwise; `#` in its rows takes the tint.
struct PixelIconView: View {
    let rows: [String]
    let tint: PixelColor
    var pixel: CGFloat = 1.5

    var body: some View {
        PixelImage(canvas: canvas, pixel: pixel)
    }

    private var canvas: PixelCanvas {
        var canvas = PixelCanvas(width: rows.first?.count ?? 0, height: rows.count)
        canvas.sprite(rows.map { $0.replacing("#", with: String(tint.rawValue)) }, x: 0, y: 0, scale: 1)
        return canvas
    }
}

extension CGImage {
    /// One image pixel per canvas pixel; empty pixels are transparent.
    static func pixelImage(_ canvas: PixelCanvas) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(canvas.rgba()) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: canvas.width, height: canvas.height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: canvas.width * 4, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

#Preview("Icons") {
    EverySkin {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                ForEach(PixelIcon.allCases, id: \.self) { PixelIconView(rows: $0.rows, tint: .cream) }
            }
            HStack(spacing: 6) {
                ForEach(0..<8, id: \.self) { PixelIconView(rows: PixelIcon.busyRows(step: $0), tint: .cream) }
            }
        }
    }
}

#Preview("Art") {
    HStack(alignment: .top, spacing: 0) {
        ForEach(ThemeID.allCases) { theme in
            VStack(spacing: 9) {
                PixelImage(canvas: portrait(theme), pixel: 3)
                HStack(spacing: 6) {
                    ForEach(Array(weeklyItems(theme, used: 35).enumerated()), id: \.offset) {
                        PixelImage(canvas: $0.element, pixel: 3)
                    }
                }
            }
            .frame(width: 300, height: 300, alignment: .top)
            .background(alignment: .top) { PixelImage(canvas: groundTexture(theme), pixel: 3) }
            .background(Color(theme.skin.ground))
            .clipped()
        }
    }
}
