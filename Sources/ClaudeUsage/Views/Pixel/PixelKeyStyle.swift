import SwiftUI
import UsageCore

/// A key with a lighter top edge and a darker bottom edge; disabled it is flat. The 3 pt edges
/// are part of its frame either way; the outline for hover and focus lies outside it.
struct PixelKeyStyle: PrimitiveButtonStyle {
    enum Kind {
        /// `quiet` is the second of two keys.
        case normal, quiet
    }

    var kind = Kind.normal
    var surface = PixelSurface.ground

    func makeBody(configuration: Configuration) -> some View {
        FocusedButton(configuration: configuration) { Drawn(style: self, isFocused: $0) }
    }

    private struct Drawn: ButtonStyle {
        let style: PixelKeyStyle
        let isFocused: Bool

        func makeBody(configuration: Configuration) -> some View {
            Key(style: style, isFocused: isFocused, configuration: configuration)
        }
    }

    /// A view of its own: on the style, enablement describes the surroundings.
    private struct Key: View {
        let style: PixelKeyStyle
        let isFocused: Bool
        let configuration: ButtonStyleConfiguration

        @Environment(\.skin) private var skin
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .foregroundStyle(Color(isEnabled ? .cream : skin.secondary))
                .padding(3)
                .background { face }
                .overlay {
                    if isEnabled, hovering || isFocused {
                        // The accent is too pale on the speech box.
                        Rectangle()
                            .strokeBorder(Color(style.surface == .box ? .ink : skin.accent), lineWidth: 3)
                            .padding(-3)
                    }
                }
                .offset(y: configuration.isPressed ? 3 : 0)
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
        }

        private var face: some View {
            VStack(spacing: 0) {
                Color(skin.keyTop).opacity(isEnabled ? 1 : 0).frame(height: 3).padding(.horizontal, 3)
                Color(isEnabled && style.kind == .normal ? skin.key : skin.slot)
                Color(style.surface == .box ? .ink : skin.keyBottom).opacity(isEnabled ? 1 : 0).frame(height: 3).padding(.horizontal, 3)
            }
        }
    }
}

/// An icon on a 27×24 face.
struct PixelKeyIcon: View {
    let rows: [String]

    @Environment(\.skin) private var skin
    @Environment(\.isEnabled) private var isEnabled

    init(_ icon: PixelIcon) { rows = icon.rows }

    init(rows: [String]) { self.rows = rows }

    var body: some View {
        PixelIconView(rows: rows, tint: isEnabled ? .cream : skin.secondary)
            .frame(width: 27, height: 24)
    }
}

/// A word on a 21 pt face.
struct PixelKeyTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .pixelText()
            .fixedSize()
            .padding(.horizontal, 9)
            .frame(height: 21)
    }
}

#Preview("Keys") {
    EverySkin {
        KeyPreview()
    }
}

private struct KeyPreview: View {
    @Environment(\.skin) private var skin

    var body: some View {
        VStack(spacing: 15) {
            row(.ground)
            row(.box)
                .padding(9)
                .pixelFrame(fill: skin.box, border: .ink)
        }
    }

    /// Normal, quiet and disabled; hover, focus and press show in the live preview.
    private func row(_ surface: PixelSurface) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                Button {} label: { PixelKeyIcon(.refresh) }
                Button {} label: { PixelKeyIcon(.gear) }
                Button {} label: { PixelKeyIcon(.power) }.disabled(true)
            }
            .buttonStyle(PixelKeyStyle(surface: surface))
            HStack(spacing: 12) {
                Button {} label: { PixelKeyTitle("Retry") }
                    .buttonStyle(PixelKeyStyle(surface: surface))
                Button {} label: { PixelKeyTitle("Disconnect") }
                    .buttonStyle(PixelKeyStyle(kind: .quiet, surface: surface))
            }
            Button {} label: { PixelKeyTitle("Connect") }
                .buttonStyle(PixelKeyStyle(surface: surface))
                .disabled(true)
        }
    }
}
