import Foundation

/// Reads the usage numbers Claude Code caches in `~/.claude.json`. That file also holds the
/// user's email and name, so only the two keys below are decoded and nothing is logged.
public struct UsageCache: Sendable {
    private let load: @Sendable () -> Data?
    private let retryDelay: Duration

    /// `load` returns nil when there is no file; unreadable content reads as invalid JSON.
    public init(load: @escaping @Sendable () -> Data?, retryDelay: Duration = .milliseconds(200)) {
        self.load = load
        self.retryDelay = retryDelay
    }

    public init(
        file: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".claude.json"),
        retryDelay: Duration = .milliseconds(200)
    ) {
        // Not CLAUDE_CONFIG_DIR: an app opened from Finder never sees shell variables, and the
        // CLI runs with a clean environment, so reader and CLI could disagree.
        self.init(
            load: {
                guard FileManager.default.fileExists(atPath: file.path) else { return nil }
                return (try? Data(contentsOf: file)) ?? Data()
            },
            retryDelay: retryDelay)
    }

    public func read() async throws(UsageFetchError) -> UsageSnapshot {
        guard let data = load() else { throw .signIn(.notSignedIn) }
        // Claude Code may be mid-write: read again once before giving up.
        if let root = try? JSONDecoder().decode(Root.self, from: data) { return try snapshot(root) }
        try? await Task.sleep(for: retryDelay)
        guard let data = load() else { throw .signIn(.notSignedIn) }
        guard let root = try? JSONDecoder().decode(Root.self, from: data) else { throw .formatChanged }
        return try snapshot(root)
    }

    private func snapshot(_ root: Root) throws(UsageFetchError) -> UsageSnapshot {
        guard let cached = root.cachedUsageUtilization,
              let uuid = root.oauthAccount?.accountUuid, cached.accountUuid == uuid
        else { throw .signIn(.notSignedIn) }
        return try UsageResponseParser.snapshot(
            cached.utilization, fetchedAt: Date(timeIntervalSince1970: cached.fetchedAtMs / 1000))
    }

    private struct Root: Decodable {
        var oauthAccount: Account?
        var cachedUsageUtilization: Cached?

        struct Account: Decodable { var accountUuid: String? }

        struct Cached: Decodable {
            var accountUuid: String?
            var fetchedAtMs: Double
            var utilization: UsageResponseParser.RawResponse?
        }
    }
}
