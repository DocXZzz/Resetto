import Foundation

/// The command Claude Code runs as its `statusLine`. It receives a JSON payload on stdin and
/// keeps only the `rate_limits` windows plus the time it ran: the payload also carries the
/// working directory, transcript path and session id, which must never reach disk.
public enum StatuslineBridge {
    public static let fileName = "statusline.json"

    public static func defaultFile() -> URL {
        AppSupport.directory().appendingPathComponent(fileName)
    }

    /// Returns the text for the status line. Any problem means no write and an empty string.
    @discardableResult
    public static func run(input: Data, file: URL = defaultFile(), now: Date = Date()) -> String {
        guard let payload = try? JSONDecoder().decode(Payload.self, from: input),
              let limits = payload.rate_limits,
              limits.five_hour != nil || limits.seven_day != nil
        else { return "" }
        let content = Content(receivedAt: now.timeIntervalSince1970, rate_limits: limits)
        guard let data = try? JSONEncoder().encode(content) else { return "" }
        // `.atomic` renames over the old file: Claude Code may cancel a running command.
        try? FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file, options: .atomic)
        return [("5h", limits.five_hour), ("7d", limits.seven_day)]
            .compactMap { name, window in window.map { "\(name) \(Int($0.used_percentage.rounded()))%" } }
            .joined(separator: " · ")
    }

    public static func read(file: URL = defaultFile()) -> UsageReading? {
        guard let data = try? Data(contentsOf: file),
              let content = try? JSONDecoder().decode(Content.self, from: data)
        else { return nil }
        let limits = content.rate_limits
        return UsageReading(
            session: limits.five_hour?.limitWindow, weekly: limits.seven_day?.limitWindow,
            at: Date(timeIntervalSince1970: content.receivedAt))
    }

    // Property names match the JSON keys on purpose: the same types decode stdin and the file.
    private struct Payload: Decodable {
        var rate_limits: RateLimits?
    }

    private struct Content: Codable {
        var receivedAt: Double
        var rate_limits: RateLimits
    }

    private struct RateLimits: Codable {
        var five_hour: Window?
        var seven_day: Window?

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            five_hour = try? container.decodeIfPresent(Window.self, forKey: .five_hour)
            seven_day = try? container.decodeIfPresent(Window.self, forKey: .seven_day)
        }
    }

    private struct Window: Codable {
        /// 0–100, the same scale as `LimitWindow.utilization`.
        var used_percentage: Double
        /// Unix epoch seconds.
        var resets_at: Double?

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            used_percentage = try container.decode(Double.self, forKey: .used_percentage)
            resets_at = try? container.decodeIfPresent(Double.self, forKey: .resets_at)
            guard used_percentage.isFinite, used_percentage >= 0 else {
                throw DecodingError.dataCorruptedError(
                    forKey: .used_percentage, in: container, debugDescription: "out of range")
            }
        }

        var limitWindow: LimitWindow {
            LimitWindow(utilization: used_percentage, resetsAt: resets_at.map { Date(timeIntervalSince1970: $0) })
        }
    }
}
