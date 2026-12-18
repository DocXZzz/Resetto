import Foundation
import Testing
@testable import UsageCore

private let home = "/Users/test"
private let workDir = FileManager.default.temporaryDirectory
    .appendingPathComponent("resetto-cli-\(UUID().uuidString)", isDirectory: true)

private func cli(_ runner: FakeRunner, executable: Set<String> = ["\(home)/.local/bin/claude"]) -> ClaudeCLI {
    ClaudeCLI(
        runner: runner, home: home, workingDirectory: workDir,
        isExecutable: { executable.contains($0) })
}

@Suite struct ClaudeCLITests {
    @Test func runsLocatedCLIWithCleanEnvironmentAndTimeout() async throws {
        let runner = FakeRunner(status: 0)
        try await cli(runner, executable: ["\(home)/.local/bin/claude"]).runUsage()
        let call = try #require(runner.calls.first)
        #expect(runner.calls.count == 1)
        #expect(call.path == "\(home)/.local/bin/claude")
        #expect(call.args == ["-p", "/usage", "--no-session-persistence", "--setting-sources", "project"])
        #expect(call.args == ClaudeCLI.arguments)
        #expect(Set(try #require(call.environment).keys) == ["HOME", "PATH", "USER"])
        #expect(call.environment?["HOME"] == home)
        #expect(call.environment?["PATH"]?.contains("/opt/homebrew/bin") == true)
        #expect(call.environment?["PATH"]?.contains(".local/bin") == true)
        #expect(call.currentDirectory == workDir)
        #expect(call.timeout == 60)
        #expect(call.captureOutput == false)
    }

    @Test func createsTheEmptyWorkingDirectory() async throws {
        let dir = workDir.appendingPathComponent("created-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let cli = ClaudeCLI(
            runner: FakeRunner(), home: home, workingDirectory: dir, isExecutable: { _ in true })
        try await cli.runUsage()
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: dir.path, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
        #expect(try FileManager.default.contentsOfDirectory(atPath: dir.path).isEmpty)
    }

    @Test(arguments: [Int32(1), 124, 127])
    func nonZeroExitIsCLIFailed(status: Int32) async {
        let cli = cli(FakeRunner(status: status))
        await #expect(throws: UsageFetchError.cliFailed(status: Int(status))) { try await cli.runUsage() }
    }

    @Test func missingCLIIsNotFoundAndRunnerIsNotCalled() async {
        let runner = FakeRunner(status: 0)
        let cli = cli(runner, executable: [])
        await #expect(throws: UsageFetchError.signIn(.cliNotFound)) { try await cli.runUsage() }
        #expect(cli.locate() == nil)
        #expect(runner.calls.isEmpty)
    }

    @Test func nativeInstallerBeatsEverythingElse() {
        let all: Set = [
            "\(home)/.local/bin/claude", "\(home)/.claude/local/claude",
            "/opt/homebrew/bin/claude", "/usr/local/bin/claude",
        ]
        #expect(cli(FakeRunner(), executable: all).locate() == "\(home)/.local/bin/claude")
        #expect(cli(FakeRunner(), executable: all.subtracting(["\(home)/.local/bin/claude"])).locate()
            == "\(home)/.claude/local/claude")
        #expect(cli(FakeRunner(), executable: ["/opt/homebrew/bin/claude", "/usr/local/bin/claude"]).locate()
            == "/opt/homebrew/bin/claude")
        #expect(cli(FakeRunner(), executable: ["/usr/local/bin/claude"]).locate() == "/usr/local/bin/claude")
    }
}
