import SwiftUI
import UsageCore

extension UsageSeverity {
    var tint: Color {
        switch self {
        case .normal: .accentColor
        case .warning: .orange
        case .critical, .limit: .red
        }
    }
}

struct WeeklyRow: View {
    let model: LimitRowModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.title).font(.headline)
                Text(model.subtitle).font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                if let severity = model.severity, let symbol = severity.symbolName {
                    Image(systemName: symbol)
                        .font(.subheadline)
                        .foregroundStyle(severity.tint)
                }
                Text(model.percentText)
                    .font(.title3.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            detail
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(model.title), \(model.subtitle) limit")
        .accessibilityValue(model.accessibilityValue)
    }

    @ViewBuilder
    private var detail: some View {
        if let emphasis = model.detailEmphasis, model.detail.hasPrefix(emphasis) {
            Text(emphasisedDetail(emphasis)).font(.subheadline)
        } else {
            Text(model.detail).font(.subheadline).foregroundStyle(.secondary)
        }
    }

    private func emphasisedDetail(_ emphasis: String) -> AttributedString {
        var head = AttributedString(emphasis)
        head.font = .subheadline.weight(.semibold)
        head.foregroundColor = .primary
        var rest = AttributedString(String(model.detail.dropFirst(emphasis.count)))
        rest.foregroundColor = .secondary
        return head + rest
    }
}

#Preview("Weekly states") {
    VStack(alignment: .leading, spacing: 12) {
        WeeklyRow(model: previewRows(session: 42, weekly: 18).weekly)
        WeeklyRow(model: previewRows(session: 42, weekly: 82).weekly)
        WeeklyRow(model: previewRows(session: 42, weekly: 94).weekly)
        WeeklyRow(model: previewRows(session: 42, weekly: 100).weekly)
        WeeklyRow(model: presentRows(AppState(), now: Date(), locale: .current, timeZone: .current).weekly)
    }
    .padding().frame(width: 300)
}

@MainActor
func previewRows(session: Double, weekly: Double = 18) -> (session: SessionStatusModel, weekly: LimitRowModel) {
    let now = Date()
    return presentRows(previewState(session: session, weekly: weekly), now: now, locale: .current, timeZone: .current)
}

@MainActor
func previewState(session: Double = 42, weekly: Double = 18) -> AppState {
    let now = Date()
    var state = AppState()
    state.apply(
        success: UsageSnapshot(
            session: LimitWindow(utilization: session, resetsAt: now.addingTimeInterval(2 * 3600 + 13 * 60)),
            weekly: LimitWindow(utilization: weekly, resetsAt: now.addingTimeInterval(3 * 86_400)),
            fetchedAt: now),
        at: now)
    state.today = .stats(TodayStats(input: 210_400, output: 96_000, cacheCreation: 400_000, cacheRead: 500_000, messages: 84))
    return state
}
