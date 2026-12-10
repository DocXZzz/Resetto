import Foundation
import Testing
@testable import UsageCore

/// Calendar: Gregorian, Asia/Bangkok. now = 2026-12-10T05:00:00Z = 12:00 local.
/// Local midnight = 2026-12-09T17:00:00Z.
private let bangkok = TimeZone(identifier: "Asia/Bangkok")!
private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = bangkok
    return c
}()
private let now = ISO8601DateFormatter().date(from: "2026-12-10T05:00:00Z")!

private func entry(
    id: String? = "msg_1", request: String? = "req_1", at timestamp: String = "2026-12-10T03:00:00.000Z",
    input: Int = 10, output: Int = 20, cacheCreation: Int = 30, cacheRead: Int = 40,
    type: String = "assistant", usage: Bool = true
) -> String {
    var fields = [#""type":"\#(type)""#, #""timestamp":"\#(timestamp)""#]
    if let request { fields.append(#""requestId":"\#(request)""#) }
    var message: [String] = []
    if let id { message.append(#""id":"\#(id)""#) }
    if usage {
        message.append(
            #""usage":{"input_tokens":\#(input),"output_tokens":\#(output),"cache_creation_input_tokens":\#(cacheCreation),"cache_read_input_tokens":\#(cacheRead),"service_tier":"standard"}"#
        )
    }
    fields.append(#""message":{\#(message.joined(separator: ","))}"#)
    return "{" + fields.joined(separator: ",") + "}"
}

/// A temporary logs root, removed when the value is dropped by the test.
private final class TempRoot {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appendingPathComponent("logscanner-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        try? FileManager.default.removeItem(at: url)
    }

    @discardableResult
    func write(_ relative: String, lines: [String], modified: Date = now, terminator: String = "\n") throws -> URL {
        let file = url.appendingPathComponent(relative)
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try (lines.joined(separator: "\n") + terminator).write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        return file
    }

    func scan() -> TodayScanResult {
        LogScanner(root: url, calendar: calendar).scan(now: now)
    }
}

private func stats(_ result: TodayScanResult) throws -> TodayStats {
    guard case .stats(let value) = result else {
        throw ScanTestError.notStats(result)
    }
    return value
}

private enum ScanTestError: Error { case notStats(TodayScanResult) }

@Suite struct LogScannerTests {
    @Test func symlinkedRootIsFollowed() throws {
        let real = try TempRoot()
        try real.write("a/x.jsonl", lines: [entry()])
        let link = FileManager.default.temporaryDirectory
            .appendingPathComponent("logscanner-link-\(UUID().uuidString)")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real.url)
        defer { try? FileManager.default.removeItem(at: link) }
        let result = LogScanner(root: link, calendar: calendar).scan(now: now)
        #expect(try stats(result).messages == 1)
    }

    @Test func sumsEntriesAcrossNestedFiles() throws {
        let root = try TempRoot()
        try root.write("a/x.jsonl", lines: [
            entry(id: "m1", request: "r1", input: 1, output: 2, cacheCreation: 3, cacheRead: 4),
            entry(id: "m2", request: "r2", input: 10, output: 20, cacheCreation: 30, cacheRead: 40),
        ])
        try root.write("a/sub/y.jsonl", lines: [
            entry(id: "m3", request: "r3", input: 100, output: 200, cacheCreation: 300, cacheRead: 400),
        ])
        let s = try stats(root.scan())
        #expect(s.messages == 3)
        #expect(s.input == 111)
        #expect(s.output == 222)
        #expect(s.cacheCreation == 333)
        #expect(s.cacheRead == 444)
        #expect(s.headlineTokens == 333)
        #expect(s.cacheTokens == 777)
    }

    @Test func identicalEntryRepeatedIsCountedOnce() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(), entry()])
        try root.write("y.jsonl", lines: [entry()])
        let s = try stats(root.scan())
        #expect(s.messages == 1)
        #expect(s.output == 20)
    }

    @Test func streamedEntryKeepsLargestOutput() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(output: 3), entry(output: 391), entry(output: 50)])
        let s = try stats(root.scan())
        #expect(s.messages == 1)
        #expect(s.output == 391)
        #expect(s.input == 10)
    }

    @Test func entryWithoutRequestIdIsCounted() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(request: nil)])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func entriesWithoutMessageIdAreEachCounted() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(id: nil, request: nil), entry(id: nil, request: nil)])
        #expect(try stats(root.scan()).messages == 2)
    }

    @Test func sameMessageIdWithDifferentRequestIdsAreDistinct() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(id: "m", request: "r1"), entry(id: "m", request: "r2")])
        #expect(try stats(root.scan()).messages == 2)
    }

    @Test func localMidnightBoundary() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [
            entry(id: "before", at: "2026-12-09T16:59:59.000Z"),
            entry(id: "at", at: "2026-12-09T17:00:00.000Z"),
        ])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func entriesAfterNowAreIgnored() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [
            entry(id: "future", at: "2026-12-10T05:00:01.000Z"),
            entry(id: "now", at: "2026-12-10T05:00:00.000Z"),
        ])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func timestampWithoutFractionalSecondsIsAccepted() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(at: "2026-12-10T03:00:00Z")])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func nonAssistantAndUsagelessLinesAreIgnored() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [
            entry(id: "u", type: "user"),
            entry(id: "nousage", usage: false),
            entry(id: "ok"),
        ])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func truncatedLastLineAndGarbageAreSkipped() throws {
        let root = try TempRoot()
        let good = entry(id: "good")
        let half = String(entry(id: "half").dropLast(25))
        try root.write("x.jsonl", lines: [good, "not json", half], terminator: "")
        let s = try stats(root.scan())
        #expect(s.messages == 1)
        #expect(s.output == 20)
    }

    @Test func fileOlderThanTodayIsSkipped() throws {
        let root = try TempRoot()
        let yesterday = now.addingTimeInterval(-86_400)
        try root.write("old.jsonl", lines: [entry(id: "stale-file")], modified: yesterday)
        try root.write("new.jsonl", lines: [entry(id: "fresh-file")])
        #expect(try stats(root.scan()).messages == 1)
    }

    @Test func emptyRootMeansNoLogs() throws {
        let root = try TempRoot()
        #expect(root.scan() == .noLogs)
    }

    @Test func missingRootMeansNoLogs() {
        let missing = FileManager.default.temporaryDirectory
            .appendingPathComponent("does-not-exist-\(UUID().uuidString)")
        #expect(LogScanner(root: missing, calendar: calendar).scan(now: now) == .noLogs)
    }

    @Test func onlyNonJsonlFilesMeansNoLogs() throws {
        let root = try TempRoot()
        try root.write("notes.txt", lines: ["hello"])
        #expect(root.scan() == .noLogs)
    }

    @Test func unreadableRootMeansUnreadable() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry()])
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: root.url.path)
        #expect(root.scan() == .unreadable)
    }

    @Test func logsPresentButNothingTodayGivesZeroStats() throws {
        let root = try TempRoot()
        try root.write("x.jsonl", lines: [entry(at: "2026-12-01T03:00:00.000Z")])
        #expect(root.scan() == .stats(TodayStats()))
    }

    @Test func oldFilesOnlyStillCountAsLogsPresent() throws {
        let root = try TempRoot()
        try root.write("old.jsonl", lines: [entry()], modified: now.addingTimeInterval(-3 * 86_400))
        #expect(root.scan() == .stats(TodayStats()))
    }

    @Test func rescanAfterMidnightStartsFromZero() throws {
        let root = try TempRoot()
        let nextDay = ISO8601DateFormatter().date(from: "2026-12-10T17:30:00Z")!  // 00:30 local on the 11th
        try root.write("x.jsonl", lines: [entry(at: "2026-12-10T03:00:00.000Z")], modified: now)
        let scanner = LogScanner(root: root.url, calendar: calendar)
        #expect(try stats(scanner.scan(now: now)).messages == 1)
        let afterMidnight = try stats(scanner.scan(now: nextDay))
        #expect(afterMidnight == TodayStats())
    }
}
