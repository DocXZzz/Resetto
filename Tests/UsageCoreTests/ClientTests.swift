import Foundation
import Testing
@testable import UsageCore

private let cachedAtMs = 1_796_870_000_000
private let account = "acct-1"

private func claudeJSON() throws -> Data {
    let usage = String(decoding: try Fixtures.data("usage-ok"), as: UTF8.self)
    return Data(#"""
    {"oauthAccount": {"accountUuid": "\#(account)"},
     "cachedUsageUtilization": {"accountUuid": "\#(account)", "fetchedAtMs": \#(cachedAtMs), "utilization": \#(usage)}}
    """#.utf8)
}

private func makeClient(
    _ runner: FakeRunner, executable: Bool = true, reads: Counter = Counter()
) throws -> UsageClient {
    let json = try claudeJSON()
    return UsageClient(
        cli: ClaudeCLI(
            runner: runner, home: "/h",
            workingDirectory: FileManager.default.temporaryDirectory.appendingPathComponent("resetto-client"),
            isExecutable: { _ in executable }),
        cache: UsageCache(load: { reads.increment(); return json }))
}

@Suite struct ClientTests {
    @Test func successReturnsTheCacheWithItsOwnTime() async throws {
        let runner = FakeRunner(status: 0)
        let snapshot = try await makeClient(runner).fetch()
        #expect(runner.calls.count == 1)
        #expect(snapshot.session.utilization == 66.0)
        // Time comes from the cache, not from "now": an offline run serves old numbers.
        #expect(snapshot.fetchedAt == Date(timeIntervalSince1970: Double(cachedAtMs) / 1000))
    }

    @Test func cliMissingMeansCLINotFoundAndSkipsTheCache() async throws {
        let reads = Counter()
        let client = try makeClient(FakeRunner(), executable: false, reads: reads)
        await #expect(throws: UsageFetchError.signIn(.cliNotFound)) { try await client.fetch() }
        #expect(reads.value == 0)
    }

    @Test(arguments: [Int32(1), 124])
    func cliFailureMeansCLIFailedAndSkipsTheCache(status: Int32) async throws {
        let reads = Counter()
        let client = try makeClient(FakeRunner(status: status), reads: reads)
        await #expect(throws: UsageFetchError.cliFailed(status: Int(status))) { try await client.fetch() }
        #expect(reads.value == 0)
    }
}
