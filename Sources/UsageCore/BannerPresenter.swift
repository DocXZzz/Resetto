import Foundation

public enum BannerTint: Equatable, Sendable {
    case orange, secondary
}

public struct BannerModel: Equatable, Sendable {
    public var symbol: String
    public var tint: BannerTint
    public var title: String
    public var message: String
    public var showsRetry: Bool

    public init(symbol: String, tint: BannerTint, title: String, message: String, showsRetry: Bool) {
        self.symbol = symbol
        self.tint = tint
        self.title = title
        self.message = message
        self.showsRetry = showsRetry
    }
}

/// `issue` tells rate limiting from a network error (both arrive as `.error(status: nil, ...)`).
/// `retryAt` is when the next automatic fetch is due (`RefreshSchedule.nextDue(policy:)`).
public func presentBanner(
    _ banner: Banner, issue: Issue?, retryAt: Date?, now: Date, locale: Locale, timeZone: TimeZone
) -> BannerModel {
    func clock(_ date: Date) -> String { UsageFormat.clock(date, locale: locale, timeZone: timeZone) }

    switch banner {
    case .stale(let lastSuccess):
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let updated = UsageFormat.updated(
            lastSuccess: lastSuccess, attempted: true, now: now, calendar: calendar, locale: locale)
        let tail = updated.hasPrefix("Updated ") ? String(updated.dropFirst("Updated ".count)) : updated
        return BannerModel(
            symbol: "clock.badge.exclamationmark", tint: .orange, title: "Data may be out of date",
            message: "Last updated \(tail).", showsRetry: true)

    case .offline(let since):
        let message = since.map { "Showing usage from \(clock($0)). Updates when you're back online." }
            ?? "Updates when you're back online."
        return BannerModel(
            symbol: "wifi.slash", tint: .secondary, title: "You're offline",
            message: message, showsRetry: false)

    case .formatChanged:
        return BannerModel(
            symbol: "exclamationmark.triangle.fill", tint: .orange, title: "Usage data format changed",
            message: "The usage service changed. This app needs an update.", showsRetry: false)

    case .error(let status, let since):
        let showing = since.map { " Showing data from \(clock($0))." } ?? ""
        let message: String
        if let status {
            message = "Server error (\(status))." + showing
        } else if issue == .rateLimited {
            if let retryAt, retryAt > now {
                let minutes = max(1, Int((retryAt.timeIntervalSince(now) / 60).rounded(.up)))
                message = "Too many requests. Trying again in \(minutes) min."
            } else {
                message = "Too many requests. Trying again soon."
            }
        } else {
            message = "Network error." + showing
        }
        return BannerModel(
            symbol: "exclamationmark.triangle.fill", tint: .orange, title: "Couldn't update usage",
            message: message, showsRetry: true)
    }
}

public struct SignedOutModel: Equatable, Sendable {
    public var title: String
    /// Inline markdown: `code` spans mark text shown in a monospaced font.
    public var message: String
}

public func presentSignedOut(_ problem: SignInProblem) -> SignedOutModel {
    switch problem {
    case .notSignedIn:
        SignedOutModel(
            title: "Not signed in to Claude Code",
            message: "Run `claude` in Terminal and sign in, then try again.")
    case .keychainDenied:
        SignedOutModel(
            title: "Keychain access needed",
            message: "Allow claude_usage to read the \"Claude Code-credentials\" item when macOS asks. Choose Always Allow to skip the prompt next time.")
    case .expired:
        SignedOutModel(
            title: "Claude Code sign-in expired",
            message: "Couldn't renew it automatically. Run `claude` in Terminal to sign in again (install Claude Code first if needed), then try again.")
    }
}
