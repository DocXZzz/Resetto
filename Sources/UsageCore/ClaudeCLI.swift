import Foundation

/// Where Resetto keeps its own files.
public enum AppSupport {
    public static func directory(home: String = NSHomeDirectory()) -> URL {
        URL(fileURLWithPath: home, isDirectory: true)
            .appendingPathComponent("Library/Application Support/Resetto", isDirectory: true)
    }
}

/// Runs `claude -p "/usage"`. It costs no tokens; as a side effect Claude Code refreshes
/// `cachedUsageUtilization` in `~/.claude.json`.
public struct ClaudeCLI: Sendable {
    /// `--setting-sources project` keeps the user's hooks out; `--bare` would drop the login.
    public static let arguments: [String] = [
        "-p", "/usage", "--no-session-persistence", "--setting-sources", "project",
    ]

    private let runner: any ProcessRunner
    private let home: String
    private let workingDirectory: URL
    private let isExecutable: @Sendable (String) -> Bool

    /// `workingDirectory` stays empty, so no project settings or hooks can apply.
    public init(
        runner: any ProcessRunner = FoundationProcessRunner(),
        home: String = NSHomeDirectory(),
        workingDirectory: URL? = nil,
        isExecutable: @escaping @Sendable (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) {
        self.runner = runner
        self.home = home
        self.workingDirectory = workingDirectory
            ?? AppSupport.directory(home: home).appendingPathComponent("cli", isDirectory: true)
        self.isExecutable = isExecutable
    }

    /// The native installer comes first so an old system copy cannot shadow it.
    /// Node-manager installs (nvm and the like) are not found.
    public func locate() -> String? {
        [
            "\(home)/.local/bin/claude",
            "\(home)/.claude/local/claude",
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
        ].first(where: isExecutable)
    }

    public func runUsage() async throws(UsageFetchError) {
        guard let cli = locate() else { throw .signIn(.cliNotFound) }
        try? FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
        let environment = [
            "HOME": home,
            "PATH": "/opt/homebrew/bin:/usr/local/bin:\(home)/.local/bin:/usr/bin:/bin:/usr/sbin:/sbin",
            "USER": NSUserName(),
        ]
        // Output is discarded: a lingering grandchild holding the pipes must not hang the call.
        let result = await runner.run(
            cli, Self.arguments, environment: environment,
            currentDirectory: workingDirectory, timeout: 60, captureOutput: false)
        guard result.status == 0 else { throw .cliFailed(status: Int(result.status)) }
    }
}
