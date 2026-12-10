import SwiftUI
import UsageCore

struct StatusBanner: View {
    let model: BannerModel
    let retry: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: model.symbol)
                .font(.body)
                .foregroundStyle(model.tint == .orange ? Color.orange : Color.secondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(model.title).font(.subheadline.weight(.semibold))
                Text(model.message).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if model.showsRetry {
                Button("Retry", action: retry).controlSize(.small)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(.quaternary))
        .accessibilityElement(children: .contain)
    }
}

#Preview("Banners") {
    let now = Date()
    let banners: [(Banner, UsageCore.Issue?)] = [
        (.stale(lastSuccess: now.addingTimeInterval(-25 * 60)), nil),
        (.offline(since: now.addingTimeInterval(-600)), .offline),
        (.formatChanged, .formatChanged),
        (.error(status: 503, since: now.addingTimeInterval(-600)), .server(status: 503)),
        (.error(status: nil, since: nil), .rateLimited),
    ]
    VStack(spacing: 8) {
        ForEach(banners.indices, id: \.self) { index in
            StatusBanner(
                model: presentBanner(
                    banners[index].0, issue: banners[index].1, retryAt: now.addingTimeInterval(240),
                    now: now, locale: .current, timeZone: .current),
                retry: {})
        }
    }
    .padding().frame(width: 300)
}
