import Foundation
import Testing
@testable import UsageCore

private let now = Date(timeIntervalSince1970: 1_797_300_000)

private func tempFile() throws -> (file: URL, dir: URL) {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("resetto-bridge-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return (dir.appendingPathComponent("statusline.json"), dir)
}

private func payload(_ rateLimits: String) -> Data {
    Data(#"{"session_id": "s", "cwd": "/Users/me/secret-project", "transcript_path": "/Users/me/t.jsonl", "rate_limits": \#(rateLimits)}"#.utf8)
}

@Suite struct StatuslineBridgeTests {
    @Test func okFixtureWritesBothWindowsAndPrintsALabel() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        let label = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        #expect(label == "5h 59% · 7d 77%")
        let reading = try #require(StatuslineBridge.read(file: file))
        #expect(reading.session == LimitWindow(utilization: 59, resetsAt: Date(timeIntervalSince1970: 1_797_333_000)))
        #expect(reading.weekly == LimitWindow(utilization: 77, resetsAt: Date(timeIntervalSince1970: 1_797_433_200)))
        #expect(reading.at == now)
    }

    @Test func payloadWithoutRateLimitsLeavesTheFileAlone() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        let input = try Fixtures.data("statusline-no-limits")
        #expect(StatuslineBridge.run(input: input, file: file, now: now) == "")
        #expect(!FileManager.default.fileExists(atPath: file.path))
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        let before = try Data(contentsOf: file)
        _ = StatuslineBridge.run(input: input, file: file, now: now.addingTimeInterval(60))
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func aMissingWindowIsNeverMergedBackFromTheOldFile() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        let label = StatuslineBridge.run(
            input: payload(#"{"five_hour": {"used_percentage": 61, "resets_at": 1797333000}}"#),
            file: file, now: now.addingTimeInterval(30))
        #expect(label == "5h 61%")
        let reading = try #require(StatuslineBridge.read(file: file))
        #expect(reading.session?.utilization == 61)
        #expect(reading.weekly == nil)
    }

    @Test(arguments: ["", "not json", #"{"rate_limits": "oops"}"#, #"{"rate_limits": {}}"#, "[1,2]"])
    func garbageWritesNothingAndKeepsTheOldFile(text: String) throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(StatuslineBridge.run(input: Data(text.utf8), file: file, now: now) == "")
        #expect(!FileManager.default.fileExists(atPath: file.path))
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        let before = try Data(contentsOf: file)
        _ = StatuslineBridge.run(input: Data(text.utf8), file: file, now: now.addingTimeInterval(5))
        #expect(try Data(contentsOf: file) == before)
    }

    @Test func percentIsKeptAsUtilizationAndBadWindowsAreDropped() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        _ = StatuslineBridge.run(
            input: payload(#"{"five_hour": {"used_percentage": 0, "resets_at": 1797333000}, "seven_day": {"used_percentage": -4, "resets_at": 1797433200}}"#),
            file: file, now: now)
        let reading = try #require(StatuslineBridge.read(file: file))
        #expect(reading.session?.utilization == 0)
        #expect(reading.weekly == nil)
        _ = StatuslineBridge.run(
            input: payload(#"{"five_hour": {"used_percentage": 12.5}}"#), file: file, now: now)
        #expect(try #require(StatuslineBridge.read(file: file)).session == LimitWindow(utilization: 12.5, resetsAt: nil))
    }

    @Test func writesAtomicallyAndCreatesTheFolder() throws {
        let (_, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent("nested/statusline.json")
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now.addingTimeInterval(1))
        #expect(try FileManager.default.contentsOfDirectory(atPath: file.deletingLastPathComponent().path)
            == ["statusline.json"])
        #expect(try #require(StatuslineBridge.read(file: file)).at == now.addingTimeInterval(1))
    }

    @Test func fileHoldsOnlyTheLimitWindowsAndTheTime() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        _ = StatuslineBridge.run(input: try Fixtures.data("statusline-ok"), file: file, now: now)
        let data = try Data(contentsOf: file)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(root.keys) == ["receivedAt", "rate_limits"])
        let limits = try #require(root["rate_limits"] as? [String: [String: Any]])
        #expect(Set(limits.keys) == ["five_hour", "seven_day"])
        for window in limits.values { #expect(Set(window.keys) == ["used_percentage", "resets_at"]) }
        let text = String(decoding: data, as: UTF8.self)
        for leaked in ["cwd", "/tmp/project", "session_id", "model", "version", "context"] {
            #expect(!text.contains(leaked))
        }
    }

    @Test func readingAMissingOrBrokenFileGivesNil() throws {
        let (file, dir) = try tempFile()
        defer { try? FileManager.default.removeItem(at: dir) }
        #expect(StatuslineBridge.read(file: file) == nil)
        try Data("{".utf8).write(to: file)
        #expect(StatuslineBridge.read(file: file) == nil)
    }
}
