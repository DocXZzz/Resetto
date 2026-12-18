import Foundation

public enum SignInProblem: Equatable, Sendable {
    case notSignedIn, cliNotFound
}

public enum UsageFetchError: Error, Equatable, Sendable {
    case signIn(SignInProblem)
    case formatChanged
    case cliFailed(status: Int)
}

/// Asks Claude Code to refresh its own usage cache, then reads that cache. Resetto never
/// holds a credential and never opens a network connection.
public struct UsageClient: Sendable {
    private let cli: ClaudeCLI
    private let cache: UsageCache

    public init(cli: ClaudeCLI, cache: UsageCache) {
        self.cli = cli
        self.cache = cache
    }

    public func fetch() async throws(UsageFetchError) -> UsageSnapshot {
        try await cli.runUsage()
        return try await cache.read()
    }
}
