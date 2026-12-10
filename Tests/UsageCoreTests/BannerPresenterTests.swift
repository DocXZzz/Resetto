import Foundation
import Testing
@testable import UsageCore

private let now = ISO8601DateFormatter().date(from: "2026-12-10T14:27:00Z")!
private let since = ISO8601DateFormatter().date(from: "2026-12-10T14:02:00Z")!
private let locale = Locale(identifier: "en_GB")
private let utc = TimeZone(identifier: "UTC")!

private func model(
    _ banner: Banner, issue: UsageCore.Issue? = nil, retryAt: Date? = nil
) -> BannerModel {
    presentBanner(banner, issue: issue, retryAt: retryAt, now: now, locale: locale, timeZone: utc)
}

@Suite struct BannerPresenterTests {
    @Test func staleMinutes() {
        let m = model(.stale(lastSuccess: now.addingTimeInterval(-25 * 60)))
        #expect(m.symbol == "clock.badge.exclamationmark")
        #expect(m.tint == .orange)
        #expect(m.title == "Data may be out of date")
        #expect(m.message == "Last updated 25 min ago.")
        #expect(m.showsRetry)
    }

    @Test func staleOverAnHourUsesClock() {
        let m = model(.stale(lastSuccess: since.addingTimeInterval(-3600)))
        #expect(m.message == "Last updated 13:02.")
    }

    @Test func offlineWithData() {
        let m = model(.offline(since: since))
        #expect(m.symbol == "wifi.slash")
        #expect(m.tint == .secondary)
        #expect(m.title == "You're offline")
        #expect(m.message == "Showing usage from 14:02. Updates when you're back online.")
        #expect(m.showsRetry == false)
    }

    @Test func offlineWithoutData() {
        #expect(model(.offline(since: nil)).message == "Updates when you're back online.")
    }

    @Test func formatChanged() {
        let m = model(.formatChanged)
        #expect(m.title == "Usage data format changed")
        #expect(m.message == "The usage service changed. This app needs an update.")
        #expect(m.showsRetry == false)
    }

    @Test func serverErrorWithData() {
        let m = model(.error(status: 503, since: since), issue: .server(status: 503))
        #expect(m.symbol == "exclamationmark.triangle.fill")
        #expect(m.title == "Couldn't update usage")
        #expect(m.message == "Server error (503). Showing data from 14:02.")
        #expect(m.showsRetry)
    }

    @Test func serverErrorWithoutData() {
        let m = model(.error(status: 503, since: nil), issue: .server(status: 503))
        #expect(m.message == "Server error (503).")
    }

    @Test func rateLimitedRoundsUpMinutes() {
        let m = model(
            .error(status: nil, since: since), issue: .rateLimited,
            retryAt: now.addingTimeInterval(61))
        #expect(m.title == "Couldn't update usage")
        #expect(m.message == "Too many requests. Trying again in 2 min.")
        #expect(m.showsRetry)
    }

    @Test func rateLimitedRetryTimeAlreadyPassed() {
        let m = model(
            .error(status: nil, since: since), issue: .rateLimited,
            retryAt: now.addingTimeInterval(-5))
        #expect(m.message == "Too many requests. Trying again soon.")
    }

    @Test func networkErrorWithAndWithoutData() {
        #expect(model(.error(status: nil, since: since), issue: .network).message
            == "Network error. Showing data from 14:02.")
        #expect(model(.error(status: nil, since: nil), issue: .network).message == "Network error.")
    }
}

@Suite struct SignedOutPresenterTests {
    @Test func notSignedIn() {
        let m = presentSignedOut(.notSignedIn)
        #expect(m.title == "Not signed in to Claude Code")
        #expect(m.message == "Run `claude` in Terminal and sign in, then try again.")
    }

    @Test func keychainDenied() {
        let m = presentSignedOut(.keychainDenied)
        #expect(m.title == "Keychain access needed")
        #expect(m.message.contains("Always Allow"))
    }

    @Test func expiredMentionsInstall() {
        let m = presentSignedOut(.expired)
        #expect(m.title == "Claude Code sign-in expired")
        #expect(m.message.contains("`claude`"))
        #expect(m.message.contains("install"))
    }
}
