import SwiftUI
import UsageCore

struct TodayActivitySection: View {
    let model: TodayModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text("Today").font(.headline)
                Text("Claude Code only").font(.subheadline).foregroundStyle(.secondary)
            }
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today, Claude Code only")
        .accessibilityValue(spokenValue)
        .help("Counts usage from Claude Code logs in ~/.claude/projects. Chats on claude.ai and the desktop app are not included.")
    }

    private var spokenValue: String {
        switch model {
        case .loading: "Loading"
        case .stats(_, _, let accessibility): accessibility
        case .noActivity: "No Claude Code activity today"
        case .noLogs: "No Claude Code logs found"
        case .unreadable: "Can't read Claude Code logs"
        }
    }

    /// The token count (text before " tokens") in semibold.
    private func emphasisedHeadline(_ headline: String) -> AttributedString {
        var text = AttributedString(headline)
        if let end = headline.range(of: " tokens"),
           let range = text.range(of: String(headline[..<end.lowerBound]))
        {
            text[range].font = .body.weight(.semibold)
        }
        return text
    }

    @ViewBuilder
    private var content: some View {
        switch model {
        case .loading:
            Text("—").font(.body).foregroundStyle(.secondary)
        case .stats(let headline, let breakdown, _):
            Text(emphasisedHeadline(headline)).font(.body).monospacedDigit()
            Text(breakdown).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
        case .noActivity:
            Text("No Claude Code activity today").font(.body).foregroundStyle(.secondary)
        case .noLogs:
            Text("No Claude Code logs found").font(.body).foregroundStyle(.secondary)
            Text("Looks in ~/.claude/projects").font(.subheadline).foregroundStyle(.secondary)
        case .unreadable:
            Text("Can't read Claude Code logs").font(.body).foregroundStyle(.secondary)
            Text("Check folder permissions for ~/.claude").font(.subheadline).foregroundStyle(.secondary)
        }
    }
}

#Preview("Stats") {
    TodayActivitySection(model: presentToday(previewState().today)).padding().frame(width: 300)
}

#Preview("Empty states") {
    VStack(alignment: .leading, spacing: 12) {
        TodayActivitySection(model: .loading)
        TodayActivitySection(model: .noActivity)
        TodayActivitySection(model: .noLogs)
        TodayActivitySection(model: .unreadable)
    }
    .padding().frame(width: 300)
}
