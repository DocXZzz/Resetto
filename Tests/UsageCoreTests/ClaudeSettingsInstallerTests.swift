import Foundation
import Testing
@testable import UsageCore

private let app = "/Applications/Resetto.app"
private let command = "'/Applications/Resetto.app/Contents/MacOS/Resetto' --statusline"

private struct Sandbox {
    let dir: URL
    var file: URL { dir.appendingPathComponent("claude/settings.json") }
    var backup: URL { dir.appendingPathComponent("claude/settings.json.resetto-backup") }

    init() throws {
        dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("resetto-settings-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    func write(_ text: String) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    func installer(app path: String = app) -> ClaudeSettingsInstaller {
        ClaudeSettingsInstaller(settingsFile: file, appPath: path)
    }

    func json() throws -> [String: Any] {
        try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
    }

    func remove() { try? FileManager.default.removeItem(at: dir) }
}

private let userSettings = #"""
{"theme": "dark", "permissions": {"allow": ["Bash(ls:*)"], "deny": []}, "cleanupPeriodDays": 30,
 "env": {"A": "https://example.com/x"}, "verbose": true, "name": "café"}
"""#

@Suite struct ClaudeSettingsInstallerTests {
    @Test func missingFileCountsAsNotConnectedAndConnectCreatesIt() throws {
        let box = try Sandbox()
        defer { box.remove() }
        #expect(box.installer().status() == .notConnected)
        try box.installer().connect()
        let line = try #require(try box.json()["statusLine"] as? [String: Any])
        #expect(line["type"] as? String == "command")
        #expect(line["command"] as? String == command)
        #expect(line["padding"] as? Int == 0)
        #expect(box.installer().status() == .connected)
        #expect(!FileManager.default.fileExists(atPath: box.backup.path))
    }

    @Test func connectKeepsEveryOtherKeyAndBacksUpFirst() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(userSettings)
        let original = try Data(contentsOf: box.file)
        try box.installer().connect()
        #expect(try Data(contentsOf: box.backup) == original)
        var json = try box.json()
        #expect(json.removeValue(forKey: "statusLine") != nil)
        let expected = try #require(try JSONSerialization.jsonObject(with: original) as? [String: Any])
        #expect(NSDictionary(dictionary: json).isEqual(to: expected))
        #expect(!String(decoding: try Data(contentsOf: box.file), as: UTF8.self).contains("\\/"))
    }

    @Test func disconnectRemovesOnlyOurEntry() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(userSettings)
        try box.installer().connect()
        try box.installer().disconnect()
        // The first backup stays: it holds the file as the user had it.
        #expect(try Data(contentsOf: box.backup) == Data(userSettings.utf8))
        let json = try box.json()
        #expect(json["statusLine"] == nil)
        let expected = try #require(try JSONSerialization.jsonObject(with: Data(userSettings.utf8)) as? [String: Any])
        #expect(NSDictionary(dictionary: json).isEqual(to: expected))
        #expect(box.installer().status() == .notConnected)
    }

    @Test func foreignStatusLineIsNeverOverwritten() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(#"{"statusLine": {"type": "command", "command": "~/bin/mine.sh"}, "theme": "dark"}"#)
        let original = try Data(contentsOf: box.file)
        #expect(box.installer().status() == .foreign)
        #expect(throws: ClaudeSettingsInstaller.Failure.foreign) { try box.installer().connect() }
        try box.installer().disconnect()
        #expect(try Data(contentsOf: box.file) == original)
        #expect(!FileManager.default.fileExists(atPath: box.backup.path))
    }

    @Test(arguments: ["{ not json", "", "[1, 2]", #""text""#])
    func invalidJSONTouchesNothing(text: String) throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(text)
        let original = try Data(contentsOf: box.file)
        #expect(box.installer().status() == .invalidJSON)
        #expect(throws: ClaudeSettingsInstaller.Failure.invalidJSON) { try box.installer().connect() }
        #expect(throws: ClaudeSettingsInstaller.Failure.invalidJSON) { try box.installer().disconnect() }
        #expect(try Data(contentsOf: box.file) == original)
        #expect(!FileManager.default.fileExists(atPath: box.backup.path))
    }

    @Test func pathWithSpacesAndQuotesIsQuoted() throws {
        let box = try Sandbox()
        defer { box.remove() }
        let odd = "/Users/me/My Apps/it's/Resetto.app"
        try box.installer(app: odd).connect()
        let line = try #require(try box.json()["statusLine"] as? [String: Any])
        #expect(line["command"] as? String
            == #"'/Users/me/My Apps/it'\''s/Resetto.app/Contents/MacOS/Resetto' --statusline"#)
        #expect(box.installer(app: odd).status() == .connected)
        #expect(box.installer(app: odd).command == line["command"] as? String)
    }

    @Test func translocatedAppRefusesAndLeavesTheFileAlone() throws {
        let box = try Sandbox()
        defer { box.remove() }
        let moved = "/private/var/folders/ab/xyz/AppTranslocation/1234/d/Resetto.app"
        #expect(box.installer(app: moved).isTranslocated)
        #expect(!box.installer().isTranslocated)
        #expect(throws: ClaudeSettingsInstaller.Failure.translocated) { try box.installer(app: moved).connect() }
        #expect(!FileManager.default.fileExists(atPath: box.file.path))
        try box.write(userSettings)
        let original = try Data(contentsOf: box.file)
        #expect(throws: ClaudeSettingsInstaller.Failure.translocated) { try box.installer(app: moved).connect() }
        #expect(try Data(contentsOf: box.file) == original)
        #expect(!FileManager.default.fileExists(atPath: box.backup.path))
    }

    @Test func movedAppIsDetectedReconnectedAndDisconnectedBySuffix() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.installer(app: "/Users/me/Downloads/Resetto.app").connect()
        #expect(box.installer().status() == .moved)
        try box.installer().connect()
        #expect(box.installer().status() == .connected)
        let line = try #require(try box.json()["statusLine"] as? [String: Any])
        #expect(line["command"] as? String == command)

        try box.installer(app: "/Users/me/Elsewhere/Resetto.app").connect()
        #expect(box.installer().status() == .moved)
        try box.installer().disconnect()
        #expect(try box.json()["statusLine"] == nil)
    }

    @Test func connectingTwiceChangesNothing() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(userSettings)
        try box.installer().connect()
        let first = try Data(contentsOf: box.file)
        try box.installer().connect()
        #expect(try Data(contentsOf: box.file) == first)
    }

    @Test func theFirstBackupSurvivesLaterChanges() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(userSettings)
        try box.installer().connect()
        try box.installer(app: "/Users/me/Elsewhere/Resetto.app").connect()
        try box.installer().connect()
        try box.installer().disconnect()
        #expect(try Data(contentsOf: box.backup) == Data(userSettings.utf8))
    }

    @Test func theBackupKeepsThePrivateFileMode() throws {
        let box = try Sandbox()
        defer { box.remove() }
        try box.write(userSettings)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: box.file.path)
        try box.installer().connect()
        let mode = try FileManager.default.attributesOfItem(atPath: box.backup.path)[.posixPermissions] as? Int
        #expect(mode == 0o600)
    }

    @Test func aSymlinkedSettingsFileStaysASymlinkAndTheBackupIsARealCopy() throws {
        let box = try Sandbox()
        defer { box.remove() }
        let realDir = box.dir.appendingPathComponent("dotfiles", isDirectory: true)
        try FileManager.default.createDirectory(at: realDir, withIntermediateDirectories: true)
        let real = realDir.appendingPathComponent("settings.json")
        try Data(userSettings.utf8).write(to: real)
        try FileManager.default.createDirectory(
            at: box.file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: box.file, withDestinationURL: real)

        try box.installer().connect()

        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: box.file.path)) != nil)
        let written = try #require(try JSONSerialization.jsonObject(with: Data(contentsOf: real)) as? [String: Any])
        #expect(written["statusLine"] != nil)
        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: box.backup.path)) == nil)
        #expect(try Data(contentsOf: box.backup) == Data(userSettings.utf8))
        try box.installer().disconnect()
        #expect((try? FileManager.default.destinationOfSymbolicLink(atPath: box.file.path)) != nil)
        #expect(try JSONSerialization.jsonObject(with: Data(contentsOf: real)) is [String: Any])
    }
}
