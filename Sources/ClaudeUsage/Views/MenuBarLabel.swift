import SwiftUI
import UsageCore

struct MenuBarLabel: View {
    let model: LabelModel
    let theme: ThemeID

    var body: some View {
        HStack(spacing: 4) {
            switch model.icon {
            case .meter(let used):
                Image(nsImage: ThemeIcon.image(theme, used: used)).renderingMode(.template)
            case .symbol(let name):
                Image(systemName: name)
            }
            Text(model.text).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibility)
    }
}
