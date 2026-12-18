import Foundation
import Testing
@testable import UsageCore

@Suite struct BannerPresenterTests {
    @Test func cliTimeout() {
        let m = presentBanner(.cliFailed(status: 124))
        #expect(m.symbol == "exclamationmark.triangle.fill")
        #expect(m.tint == .orange)
        #expect(m.title == "Couldn't update usage")
        #expect(m.message == "Claude Code took too long to answer. Try again.")
        #expect(m.showsRetry)
    }

    @Test func cliOtherExitShowsTheStatus() {
        let m = presentBanner(.cliFailed(status: 3))
        #expect(m.title == "Couldn't update usage")
        #expect(m.message == "Claude Code couldn't read your usage (error 3). Try again.")
        #expect(m.showsRetry)
    }

    @Test func formatChanged() {
        let m = presentBanner(.formatChanged)
        #expect(m.symbol == "exclamationmark.triangle.fill")
        #expect(m.tint == .orange)
        #expect(m.title == "Usage data format changed")
        #expect(m.message == "Claude Code's usage data changed. Resetto needs an update.")
        #expect(m.showsRetry == false)
    }
}

@Suite struct SignedOutPresenterTests {
    @Test func notSignedIn() {
        let m = presentSignedOut(.notSignedIn)
        #expect(m.symbol == "person.crop.circle.badge.exclamationmark")
        #expect(m.title == "Sign in to Claude Code")
        #expect(m.message == "Run `claude` in Terminal and log in, then try again.")
        #expect(m.detail == nil)
    }

    @Test func cliNotFound() {
        let m = presentSignedOut(.cliNotFound)
        #expect(m.symbol == "terminal")
        #expect(m.title == "Claude Code command not found")
        #expect(m.message == "Resetto reads your usage through the Claude Code command-line tool. Install it, then try again.")
        #expect(m.detail == "Looks in `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin` and `/usr/local/bin`.")
    }
}
