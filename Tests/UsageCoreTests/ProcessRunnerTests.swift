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
    }

    private let state: Mutex<(calls: [Call], status: Int32)>

    init(status: Int32 = 0) {
        state = Mutex(([], status))
    }

    var calls: [Call] { state.withLock { $0.calls } }

    func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?
    ) async -> Int32 {
        state.withLock {
            $0.calls.append(
                Call(path: path, args: args, environment: environment,
                     currentDirectory: currentDirectory, timeout: timeout))
            return $0.status
        }
    }
}

@Suite struct FoundationProcessRunnerTests {
    let runner = FoundationProcessRunner()

    @Test func reportsExitStatus() async {
        let status = await runner.run(
            "/bin/sh", ["-c", "exit 3"], environment: nil, currentDirectory: nil, timeout: nil)
        #expect(status == 3)
    }

    @Test func passesEnvironmentAndDirectory() async {
        let dir = FileManager.default.temporaryDirectory
        let status = await runner.run(
            "/bin/sh", ["-c", #"test "$PROBE" = yes && case "$(pwd -P)" in *"$WANT") ;; *) exit 1;; esac"#],
            environment: ["PROBE": "yes", "PATH": "/usr/bin:/bin", "WANT": dir.resolvingSymlinksInPath().path],
            currentDirectory: dir, timeout: nil)
        #expect(status == 0)
    }

    @Test func timeoutTerminatesAndReportsNonZero() async {
        let started = Date()
        let status = await runner.run(
            "/bin/sh", ["-c", "sleep 5"], environment: nil, currentDirectory: nil, timeout: 0.3)
        #expect(status != 0)
        #expect(Date().timeIntervalSince(started) < 3)
    }

    @Test func timeoutKillsChildThatIgnoresTerm() async {
        let started = Date()
        let status = await runner.run(
            "/bin/sh", ["-c", #"trap "" TERM; sleep 5"#], environment: nil, currentDirectory: nil, timeout: 0.5)
        #expect(status == 124)
        #expect(Date().timeIntervalSince(started) < 4)
    }

    @Test func exitDoesNotWaitForLingeringGrandchild() async {
        let started = Date()
        let status = await runner.run(
            "/bin/sh", ["-c", "sleep 5 & exit 0"], environment: nil, currentDirectory: nil, timeout: 20)
        #expect(status == 0)
        // Holding the call until the 5 s grandchild exits would fail this.
        #expect(Date().timeIntervalSince(started) < 2)
    }

    @Test func missingExecutableReportsNonZero() async {
        let status = await runner.run(
            "/nonexistent/binary", [], environment: nil, currentDirectory: nil, timeout: nil)
        #expect(status == 127)
    }
}
