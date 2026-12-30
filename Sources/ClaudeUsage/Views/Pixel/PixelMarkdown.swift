import SwiftUI
import UsageCore

/// Inline markdown in the pixel font; code spans keep it and sit on a colored background.
struct PixelMarkdown: View {
    let markdown: String
    let surface: PixelSurface
    /// Already styled text that runs on into the markdown.
    let lead: AttributedString

    @Environment(\.skin) private var skin

    init(_ markdown: String, surface: PixelSurface, lead: AttributedString = AttributedString()) {
        self.markdown = markdown
        self.surface = surface
        self.lead = lead
    }

    var body: some View {
        Text(lead + shown)
            .pixelText()
            .fixedSize(horizontal: false, vertical: true)
            // Spoken without the marks that keep a path whole.
            .accessibilityLabel(String((lead + styled).characters))
    }

    private var shown: AttributedString {
        let styled = styled
        var text = AttributedString()
        for run in styled.runs {
            let part = AttributedString(styled[run.range])
            if run.backgroundColor == nil {
                text += part
            } else {
                text += AttributedString(unbroken(String(part.characters)), attributes: run.attributes)
            }
        }
        return text
    }

    private var styled: AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        var text = (try? AttributedString(markdown: markdown, options: options)) ?? AttributedString(markdown)
        let background = Color(surface == .box ? .glass : skin.slot)
        for run in text.runs where run.inlinePresentationIntent?.contains(.code) == true {
            // The code intent would swap in the system's monospaced font.
            text[run.range].inlinePresentationIntent = nil
            text[run.range].font = PixelType.regular
            text[run.range].backgroundColor = background
        }
        return text
    }
}

#Preview("Markdown") {
    EverySkin {
        MarkdownPreview()
    }
}

private struct MarkdownPreview: View {
    @Environment(\.skin) private var skin

    private let message = "Run `claude` in Terminal and log in, then try again."

    var body: some View {
        VStack(spacing: 15) {
            PixelMarkdown(message, surface: .box)
                .foregroundStyle(Color(PixelColor.ink))
                .padding(9)
                .pixelFrame(fill: skin.box, border: .ink)
            PixelMarkdown(message, surface: .ground)
                .foregroundStyle(Color(PixelColor.cream))
        }
        .frame(width: 240)
    }
}
