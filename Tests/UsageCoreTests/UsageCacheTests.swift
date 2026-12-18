import Foundation
import Testing
@testable import UsageCore

private let account = "11111111-2222-3333-4444-555555555555"

private func utilization() throws -> String {
    String(decoding: try Fixtures.data("usage-ok"), as: UTF8.self)
}

/// A `.claude.json` with unrelated personal keys that the reader must ignore.
private func claudeJSON(
    account uuid: String? = account, cachedFor cachedUuid: String? = account,
    fetchedAtMs: Int = 1_796_870_000_000, utilization: String?
) -> Data {
    var root = [#""userID": "secret-user", "projects": {"/x": {}}"#]
    if let uuid {
        root.append(#""oauthAccount": {"accountUuid": "\#(uuid)", "emailAddress": "me@example.com", "displayName": "Me"}"#)
    }
    if let utilization {
        let uuidPart = cachedUuid.map { #""accountUuid": "\#($0)", "# } ?? ""
        root.append(#""cachedUsageUtilization": {\#(uuidPart)"fetchedAtMs": \#(fetchedAtMs), "utilization": \#(utilization)}"#)
    }
    return Data("{\(root.joined(separator: ","))}".utf8)
}

/// Serves the given reads in order, then repeats the last one.
private func cache(_ reads: [Data?], counter: Counter = Counter()) -> UsageCache {
    UsageCache(
        load: { reads[min(counter.next(), reads.count - 1)] },
        retryDelay: .milliseconds(1))
}

@Suite struct UsageCacheTests {
    @Test func okReadsBothWindowsFromTheCache() async throws {
        let snapshot = try await cache([claudeJSON(utilization: utilization())]).read()
        #expect(snapshot.session.utilization == 66.0)
        #expect(abs(try #require(snapshot.session.resetsAt).timeIntervalSince1970 - 1_796_882_999.901992) < 0.001)
        #expect(try #require(snapshot.weekly).utilization == 9.0)
        #expect(snapshot.fetchedAt == Date(timeIntervalSince1970: 1_796_870_000))
    }

    @Test func missingWeeklyKeepsSession() async throws {
        let json = #"{"five_hour": {"utilization": 12.0, "resets_at": "2026-12-10T06:09:59+00:00"}}"#
        let snapshot = try await cache([claudeJSON(utilization: json)]).read()
        #expect(snapshot.session.utilization == 12.0)
        #expect(snapshot.weekly == nil)
    }

    @Test func missingCachedUtilizationMeansNotSignedIn() async {
        let cache = cache([claudeJSON(utilization: nil)])
        await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await cache.read() }
    }

    @Test func accountMismatchMeansNotSignedIn() async throws {
        let json = try utilization()
        for data in [
            claudeJSON(cachedFor: "other-account", utilization: json),
            claudeJSON(cachedFor: nil, utilization: json),
            claudeJSON(account: nil, utilization: json),
        ] {
            let cache = cache([data])
            await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await cache.read() }
        }
    }

    @Test func fileAbsentMeansNotSignedIn() async {
        let counter = Counter()
        let cache = cache([nil], counter: counter)
        await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await cache.read() }
        #expect(counter.value == 1)
    }

    @Test(arguments: ["not json", #"{"oauthAccount": {"accountUu"#, ""])
    func garbageIsFormatChangedAfterOneRetry(text: String) async {
        let counter = Counter()
        let cache = cache([Data(text.utf8)], counter: counter)
        await #expect(throws: UsageFetchError.formatChanged) { try await cache.read() }
        #expect(counter.value == 2)
    }

    @Test func badThenGoodOnRetryIsOk() async throws {
        let good = claudeJSON(utilization: try utilization())
        let snapshot = try await cache([Data(#"{"oauthAcc"#.utf8), good]).read()
        #expect(snapshot.session.utilization == 66.0)
    }

    @Test func cachedWindowsWithoutFiveHourIsFormatChanged() async throws {
        let cache = cache([claudeJSON(utilization: #"{"seven_day": {"utilization": 1.0}}"#)])
        await #expect(throws: UsageFetchError.formatChanged) { try await cache.read() }
    }

    @Test func readsARealFileAndTreatsAMissingOneAsNotSignedIn() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("resetto-cache-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let file = dir.appendingPathComponent(".claude.json")
        let cache = UsageCache(file: file, retryDelay: .milliseconds(1))
        await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await cache.read() }
        try claudeJSON(utilization: try utilization()).write(to: file)
        #expect(try await cache.read().session.utilization == 66.0)
    }
}
