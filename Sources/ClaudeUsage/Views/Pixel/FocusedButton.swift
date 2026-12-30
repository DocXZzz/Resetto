import SwiftUI

/// A `ButtonStyle` draws without knowing whether its button has the keyboard focus: `isFocused`
/// stays false in there. So the focus is read around the button and handed to the style.
struct FocusedButton<Style: ButtonStyle>: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let style: (_ isFocused: Bool) -> Style

    @FocusState private var isFocused: Bool

    var body: some View {
        Button(configuration)
            .buttonStyle(style(isFocused))
            .focused($isFocused)
    }
}
