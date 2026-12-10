import Foundation

public enum UsageFetchError: Error, Equatable, Sendable {
    case signIn(SignInProblem)
    case offline
    case formatChanged
    case server(status: Int)
    case rateLimited(retryAfter: TimeInterval?)
    case network
}

public protocol HTTPTransport: Sendable {
    func get(_ request: URLRequest) async throws -> (Data, HTTPURLResponse)
}

public struct URLSessionTransport: HTTPTransport {
    private let session: URLSession

    public init(timeout: TimeInterval = 15) {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        session = URLSession(configuration: configuration)
    }

    public func get(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }
}

/// Keeps the time of the last renewal so a value-type client can throttle across copies.
actor RenewGate {
    static let minimumGap: TimeInterval = 600
    private var lastRenew: Date?

    func claim(at now: Date) -> Bool {
        if let lastRenew, now.timeIntervalSince(lastRenew) < Self.minimumGap { return false }
        lastRenew = now
        return true
    }
}

public struct UsageClient: Sendable {
    private static let endpoint = URL(string: "https://api.anthropic.com/api/oauth/usage")!

    private let transport: any HTTPTransport
    private let credentials: any CredentialSource
    private let refresher: any TokenRefresher
    private let now: @Sendable () -> Date
    private let gate = RenewGate()

    public init(
        transport: any HTTPTransport,
        credentials: any CredentialSource,
        refresher: any TokenRefresher,
        now: @escaping @Sendable () -> Date
    ) {
        self.transport = transport
        self.credentials = credentials
        self.refresher = refresher
        self.now = now
    }

    public func fetch() async throws(UsageFetchError) -> UsageSnapshot {
        var current = try await credentials.read()
        if isExpired(current) {
            await renewIfAllowed()
            current = try await credentials.read()
            if isExpired(current) { throw .signIn(.expired) }
        }

        var reply = try await get(token: current.accessToken)
        if reply.response.statusCode == 401 {
            await renewIfAllowed()
            current = try await credentials.read()
            reply = try await get(token: current.accessToken)
            if reply.response.statusCode == 401 { throw .signIn(.expired) }
        }
        return try interpret(reply)
    }

    private func isExpired(_ credentials: OAuthCredentials) -> Bool {
        guard let expiresAt = credentials.expiresAt else { return false }
        return expiresAt <= now()
    }

    private func renewIfAllowed() async {
        if await gate.claim(at: now()) {
            _ = await refresher.renew()
        }
    }

    private func get(token: String) async throws(UsageFetchError) -> (data: Data, response: HTTPURLResponse) {
        var request = URLRequest(url: Self.endpoint)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await transport.get(request)
            return (data, response)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost, .dataNotAllowed:
                throw .offline
            default:
                throw .network
            }
        } catch {
            throw .network
        }
    }

    private func interpret(_ reply: (data: Data, response: HTTPURLResponse)) throws(UsageFetchError) -> UsageSnapshot {
        let status = reply.response.statusCode
        switch status {
        case 200..<300:
            return try UsageResponseParser.parse(reply.data, fetchedAt: now())
        case 429:
            let retryAfter = reply.response.value(forHTTPHeaderField: "Retry-After")
                .flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
                .flatMap { $0.isFinite && $0 >= 0 ? min($0, RefreshPolicy.maxRetryAfter) : nil }
            throw .rateLimited(retryAfter: retryAfter)
        default:
            throw .server(status: status)
        }
    }
}
