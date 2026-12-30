import CoreText
import Foundation
import Testing
@testable import UsageCore

private let folder = URL(filePath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    .appending(path: "Resources/Fonts")

private let names = ["ResettoPixel-Regular", "ResettoPixel-Bold"]

private func font(_ name: String) throws -> CTFont {
    let url = folder.appending(path: "\(name).ttf")
    let descriptors = try #require(CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor])
    return CTFontCreateWithFontDescriptor(try #require(descriptors.first), 15, nil)
}

private func line(_ text: String, _ font: CTFont) -> CTLine {
    let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
    return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
}

private func bounds(_ text: String, _ font: CTFont) -> (width: Double, ascent: CGFloat, descent: CGFloat) {
    var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
    let width = CTLineGetTypographicBounds(line(text, font), &ascent, &descent, &leading)
    return (width, ascent, descent)
}

private func wrapped(_ text: String, _ font: CTFont, width: Double) -> [String] {
    let attributes = [NSAttributedString.Key(kCTFontAttributeName as String): font]
    let typesetter = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
    var start = 0, lines: [String] = []
    while start < text.utf16.count {
        let count = CTTypesetterSuggestLineBreak(typesetter, start, width)
        lines.append((text as NSString).substring(with: NSRange(location: start, length: count)))
        start += count
    }
    return lines
}

@Suite struct PixelTypefaceTests {
    /// Every digit is as wide as the others, so 8s stand for any figure of that shape.
    @Test(arguments: [
        0, 888, 888_000, 999_499, 88_888_888, 99_949_999, 99_950_000, 888_888_888, 999_499_999,
        999_500_000, 88_888_888_888, 888_888_888_888, 999_500_000_000, 888_888_888_888_888,
    ])
    func slotFiguresFit(count: Int) throws {
        let bold = try font("ResettoPixel-Bold")
        for text in [UsageFormat.slotTokens(count), UsageFormat.slotMessages(count)] {
            #expect(bounds(text, bold).width <= 51, "\(text)")
        }
    }

    /// The 270 pt row: the two labels, a 9 pt gap, the total at twice the size, 6 pt and its unit.
    @Test(arguments: [125_300_000, 999_900_000, 1_250_500_000, 8_888_800_000])
    func totalFitsItsRow(count: Int) throws {
        let regular = try font("ResettoPixel-Regular")
        let big = CTFontCreateCopyWithAttributes(regular, 30, nil, nil)
        let labels = max(
            bounds("Today", try font("ResettoPixel-Bold")).width, bounds("Claude Code only", regular).width)
        let total = bounds(UsageFormat.tokens(count), big).width
        #expect(labels + 9 + total + 6 + bounds("tokens", regular).width <= 270)
    }

    @Test(arguments: ["~/.claude/local", "/usr/local/bin", "~/.claude/settings.json"])
    func unbrokenPathsStayWholeAndLookTheSame(path: String) throws {
        let font = try font("ResettoPixel-Regular")
        let shown = unbroken(path)
        #expect(shown.replacingOccurrences(of: "\u{2060}", with: "")
            .replacingOccurrences(of: "\u{200B}", with: "") == path)
        let (plain, joined) = (bounds(path, font), bounds(shown, font))
        #expect(plain.width == joined.width)
        #expect(plain.ascent == joined.ascent)
        #expect(plain.descent == joined.descent)
        // Room for the path alone but not for the word before it too.
        let lines = wrapped("in \(shown)", font, width: plain.width + 8).map {
            $0.replacingOccurrences(of: "\u{2060}", with: "").replacingOccurrences(of: "\u{200B}", with: "")
        }
        #expect(lines == ["in ", path])
    }


    @Test(arguments: names)
    func metrics(name: String) throws {
        let font = try font(name)
        #expect(abs(CTFontGetAscent(font) - 12) < 0.01)
        #expect(abs(CTFontGetDescent(font) - 3) < 0.01)
        #expect(abs(CTFontGetLeading(font)) < 0.01)
    }

    @Test(arguments: names)
    func namesMatch(name: String) throws {
        #expect(CTFontCopyPostScriptName(try font(name)) as String == name)
    }

    /// The last two are the spaces a clock can put before AM and PM.
    @Test(arguments: names)
    func coversTheCopy(name: String) throws {
        let font = try font(name)
        let printable = String((32...126).compactMap { UnicodeScalar($0).map(Character.init) })
        for character in printable + "…·—–’‘“”⌘→←\u{00A0}\u{202F}" {
            var units = Array(String(character).utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            #expect(
                CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count),
                "no glyph for U+\(String(character.unicodeScalars.first?.value ?? 0, radix: 16))")
        }
    }
}
