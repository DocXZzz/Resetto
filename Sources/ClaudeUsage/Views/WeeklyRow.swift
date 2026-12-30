import SwiftUI
import UsageCore

struct WeeklyRow: View {
    let model: LimitRowModel
    let theme: ThemeID

    @Environment(\.skin) private var skin

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Long locales and 12-hour clocks: the second line gets a line of its own.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .bottom, spacing: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        title
                        detail
                    }
                    Spacer(minLength: 9)
                    percent
                }
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .bottom, spacing: 0) {
                        title
                        Spacer(minLength: 9)
                        percent
                    }
                    detail.fixedSize(horizontal: false, vertical: true)
                }
            }
            switch model.showsItems {
            case .shown:
                WeeklyItemsRow(theme: theme, used: model.used ?? 0).padding(.top, 9)
            case .spaceOnly:
                WeeklyItemsRow(theme: theme, used: 0).padding(.top, 9).hidden()
            case .hidden:
                EmptyView()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Weekly, 7-day limit")
        .accessibilityValue(model.accessibilityValue)
    }

    private var title: some View {
        HStack(alignment: .top, spacing: 6) {
            Text(model.title).pixelText(bold: true)
            if let word = model.word, let icon = model.severity?.icon {
                PixelIconView(rows: icon.rows, tint: .cream)
                Text(word).pixelText()
            }
        }
        .foregroundStyle(Color(PixelColor.cream))
    }

    private var detail: some View {
        Text(model.detail).pixelText().foregroundStyle(Color(skin.secondary))
    }

    private var percent: some View {
        PixelTotal(value: model.percentText, unit: model.used == nil ? nil : "used")
    }
}

#Preview("Weekly states") {
    EverySkin {
        VStack(alignment: .leading, spacing: 15) {
            ForEach([18.0, 82, 94, 103], id: \.self) {
                WeeklyRow(model: previewRows(weekly: $0).weekly, theme: .potion)
            }
            WeeklyRow(
                model: presentRows(AppState(), now: Date(), locale: .current, timeZone: .current).weekly,
                theme: .potion)
            WeeklyRow(
                model: presentRows(
                    AppState(attempted: true), now: Date(), locale: .current, timeZone: .current).weekly,
                theme: .potion)
            ForEach(["th_TH", "en_US"], id: \.self) {
                WeeklyRow(
                    model: presentRows(
                        previewState(weekly: 100), now: Date(), locale: Locale(identifier: $0),
                        timeZone: .current).weekly,
                    theme: .potion)
            }
        }
        .frame(width: 270)
    }
}

@MainActor
func previewRows(session: Double = 42, weekly: Double = 18) -> (session: SessionStatusModel, weekly: LimitRowModel) {
    presentRows(previewState(session: session, weekly: weekly), now: Date(), locale: .current, timeZone: .current)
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
