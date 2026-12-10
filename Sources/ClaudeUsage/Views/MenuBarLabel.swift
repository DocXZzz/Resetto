import SwiftUI
import UsageCore

struct MenuBarLabel: View {
    let model: LabelModel

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: model.symbol)
            Text(model.text).monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.accessibility)
    }
}
