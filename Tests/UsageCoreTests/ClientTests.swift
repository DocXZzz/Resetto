import Foundation
import Synchronization
import Testing
@testable import UsageCore

private let secret = "SECRET-TOKEN-XYZ"
private let now = Date(timeIntervalSince1970: 1_796_880_000)

final class FakeTransport: HTTPTransport {
    enum Reply {
        case response(status: Int, body: Data, headers: [String: String])
        case failure(any Error)
    }

    private let state: Mutex<(requests: [URLRequest], replies: [Reply])>

    init(_ replies: [Reply]) { state = Mutex(([], replies)) }

    var requests: [URLRequest] { state.withLock { $0.requests } }

    func get(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let reply: Reply = state.withLock {
            $0.requests.append(request)
            return $0.replies.count > 1 ? $0.replies.removeFirst() : $0.replies[0]
        }
        switch reply {
        case .failure(let error):
            throw error
        case .response(let status, let body, let headers):
            let response = HTTPURLResponse(
                url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!
            return (body, response)
        }
    }
}

final class FakeCredentials: CredentialSource {
    private let state: Mutex<(reads: Int, items: [OAuthCredentials])>

    init(_ items: [OAuthCredentials]) { state = Mutex((0, items)) }

    var reads: Int { state.withLock { $0.reads } }

    func read() async throws(UsageFetchError) -> OAuthCredentials {
        state.withLock {
            let index = min($0.reads, $0.items.count - 1)
            $0.reads += 1
            return $0.items[index]
        }
    }
}

final class FakeRefresher: TokenRefresher {
    private let calls = Mutex(0)
    var callCount: Int { calls.withLock { $0 } }

    func renew() async -> Bool {
        calls.withLock { $0 += 1 }
        return true
    }
}

private struct LeakyError: Error, CustomStringConvertible {
    var description: String { "failed with token \(secret)" }
}

private func creds(_ token: String, expiresIn: TimeInterval? = 3600) -> OAuthCredentials {
    OAuthCredentials(accessToken: token, expiresAt: expiresIn.map { now.addingTimeInterval($0) })
}

private func ok() throws -> FakeTransport.Reply {
    .response(status: 200, body: try Fixtures.data("usage-ok"), headers: [:])
}

private func makeClient(
    _ transport: FakeTransport, _ credentials: FakeCredentials, _ refresher: FakeRefresher,
    clock: @escaping @Sendable () -> Date = { now }
) -> UsageClient {
    UsageClient(transport: transport, credentials: credentials, refresher: refresher, now: clock)
}

@Suite struct ClientTests {
    @Test func happyPathSendsRequiredHeaders() async throws {
        let transport = FakeTransport([try ok()])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        let snapshot = try await client.fetch()
        #expect(snapshot.session.utilization == 66.0)
        #expect(snapshot.fetchedAt == now)
        let request = try #require(transport.requests.first)
        #expect(request.url?.absoluteString == "https://api.anthropic.com/api/oauth/usage")
        #expect(request.httpMethod == "GET")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer t1")
        #expect(request.value(forHTTPHeaderField: "anthropic-beta") == "oauth-2025-04-20")
        #expect(request.value(forHTTPHeaderField: "Accept") == "application/json")
    }

    @Test func expiredCredentialsAreRenewedThenUsed() async throws {
        let transport = FakeTransport([try ok()])
        let refresher = FakeRefresher()
        let credentials = FakeCredentials([creds("t1", expiresIn: -1), creds("t2")])
        let snapshot = try await makeClient(transport, credentials, refresher).fetch()
        #expect(snapshot.session.utilization == 66.0)
        #expect(refresher.callCount == 1)
        #expect(transport.requests.first?.value(forHTTPHeaderField: "Authorization") == "Bearer t2")
    }

    @Test func staysExpiredAfterRenewThrowsWithoutRequest() async {
        let transport = FakeTransport([.response(status: 200, body: Data(), headers: [:])])
        let refresher = FakeRefresher()
        let client = makeClient(transport, FakeCredentials([creds("t1", expiresIn: -1)]), refresher)
        await #expect(throws: UsageFetchError.signIn(.expired)) { try await client.fetch() }
        #expect(transport.requests.isEmpty)
        #expect(refresher.callCount == 1)
    }

    @Test func renewIsThrottledToOncePerTenMinutes() async {
        let clock = Mutex(now)
        let refresher = FakeRefresher()
        let client = makeClient(
            FakeTransport([.response(status: 200, body: Data(), headers: [:])]),
            FakeCredentials([creds("t1", expiresIn: -1)]), refresher,
            clock: { clock.withLock { $0 } })
        await #expect(throws: UsageFetchError.signIn(.expired)) { try await client.fetch() }
        clock.withLock { $0 = now.addingTimeInterval(599) }
        await #expect(throws: UsageFetchError.signIn(.expired)) { try await client.fetch() }
        #expect(refresher.callCount == 1)
        clock.withLock { $0 = now.addingTimeInterval(601) }
        await #expect(throws: UsageFetchError.signIn(.expired)) { try await client.fetch() }
        #expect(refresher.callCount == 2)
    }

    @Test func unauthorizedThenOkRenewsAndRetriesOnce() async throws {
        let transport = FakeTransport([.response(status: 401, body: Data(), headers: [:]), try ok()])
        let refresher = FakeRefresher()
        let client = makeClient(transport, FakeCredentials([creds("t1"), creds("t2")]), refresher)
        let snapshot = try await client.fetch()
        #expect(snapshot.session.utilization == 66.0)
        #expect(transport.requests.count == 2)
        #expect(transport.requests[1].value(forHTTPHeaderField: "Authorization") == "Bearer t2")
        #expect(refresher.callCount == 1)
    }

    @Test func unauthorizedTwiceMeansExpired() async {
        let transport = FakeTransport([.response(status: 401, body: Data(), headers: [:])])
        let refresher = FakeRefresher()
        let client = makeClient(transport, FakeCredentials([creds("t1"), creds("t2")]), refresher)
        await #expect(throws: UsageFetchError.signIn(.expired)) { try await client.fetch() }
        #expect(transport.requests.count == 2)
        #expect(refresher.callCount == 1)
    }

    @Test func rateLimitedWithRetryAfter() async {
        let transport = FakeTransport([.response(status: 429, body: Data(), headers: ["Retry-After": "120"])])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.rateLimited(retryAfter: 120)) { try await client.fetch() }
    }

    @Test(arguments: [("inf", nil), ("1e400", nil), ("-5", nil), ("nan", nil), ("99999", 3600.0), ("0", 0.0)] as [(String, Double?)])
    func rateLimitedSanitizesRetryAfter(header: String, expected: Double?) async {
        let transport = FakeTransport([.response(status: 429, body: Data(), headers: ["Retry-After": header])])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.rateLimited(retryAfter: expected)) { try await client.fetch() }
    }

    @Test func rateLimitedWithoutRetryAfter() async {
        let transport = FakeTransport([.response(status: 429, body: Data(), headers: [:])])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.rateLimited(retryAfter: nil)) { try await client.fetch() }
    }

    @Test func serverErrorCarriesStatus() async {
        let transport = FakeTransport([.response(status: 503, body: Data(), headers: [:])])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.server(status: 503)) { try await client.fetch() }
    }

    @Test func unparsableBodyIsFormatChanged() async {
        let transport = FakeTransport([.response(status: 200, body: Data("<html>".utf8), headers: [:])])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.formatChanged) { try await client.fetch() }
    }

    @Test(arguments: [
        URLError.notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .dataNotAllowed,
    ])
    func connectivityErrorsMeanOffline(code: URLError.Code) async {
        let transport = FakeTransport([.failure(URLError(code))])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.offline) { try await client.fetch() }
    }

    @Test func timeoutMeansNetwork() async {
        let transport = FakeTransport([.failure(URLError(.timedOut))])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.network) { try await client.fetch() }
    }

    @Test func unknownErrorMeansNetwork() async {
        let transport = FakeTransport([.failure(LeakyError())])
        let client = makeClient(transport, FakeCredentials([creds("t1")]), FakeRefresher())
        await #expect(throws: UsageFetchError.network) { try await client.fetch() }
    }

    @Test func credentialErrorsPropagate() async {
        struct Denied: CredentialSource {
            func read() async throws(UsageFetchError) -> OAuthCredentials { throw .signIn(.keychainDenied) }
        }
        let transport = FakeTransport([try! ok()])
        let client = UsageClient(
            transport: transport, credentials: Denied(), refresher: FakeRefresher(), now: { now })
        await #expect(throws: UsageFetchError.signIn(.keychainDenied)) { try await client.fetch() }
        #expect(transport.requests.isEmpty)
    }

    @Test func thrownErrorsNeverContainTheToken() async throws {
        let replies: [FakeTransport.Reply] = [
            .response(status: 503, body: Data(secret.utf8), headers: [:]),
            .response(status: 429, body: Data(secret.utf8), headers: ["Retry-After": "5"]),
            .response(status: 401, body: Data(secret.utf8), headers: [:]),
            .response(status: 200, body: Data(secret.utf8), headers: [:]),
            .failure(LeakyError()),
            .failure(URLError(.notConnectedToInternet)),
        ]
        for reply in replies {
            let client = makeClient(
                FakeTransport([reply]), FakeCredentials([creds(secret)]), FakeRefresher())
            do {
                _ = try await client.fetch()
                Testing.Issue.record("expected a throw")
            } catch {
                #expect(!String(describing: error).contains(secret))
                #expect(!error.localizedDescription.contains(secret))
                #expect(!String(reflecting: error).contains(secret))
            }
        }
    }
}
