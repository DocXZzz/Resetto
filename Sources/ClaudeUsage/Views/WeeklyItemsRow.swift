import SwiftUI
import UsageCore

/// Ten items, each a tenth of the weekly quota that is left.
struct WeeklyItemsRow: View {
    let theme: ThemeID
    let used: Int

    var body: some View {
        // The first and last item touch the edges; the room left over goes between them.
        HStack(spacing: 0) {
            ForEach(Array(weeklyItems(theme, used: used).enumerated()), id: \.offset) {
                if $0.offset > 0 { Spacer(minLength: 0) }
                PixelImage(canvas: $0.element, pixel: 3)
            }
        }
    }
}

#Preview("Weekly items") {
    EverySkin {
        VStack(spacing: 9) {
            ForEach([0, 18, 46, 74, 94, 100], id: \.self) { used in
                ForEach(ThemeID.allCases) { WeeklyItemsRow(theme: $0, used: used) }
            }
        }
        .frame(width: 270)
    }
}
