import Foundation
import Synchronization
import Testing
@testable import UsageCore

final class FakeRunner: ProcessRunner {
    struct Call: Equatable {
        var path: String
        var args: [String]
        var environment: [String: String]?
        var currentDirectory: URL?
        var timeout: TimeInterval?
        var captureOutput: Bool
    }

    typealias Output = (status: Int32, stdout: Data, stderr: String)

    private let state: Mutex<(calls: [Call], output: Output)>

    init(status: Int32 = 0, stdout: Data = Data(), stderr: String = "") {
        state = Mutex(([], (status, stdout, stderr)))
    }

    var calls: [Call] { state.withLock { $0.calls } }

    func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?, captureOutput: Bool
    ) async -> (status: Int32, stdout: Data, stderr: String) {
        state.withLock {
            $0.calls.append(
                Call(path: path, args: args, environment: environment,
                     currentDirectory: currentDirectory, timeout: timeout,
                     captureOutput: captureOutput))
            return $0.output
        }
    }
}

private func credentialsJSON(token: String = "tok-1", expiresAtMs: Double? = 1_796_900_000_000) -> String {
    var oauth = #""accessToken": "\#(token)", "refreshToken": "r", "scopes": ["user:profile"]"#
    if let expiresAtMs { oauth += #", "expiresAt": \#(Int(expiresAtMs))"# }
    return #"{"claudeAiOauth": {\#(oauth)}}"#
}

@Suite struct CredentialsParseTests {
    @Test func validJSONYieldsTokenAndExpiry() throws {
        let creds = try OAuthCredentials.parse(Data(credentialsJSON().utf8))
        #expect(creds.accessToken == "tok-1")
        #expect(creds.expiresAt == Date(timeIntervalSince1970: 1_796_900_000))
    }

    @Test func missingExpiryIsAllowed() throws {
        let creds = try OAuthCredentials.parse(Data(credentialsJSON(expiresAtMs: nil).utf8))
        #expect(creds.expiresAt == nil)
    }

    @Test func missingOAuthObjectMeansNotSignedIn() {
        #expect(throws: UsageFetchError.signIn(.notSignedIn)) {
            try OAuthCredentials.parse(Data(#"{"mcpOAuth": {}}"#.utf8))
        }
    }

    @Test func emptyTokenMeansNotSignedIn() {
        #expect(throws: UsageFetchError.signIn(.notSignedIn)) {
            try OAuthCredentials.parse(Data(credentialsJSON(token: "").utf8))
        }
    }

    @Test func garbageMeansNotSignedIn() {
        #expect(throws: UsageFetchError.signIn(.notSignedIn)) {
            try OAuthCredentials.parse(Data("not json".utf8))
        }
    }
}

@Suite struct SecurityCLICredentialSourceTests {
    @Test func parsesStdoutWithTrailingNewline() async throws {
        let runner = FakeRunner(status: 0, stdout: Data((credentialsJSON() + "\n").utf8))
        let creds = try await SecurityCLICredentialSource(runner: runner).read()
        #expect(creds.accessToken == "tok-1")
    }

    @Test func invokesSecurityWithExpectedArguments() async throws {
        let runner = FakeRunner(status: 0, stdout: Data(credentialsJSON().utf8))
        _ = try await SecurityCLICredentialSource(runner: runner).read()
        let call = try #require(runner.calls.first)
        #expect(runner.calls.count == 1)
        #expect(call.path == "/usr/bin/security")
        #expect(call.args == ["find-generic-password", "-s", "Claude Code-credentials", "-w"])
        #expect(call.timeout == nil)
        #expect(call.captureOutput == true)
    }

    @Test func exit44MeansNotSignedIn() async {
        let source = SecurityCLICredentialSource(runner: FakeRunner(status: 44))
        await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await source.read() }
    }

    @Test(arguments: [Int32(51), Int32(128), Int32(1)])
    func otherExitCodesMeanKeychainDenied(status: Int32) async {
        let source = SecurityCLICredentialSource(runner: FakeRunner(status: status))
        await #expect(throws: UsageFetchError.signIn(.keychainDenied)) { try await source.read() }
    }

    @Test func userInteractionNotAllowedMeansKeychainDenied() async {
        let runner = FakeRunner(status: 1, stderr: "User interaction is not allowed.")
        let source = SecurityCLICredentialSource(runner: runner)
        await #expect(throws: UsageFetchError.signIn(.keychainDenied)) { try await source.read() }
    }

    @Test func successWithUnparsableOutputMeansNotSignedIn() async {
        let source = SecurityCLICredentialSource(runner: FakeRunner(status: 0, stdout: Data("oops\n".utf8)))
        await #expect(throws: UsageFetchError.signIn(.notSignedIn)) { try await source.read() }
    }
}

@Suite struct CLITokenRefresherTests {
    @Test func runsLocatedCLIWithCleanEnvironmentAndTimeout() async throws {
        let runner = FakeRunner(status: 0)
        let refresher = CLITokenRefresher(runner: runner, locateCLI: { "/fake/bin/claude" })
        let ok = await refresher.renew()
        #expect(ok)
        let call = try #require(runner.calls.first)
        #expect(runner.calls.count == 1)
        #expect(call.path == "/fake/bin/claude")
        #expect(call.args == ["-p", "/usage", "--no-session-persistence"])
        #expect(call.args == CLITokenRefresher.arguments)
        #expect(Set(try #require(call.environment).keys) == ["HOME", "PATH", "USER"])
        #expect(call.environment?["PATH"]?.contains("/opt/homebrew/bin") == true)
        #expect(call.environment?["PATH"]?.contains(".local/bin") == true)
        #expect(call.currentDirectory == FileManager.default.temporaryDirectory)
        #expect(call.timeout == 60)
        #expect(call.captureOutput == false)
    }

    @Test func nonZeroExitIsFailure() async {
        let refresher = CLITokenRefresher(runner: FakeRunner(status: 1), locateCLI: { "/fake/bin/claude" })
        #expect(await refresher.renew() == false)
    }

    @Test func missingCLIIsFailureAndRunnerIsNotCalled() async {
        let runner = FakeRunner(status: 0)
        let refresher = CLITokenRefresher(runner: runner, locateCLI: { nil })
        #expect(await refresher.renew() == false)
        #expect(runner.calls.isEmpty)
    }
}

@Suite struct FoundationProcessRunnerTests {
    let runner = FoundationProcessRunner()

    @Test func capturesStdoutStderrAndStatus() async {
        let r = await runner.run(
            "/bin/sh", ["-c", "printf out; printf err >&2; exit 3"],
            environment: nil, currentDirectory: nil, timeout: nil)
        #expect(r.status == 3)
        #expect(String(decoding: r.stdout, as: UTF8.self) == "out")
        #expect(r.stderr == "err")
    }

    @Test func largeOutputOnBothPipesDoesNotDeadlock() async {
        let script = "head -c 300000 /dev/zero; head -c 300000 /dev/zero >&2"
        let r = await runner.run(
            "/bin/sh", ["-c", script], environment: nil, currentDirectory: nil, timeout: 20)
        #expect(r.status == 0)
        #expect(r.stdout.count == 300_000)
        #expect(r.stderr.utf8.count == 300_000)
    }

    @Test func passesEnvironmentAndDirectory() async {
        let dir = FileManager.default.temporaryDirectory
        let r = await runner.run(
            "/bin/sh", ["-c", "printf '%s|' \"$PROBE\"; pwd -P"],
            environment: ["PROBE": "yes", "PATH": "/usr/bin:/bin"], currentDirectory: dir, timeout: nil)
        let out = String(decoding: r.stdout, as: UTF8.self)
        #expect(out.hasPrefix("yes|"))
        #expect(out.contains(dir.resolvingSymlinksInPath().path))
    }

    @Test func timeoutTerminatesAndReportsNonZero() async {
        let started = Date()
        let r = await runner.run(
            "/bin/sh", ["-c", "sleep 5"], environment: nil, currentDirectory: nil, timeout: 0.3)
        #expect(r.status != 0)
        #expect(Date().timeIntervalSince(started) < 3)
    }

    @Test func timeoutKillsChildThatIgnoresTerm() async {
        let started = Date()
        let r = await runner.run(
            "/bin/sh", ["-c", #"trap "" TERM; sleep 5"#], environment: nil, currentDirectory: nil, timeout: 0.5)
        #expect(r.status == 124)
        #expect(Date().timeIntervalSince(started) < 4)
    }

    @Test func exitDoesNotWaitForGrandchildHoldingPipesWhenNotCapturing() async {
        let started = Date()
        let r = await runner.run(
            "/bin/sh", ["-c", "sleep 5 & exit 0"], environment: nil, currentDirectory: nil,
            timeout: 20, captureOutput: false)
        #expect(r.status == 0)
        #expect(r.stdout.isEmpty)
        #expect(r.stderr.isEmpty)
        // Holding the call until the 5 s grandchild exits would fail this.
        #expect(Date().timeIntervalSince(started) < 2)
    }

    @Test func timeoutKillsChildThatIgnoresTermWhenNotCapturing() async {
        let started = Date()
        let r = await runner.run(
            "/bin/sh", ["-c", #"trap "" TERM; sleep 5"#], environment: nil, currentDirectory: nil,
            timeout: 0.5, captureOutput: false)
        #expect(r.status == 124)
        #expect(Date().timeIntervalSince(started) < 4)
    }

    @Test func missingExecutableReportsNonZero() async {
        let r = await runner.run(
            "/nonexistent/binary", [], environment: nil, currentDirectory: nil, timeout: nil)
        #expect(r.status != 0)
    }
}
