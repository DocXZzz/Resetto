import Foundation

/// Connects and disconnects Resetto's status line in `~/.claude/settings.json`. Only the
/// `statusLine` key is ever touched, and only when it is absent or already Resetto's.
public struct ClaudeSettingsInstaller: Sendable {
    public enum Status: Equatable, Sendable {
        case notConnected, connected
        /// Our entry points at another path: the app was moved since.
        case moved
        /// The user already has a status line of their own.
        case foreign
        case invalidJSON
    }

    public enum Failure: Error, Equatable, Sendable {
        case invalidJSON, foreign, translocated, writeFailed
    }

    private static let executable = "/Contents/MacOS/Resetto"
    private static let flag = " --statusline"

    private let settingsFile: URL
    private let appPath: String

    public init(
        settingsFile: URL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent(".claude/settings.json"),
        appPath: String = Bundle.main.bundlePath
    ) {
        self.settingsFile = settingsFile
        self.appPath = appPath
    }

    /// Single-quoted for the shell Claude Code runs it in.
    public var command: String {
        "'" + appPath.replacingOccurrences(of: "'", with: "'\\''") + Self.executable + "'" + Self.flag
    }

    /// An app opened from a quarantined download runs from a random path that later vanishes.
    public var isTranslocated: Bool { appPath.contains("/AppTranslocation/") }

    public func status() -> Status {
        guard let settings = try? load() else { return .invalidJSON }
        return status(of: settings)
    }

    public func connect() throws(Failure) {
        var settings = try loadOrThrow()
        switch status(of: settings) {
        case .foreign: throw .foreign
        case .invalidJSON: throw .invalidJSON
        case .connected: return
        case .notConnected, .moved: break
        }
        if isTranslocated { throw .translocated }
        settings["statusLine"] = ["type": "command", "command": command, "padding": 0] as [String: Any]
        try save(settings)
    }

    /// Matches our entry by its suffix, not the current path, so a moved app can disconnect.
    public func disconnect() throws(Failure) {
        var settings = try loadOrThrow()
        switch status(of: settings) {
        case .connected, .moved:
            settings.removeValue(forKey: "statusLine")
            try save(settings)
        case .notConnected, .foreign, .invalidJSON:
            return
        }
    }

    private func status(of settings: [String: Any]) -> Status {
        guard let line = settings["statusLine"], !(line is NSNull) else { return .notConnected }
        guard let existing = (line as? [String: Any])?["command"] as? String,
              existing.hasPrefix("'"), existing.hasSuffix(Self.executable + "'" + Self.flag)
        else { return .foreign }
        return existing == command ? .connected : .moved
    }

    /// An absent file is an empty settings object; anything unreadable is an error.
    private func load() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: settingsFile.path) else { return [:] }
        let data = try Data(contentsOf: settingsFile)
        guard let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw CocoaError(.propertyListReadCorrupt)
        }
        return object
    }

    private func loadOrThrow() throws(Failure) -> [String: Any] {
        do { return try load() } catch { throw .invalidJSON }
    }

    /// Keeps the first copy of the file as `settings.json.resetto-backup` (real bytes, never a
    /// link) and writes through a symlinked `settings.json` instead of replacing the link.
    /// shortcut: keys are rewritten sorted and pretty-printed, so the file's own layout is
    /// not kept; the backup holds the exact original bytes.
    private func save(_ settings: [String: Any]) throws(Failure) {
        let fileManager = FileManager.default
        let target = settingsFile.resolvingSymlinksInPath()
        do {
            try fileManager.createDirectory(
                at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            let backup = settingsFile.appendingPathExtension("resetto-backup")
            if fileManager.fileExists(atPath: target.path), !fileManager.fileExists(atPath: backup.path) {
                // Keep the source's mode: settings.json may hold secrets in its env block.
                let mode = try fileManager.attributesOfItem(atPath: target.path)[.posixPermissions] ?? 0o600
                guard fileManager.createFile(
                    atPath: backup.path, contents: try Data(contentsOf: target),
                    attributes: [.posixPermissions: mode])
                else { throw CocoaError(.fileWriteUnknown) }
            }
            let data = try JSONSerialization.data(
                withJSONObject: settings, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
            try data.write(to: target, options: .atomic)
        } catch {
            throw .writeFailed
        }
    }
}
