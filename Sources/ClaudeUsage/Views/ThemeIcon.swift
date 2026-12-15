import AppKit
import UsageCore

/// Menu bar icon: one template image holding a 2x and a 1x bitmap, so each display
/// scale gets evenly sized pixels.
@MainActor
enum ThemeIcon {
    private struct Key: Hashable {
        let theme: ThemeID
        let used: Int?
    }

    private static let canvas = 18
    private static var cache: [Key: NSImage] = [:]

    static func image(_ theme: ThemeID, used: Int?) -> NSImage {
        let key = Key(theme: theme, used: used)
        if let cached = cache[key] { return cached }

        let bitmap = theme.theme.icon(used: used)
        let image = NSImage(size: NSSize(width: canvas, height: canvas))
        // 11 px at 3 px each in 36 px, and 11 px at 1 px each in 18 px, both centered.
        for (pixel, side, origin) in [(3, 36, 1), (1, 18, 3)] {
            if let rep = representation(bitmap, pixel: pixel, side: side, origin: origin) {
                image.addRepresentation(rep)
            }
        }
        image.isTemplate = true
        cache[key] = image
        return image
    }

    private static func representation(
        _ bitmap: IconBitmap, pixel: Int, side: Int, origin: Int
    ) -> NSBitmapImageRep? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.setShouldAntialias(false)
        context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
        for y in 0..<IconBitmap.size {
            for x in 0..<IconBitmap.size where bitmap[x, y] {
                // CGContext counts rows from the bottom.
                context.fill(CGRect(
                    x: origin + x * pixel, y: side - origin - (y + 1) * pixel,
                    width: pixel, height: pixel))
            }
        }
        guard let cgImage = context.makeImage() else { return nil }
        let rep = NSBitmapImageRep(cgImage: cgImage)
        rep.size = NSSize(width: canvas, height: canvas)
        return rep
    }
}
