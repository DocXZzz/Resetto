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

public func presentBanner(_ banner: Banner) -> BannerModel {
    switch banner {
    case .formatChanged:
        return BannerModel(
            symbol: "exclamationmark.triangle.fill", tint: .orange, title: "Usage data format changed",
            message: "Claude Code's usage data changed. Resetto needs an update.", showsRetry: false)

    case .cliFailed(let status):
        // 124 is what the process runner reports for a timeout.
        let message = status == 124
            ? "Claude Code took too long to answer. Try again."
            : "Claude Code couldn't read your usage (error \(status)). Try again."
        return BannerModel(
            symbol: "exclamationmark.triangle.fill", tint: .orange, title: "Couldn't update usage",
            message: message, showsRetry: true)
    }
}

public struct SignedOutModel: Equatable, Sendable {
    public var symbol: String
    public var title: String
    /// Inline markdown: `code` spans mark text shown in a monospaced font.
    public var message: String
    /// Same markdown; a second, quieter line.
    public var detail: String?
}

public func presentSignedOut(_ problem: SignInProblem) -> SignedOutModel {
    switch problem {
    case .notSignedIn:
        SignedOutModel(
            symbol: UsageSymbol.signedOut, title: "Sign in to Claude Code",
            message: "Run `claude` in Terminal and log in, then try again.", detail: nil)
    case .cliNotFound:
        SignedOutModel(
            symbol: UsageSymbol.cliMissing, title: "Claude Code command not found",
            message: "Resetto reads your usage through the Claude Code command-line tool. Install it, then try again.",
            detail: "Looks in `~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin` and `/usr/local/bin`.")
    }
}
