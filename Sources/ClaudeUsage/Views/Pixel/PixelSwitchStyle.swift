import SwiftUI
import UsageCore

/// A 42×21 pt switch with a square knob; the knob's side tells the state without color.
/// The label is spoken, not drawn: the row beside the switch shows its own.
struct PixelSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: { EmptyView() }
            .buttonStyle(Track(isOn: configuration.isOn))
            .accessibilityRepresentation {
                // The style is named, or the representation would draw itself with this one.
                Toggle(isOn: configuration.$isOn) { configuration.label }
                    .toggleStyle(.switch)
                    .labelsHidden()
            }
    }

    private struct Track: PrimitiveButtonStyle {
        let isOn: Bool

        func makeBody(configuration: Configuration) -> some View {
            FocusedButton(configuration: configuration) { Drawn(isOn: isOn, isFocused: $0) }
        }
    }

    private struct Drawn: ButtonStyle {
        let isOn: Bool
        let isFocused: Bool

        func makeBody(configuration: Configuration) -> some View {
            Knob(isOn: isOn, isFocused: isFocused)
        }
    }

    /// A view of its own: on the style, enablement describes the surroundings.
    private struct Knob: View {
        let isOn: Bool
        let isFocused: Bool

        @Environment(\.skin) private var skin
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            Color(isOn ? .ink : skin.secondary)
                .frame(width: 15, height: 15)
                .frame(width: 36, height: 15, alignment: isOn ? .trailing : .leading)
                .pixelFrame(fill: isOn ? skin.accent : skin.slot, border: isOn ? .cream : skin.secondary)
                .padding(3)
                .overlay {
                    if isFocused {
                        Rectangle().strokeBorder(Color(skin.accent), lineWidth: 3).padding(-3)
                    }
                }
                .opacity(isEnabled ? 1 : 0.5)
                .contentShape(Rectangle())
        }
    }
}

#Preview("Switches") {
    EverySkin {
        VStack(spacing: 15) {
            Toggle("On", isOn: .constant(true))
            Toggle("Off", isOn: .constant(false))
            Toggle("On, disabled", isOn: .constant(true)).disabled(true)
            Toggle("Off, disabled", isOn: .constant(false)).disabled(true)
        }
        .toggleStyle(PixelSwitchStyle())
    }
}
