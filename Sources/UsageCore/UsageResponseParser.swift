import Foundation

public enum UsageResponseParser {
    /// `five_hour` is required; `seven_day` is optional and dropped when invalid.
    /// Unknown keys are ignored.
    public static func parse(_ data: Data, fetchedAt: Date) throws(UsageFetchError) -> UsageSnapshot {
        guard let raw = try? JSONDecoder().decode(RawResponse.self, from: data),
              let session = raw.fiveHour?.window
        else {
            throw .formatChanged
        }
        return UsageSnapshot(session: session, weekly: raw.sevenDay?.window, fetchedAt: fetchedAt)
    }

    private struct RawResponse: Decodable {
        var fiveHour: RawWindow?
        var sevenDay: RawWindow?

        enum CodingKeys: String, CodingKey {
            case fiveHour = "five_hour"
            case sevenDay = "seven_day"
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            fiveHour = try? container.decodeIfPresent(RawWindow.self, forKey: .fiveHour)
            sevenDay = try? container.decodeIfPresent(RawWindow.self, forKey: .sevenDay)
        }
    }

    private struct RawWindow: Decodable {
        var utilization: Double
        var resetsAt: String?

        enum CodingKeys: String, CodingKey {
            case utilization
            case resetsAt = "resets_at"
        }

        /// nil when `resets_at` holds a string that is not an ISO 8601 date.
        var window: LimitWindow? {
            guard let resetsAt else {
                return LimitWindow(utilization: utilization, resetsAt: nil)
            }
            guard let date = parseISO8601(resetsAt) else { return nil }
            return LimitWindow(utilization: utilization, resetsAt: date)
        }
    }

    static func parseISO8601(_ string: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: string) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: string)
    }
}
