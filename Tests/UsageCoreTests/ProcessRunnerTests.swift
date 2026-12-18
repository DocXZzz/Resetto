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
