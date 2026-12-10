import Foundation

public struct TodayStats: Equatable, Sendable {
    public var input: Int
    public var output: Int
    public var cacheCreation: Int
    public var cacheRead: Int
    public var messages: Int

    public init(input: Int = 0, output: Int = 0, cacheCreation: Int = 0, cacheRead: Int = 0, messages: Int = 0) {
        self.input = input
        self.output = output
        self.cacheCreation = cacheCreation
        self.cacheRead = cacheRead
        self.messages = messages
    }

    public var headlineTokens: Int { input + output }
    public var cacheTokens: Int { cacheCreation + cacheRead }
}

public enum TodayScanResult: Equatable, Sendable {
    case stats(TodayStats)
    case noLogs
    case unreadable
}

/// Counts Claude Code token usage since local midnight from `*.jsonl` logs.
/// Synchronous; call it off the main thread.
public struct LogScanner: Sendable {
    private let root: URL
    private let calendar: Calendar

    public init(root: URL, calendar: Calendar) {
        self.root = root
        self.calendar = calendar
    }

    public func scan(now: Date) -> TodayScanResult {
        let fm = FileManager.default
        let root = self.root.resolvingSymlinksInPath()
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: root.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return .noLogs
        }
        guard (try? fm.contentsOfDirectory(atPath: root.path)) != nil else { return .unreadable }
        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true })
        else {
            return .unreadable
        }

        let startOfDay = calendar.startOfDay(for: now)
        let parser = TimestampParser()
        var foundAnyLog = false
        var byKey: [String: Counts] = [:]
        var unkeyed: [Counts] = []

        for case let url as URL in enumerator where url.pathExtension == "jsonl" {
            let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            foundAnyLog = true
            guard let modified = values?.contentModificationDate, modified >= startOfDay else { continue }
            guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { continue }

            for line in data.split(separator: 0x0A, omittingEmptySubsequences: true) {
                guard line.range(of: Self.usageMarker) != nil,
                      let record = Self.decode(Data(line)),
                      let date = parser.date(from: record.timestamp),
                      date >= startOfDay, date <= now
                else { continue }
                if let key = record.key {
                    if let existing = byKey[key], existing.output >= record.counts.output { continue }
                    byKey[key] = record.counts
                } else {
                    unkeyed.append(record.counts)
                }
            }
        }

        guard foundAnyLog else { return .noLogs }

        var stats = TodayStats()
        for counts in byKey.values + unkeyed {
            stats.input += counts.input
            stats.output += counts.output
            stats.cacheCreation += counts.cacheCreation
            stats.cacheRead += counts.cacheRead
            stats.messages += 1
        }
        return .stats(stats)
    }

    // MARK: decoding

    private struct Counts {
        var input = 0, output = 0, cacheCreation = 0, cacheRead = 0
    }

    private struct Record {
        var key: String?
        var timestamp: String
        var counts: Counts
    }

    private static let usageMarker = Data(#""usage""#.utf8)

    private static func decode(_ line: Data) -> Record? {
        guard let raw = try? JSONDecoder().decode(RawLine.self, from: line),
              raw.type == "assistant",
              let timestamp = raw.timestamp,
              let usage = raw.message?.usage
        else { return nil }
        let counts = Counts(
            input: usage.input_tokens ?? 0,
            output: usage.output_tokens ?? 0,
            cacheCreation: usage.cache_creation_input_tokens ?? 0,
            cacheRead: usage.cache_read_input_tokens ?? 0)
        let key = raw.message?.id.map { $0 + "|" + (raw.requestId ?? "") }
        return Record(key: key, timestamp: timestamp, counts: counts)
    }

    private struct RawLine: Decodable {
        var type: String?
        var timestamp: String?
        var requestId: String?
        var message: RawMessage?

        enum CodingKeys: String, CodingKey { case type, timestamp, requestId, message }

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            type = try? c.decodeIfPresent(String.self, forKey: .type)
            timestamp = try? c.decodeIfPresent(String.self, forKey: .timestamp)
            requestId = try? c.decodeIfPresent(String.self, forKey: .requestId)
            message = try? c.decodeIfPresent(RawMessage.self, forKey: .message)
        }
    }

    private struct RawMessage: Decodable {
        var id: String?
        var usage: RawUsage?

        enum CodingKeys: String, CodingKey { case id, usage }

        init(from decoder: any Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            id = try? c.decodeIfPresent(String.self, forKey: .id)
            usage = try? c.decodeIfPresent(RawUsage.self, forKey: .usage)
        }
    }

    private struct RawUsage: Decodable {
        var input_tokens: Int?
        var output_tokens: Int?
        var cache_creation_input_tokens: Int?
        var cache_read_input_tokens: Int?
    }

    /// One pair of formatters per scan; `ISO8601DateFormatter` is not shared across threads.
    private final class TimestampParser {
        private let fractional: ISO8601DateFormatter = {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return f
        }()
        private let plain: ISO8601DateFormatter = {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime]
            return f
        }()

        func date(from string: String) -> Date? {
            fractional.date(from: string) ?? plain.date(from: string)
        }
    }
}
