import Foundation

enum PixelFont {
    private static let glyphs: [Character: [String]] = {
        let source: [(Character, String)] = [
            ("0", "111 101 101 101 111"), ("1", "010 110 010 010 111"), ("2", "111 001 111 100 111"),
            ("3", "111 001 111 001 111"), ("4", "101 101 111 001 001"), ("5", "111 100 111 001 111"),
            ("6", "111 100 111 101 111"), ("7", "111 001 001 001 001"), ("8", "111 101 111 101 111"),
            ("9", "111 101 111 001 111"), ("%", "101 001 010 100 101"), ("h", "100 100 110 101 101"),
            ("m", "000 000 111 111 101"), ("d", "001 001 011 101 011"), ("<", "001 010 100 010 001"),
            ("?", "111 001 011 000 010"), ("—", "000 000 111 000 000"),
            ("…", "00000 00000 00000 00000 10101"),
            ("U", "101 101 101 101 111"), ("S", "111 100 111 001 111"), ("E", "111 100 110 100 111"),
            ("D", "110 101 101 101 110"), ("R", "110 101 110 101 101"), ("T", "111 010 010 010 010"),
            ("I", "111 010 010 010 111"), ("N", "111 101 101 101 101"), ("O", "111 101 101 101 111"),
            (" ", "000 000 000 000 000"),
        ]
        return Dictionary(uniqueKeysWithValues: source.map { ($0.0, $0.1.split(separator: " ").map(String.init)) })
    }()

    static func hasGlyph(_ character: Character) -> Bool {
        glyphs[character] != nil
    }

    /// Advance is `scale × (columns + 1)`; the trailing gap is not counted.
    /// A character without a glyph takes no space.
    static func width(_ text: String, scale: Int) -> Int {
        let advances = text.compactMap { glyphs[$0] }.map { ($0[0].count + 1) * scale }
        guard !advances.isEmpty else { return 0 }
        return advances.reduce(0, +) - scale
    }

    static func draw(
        _ text: String, x: Int, y: Int, scale: Int, color: PixelColor, on canvas: inout PixelCanvas
    ) {
        var cursor = x
        for character in text {
            guard let glyph = glyphs[character] else { continue }
            for (row, bits) in glyph.enumerated() {
                for (column, bit) in bits.enumerated() where bit == "1" {
                    canvas.rect(
                        Double(cursor + column * scale), Double(y + row * scale), scale, scale, color)
                }
            }
            cursor += (glyph[0].count + 1) * scale
        }
    }
}
