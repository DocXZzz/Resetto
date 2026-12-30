import Foundation

/// The palette of the scenes. Raw values are the keys used by the golden files.
public enum PixelColor: Character, CaseIterable, Sendable {
    case wall = "n"
    case brick = "b"
    case floor = "s"
    case floorEdge = "t"
    case glass = "g"
    case ink = "i"
    case cork = "c"
    case corkTop = "o"
    case liquid = "l"
    case liquidTop = "u"
    case flame = "r"
    case log = "h"
    case sky = "a"
    case dim = "d"
    case shadow = "m"
    case cloud = "e"
    case cream = "f"
    case dark = "k"
    case pink = "p"
    case white = "w"
    case robe = "v"
    case gold = "y"

    /// 0xRRGGBB
    public var rgb: UInt32 {
        switch self {
        case .wall: 0x26215C
        case .brick: 0x3C3489
        case .floor: 0x444441
        case .floorEdge: 0x888780
        case .glass: 0xB5D4F4
        case .ink: 0x1B1740
        case .cork: 0xBA7517
        case .corkTop: 0xEF9F27
        case .liquid: 0x378ADD
        case .liquidTop: 0x85B7EB
        case .flame: 0xD85A30
        case .log: 0x854F0B
        case .sky: 0x042C53
        case .dim: 0x185FA5
        case .shadow: 0x0C447C
        case .cloud: 0x534AB7
        case .cream: 0xFAEEDA
        case .dark: 0x2C2C2A
        case .pink: 0xED93B1
        case .white: 0xF1EFE8
        case .robe: 0x7F77DD
        case .gold: 0xFAC775
        }
    }
}

public struct PixelCanvas: Equatable, Sendable {
    public let width: Int
    public let height: Int
    private var pixels: [PixelColor?]

    public init(width: Int, height: Int) {
        self.width = max(width, 0)
        self.height = max(height, 0)
        pixels = Array(repeating: nil, count: self.width * self.height)
    }

    /// Fractions round half up. Anything outside the canvas is clipped.
    public mutating func rect(_ x: Double, _ y: Double, _ w: Int, _ h: Int, _ color: PixelColor) {
        guard let x0 = Self.round(x), let y0 = Self.round(y), w > 0, h > 0 else { return }
        let (x1, xOverflow) = x0.addingReportingOverflow(w)
        let (y1, yOverflow) = y0.addingReportingOverflow(h)
        guard !xOverflow, !yOverflow else { return }
        let left = max(x0, 0), right = min(x1, width)
        let top = max(y0, 0), bottom = min(y1, height)
        guard left < right, top < bottom else { return }
        for row in top..<bottom {
            let base = row * width
            for column in left..<right { pixels[base + column] = color }
        }
    }

    /// Rows of palette keys; `.` is transparent.
    public mutating func sprite(_ rows: [String], x: Int, y: Int, scale: Int) {
        for (rowIndex, row) in rows.enumerated() {
            for (columnIndex, key) in row.enumerated() {
                guard key != ".", let color = PixelColor(rawValue: key) else { continue }
                rect(Double(x + columnIndex * scale), Double(y + rowIndex * scale), scale, scale, color)
            }
        }
    }

    public subscript(x: Int, y: Int) -> PixelColor? {
        guard x >= 0, y >= 0, x < width, y < height else { return nil }
        return pixels[y * width + x]
    }

    /// One string per row, `.` for an empty pixel.
    public var rows: [String] {
        (0..<height).map { y in
            String((0..<width).map { x in pixels[y * width + x]?.rawValue ?? "." })
        }
    }

    /// A part of the canvas. Whatever lies outside is empty.
    public func cropped(x: Int, y: Int, width: Int, height: Int) -> PixelCanvas {
        var part = PixelCanvas(width: width, height: height)
        for row in 0..<part.height {
            for column in 0..<part.width {
                part.pixels[row * part.width + column] = self[x + column, y + row]
            }
        }
        return part
    }

    /// 4 bytes per pixel, red green blue alpha. Empty pixels are four zero bytes.
    public func rgba() -> [UInt8] {
        var bytes = [UInt8]()
        bytes.reserveCapacity(pixels.count * 4)
        for pixel in pixels {
            guard let rgb = pixel?.rgb else {
                bytes.append(contentsOf: [0, 0, 0, 0])
                continue
            }
            bytes.append(UInt8(truncatingIfNeeded: rgb >> 16))
            bytes.append(UInt8(truncatingIfNeeded: rgb >> 8))
            bytes.append(UInt8(truncatingIfNeeded: rgb))
            bytes.append(0xFF)
        }
        return bytes
    }

    private static func round(_ value: Double) -> Int? {
        let shifted = (value + 0.5).rounded(.down)
        guard shifted.isFinite, abs(shifted) < 1e9 else { return nil }
        return Int(shifted)
    }
}
