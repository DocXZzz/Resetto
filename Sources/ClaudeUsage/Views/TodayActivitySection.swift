import SwiftUI
import UsageCore

struct TodayActivitySection: View {
    let model: TodayModel

    @Environment(\.skin) private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Today").pixelText(bold: true)
                    secondary("Claude Code only")
                }
                Spacer(minLength: 9)
                total
            }
            // In a stack of its own: the padding goes around the lines, not around each one.
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(.top, 9)
                .padding(.bottom, 12)
        }
        .foregroundStyle(Color(PixelColor.cream))
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today, Claude Code only")
        .accessibilityValue(spokenValue)
        .help("Counts usage from Claude Code logs in ~/.claude/projects. Chats on claude.ai and the desktop app are not included.")
    }

    private var spokenValue: String {
        switch model {
        case .loading: "Loading"
        case .stats(_, let accessibility): accessibility
        case .noActivity: "No Claude Code activity today"
        case .noLogs: "No Claude Code logs found"
        case .unreadable: "Can't read Claude Code logs"
        }
    }

    @ViewBuilder
    private var total: some View {
        switch model {
        case .loading:
            PixelTotal(value: "—", unit: nil)
        case .stats(let figures, _):
            PixelTotal(value: figures.total, unit: "tokens")
        case .noActivity, .noLogs, .unreadable:
            EmptyView()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch model {
        case .loading:
            slots(TodayFigures(total: "—", input: "—", output: "—", cache: "—", messages: "—"))
        case .stats(let figures, _):
            slots(figures)
        case .noActivity:
            Text("No Claude Code activity today").pixelText()
        case .noLogs:
            Text("No Claude Code logs found").pixelText()
            secondary("Looks in ~/.claude/projects")
        case .unreadable:
            Text("Can't read Claude Code logs").pixelText()
            secondary("Check folder permissions for ~/.claude")
        }
    }

    private func secondary(_ text: String) -> some View {
        Text(text)
            .pixelText()
            .fixedSize(horizontal: false, vertical: true)
            .foregroundStyle(Color(skin.secondary))
    }

    private func slots(_ figures: TodayFigures) -> some View {
        HStack(spacing: 6) {
            slot("In", figures.input)
            slot("Out", figures.output)
            slot("Cache", figures.cache)
            slot("Msgs", figures.messages)
        }
    }

    /// 63×48 with its frame.
    private func slot(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            secondary(label)
            Text(value).pixelText(bold: true)
        }
        .lineLimit(1)
        .padding(.leading, 6)
        .frame(width: 57, height: 42, alignment: .leading)
        .pixelFrame(fill: skin.slot, border: skin.slot)
        .padding(3)
    }
}

#Preview("Stats") {
    EverySkin {
        TodayActivitySection(model: presentToday(previewState().today)).frame(width: 270)
    }
}

#Preview("Empty states") {
    EverySkin {
        VStack(alignment: .leading, spacing: 15) {
            TodayActivitySection(model: .loading)
            TodayActivitySection(model: .noActivity)
            TodayActivitySection(model: .noLogs)
            TodayActivitySection(model: .unreadable)
        }
        .frame(width: 270)
    }
}
