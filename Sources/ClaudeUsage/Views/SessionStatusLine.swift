import SwiftUI
import UsageCore

struct SessionStatusLine: View {
    let model: SessionStatusModel

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                title
                detail
                Spacer(minLength: 8)
                trailing
            }
            // Long locales and 12-hour clocks: the detail gets its own line.
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    title
                    Spacer(minLength: 8)
                    trailing
                }
                detail
            }
        }
        // The scene above already speaks the session value.
        .accessibilityHidden(true)
    }

    private var title: some View {
        Text("Session").font(.headline)
    }

    private var detail: some View {
        Text(model.detail).font(.subheadline).foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var trailing: some View {
        if let word = model.trailing {
            if let severity = model.severity, let symbol = severity.symbolName {
                HStack(spacing: 4) {
                    Image(systemName: symbol)
                        .font(.subheadline)
                        .foregroundStyle(severity.tint)
                    Text(word).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                }
            } else {
                Text(word).font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }
}

#Preview("Session states") {
    let rows = [
        previewRows(session: 42).session, previewRows(session: 78).session,
        previewRows(session: 93).session, previewRows(session: 103).session,
        presentRows(AppState(), now: Date(), locale: .current, timeZone: .current).session,
    ]
    VStack(alignment: .leading, spacing: 12) {
        ForEach(rows.indices, id: \.self) { SessionStatusLine(model: rows[$0]) }
    }
    .padding(.horizontal, 14).padding(.vertical, 12).frame(width: 300)
}

#Preview("Longest detail, en_US") {
    let now = Date()
    let state = previewState(session: 0)
    let notStarted = presentRows(
        AppState(
            snapshot: UsageSnapshot(
                session: LimitWindow(utilization: 0, resetsAt: nil), weekly: nil, fetchedAt: now),
            lastSuccess: now, attempted: true),
        now: now, locale: Locale(identifier: "en_US"), timeZone: .current).session
    let twelveHour = presentRows(
        state, now: now, locale: Locale(identifier: "en_US"), timeZone: .current).session
    let widest = SessionStatusModel(
        detail: notStarted.detail, trailing: "Limit reached", severity: .limit,
        accessibilityValue: "")
    VStack(alignment: .leading, spacing: 12) {
        SessionStatusLine(model: notStarted)
        SessionStatusLine(model: twelveHour)
        SessionStatusLine(model: widest)
    }
    .padding(.horizontal, 14).padding(.vertical, 12).frame(width: 300)
}
