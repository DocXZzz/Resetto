import Foundation

public protocol ProcessRunner: Sendable {
    /// `environment == nil` inherits the current environment. On timeout the process is
    /// terminated and the status is non-zero. With `captureOutput == false` output is discarded,
    /// stdout and stderr come back empty, and only process exit is awaited (a grandchild that
    /// keeps inherited pipes open cannot hold the call).
    /// shortcut: with `captureOutput == true` the call still waits for EOF, so a grandchild
    /// holding the pipes blocks it. Fine for `security`; add a drain deadline before
    /// capturing output from a program that may leave children behind.
    func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?, captureOutput: Bool
    ) async -> (status: Int32, stdout: Data, stderr: String)
}

public struct FoundationProcessRunner: ProcessRunner {
    public init() {}

    public func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?, captureOutput: Bool = true
    ) async -> (status: Int32, stdout: Data, stderr: String) {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = args
            if let environment { process.environment = environment }
            if let currentDirectory { process.currentDirectoryURL = currentDirectory }
            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = captureOutput ? outPipe : FileHandle.nullDevice
            process.standardError = captureOutput ? errPipe : FileHandle.nullDevice

            let box = RunBox()
            let group = DispatchGroup()
            group.enter()  // exit
            if captureOutput {
                group.enter()  // stdout drained
                group.enter()  // stderr drained
            }
            process.terminationHandler = { finished in
                box.finish(status: finished.terminationStatus)
                group.leave()
                // After a timeout a grandchild may keep the pipes open; do not wait for EOF.
                if box.wasTimedOut, box.claimResume() {
                    continuation.resume(returning: box.result())
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: (127, Data(), "launch failed"))
                return
            }
            if captureOutput {
                // The parent must close its copy of the write ends or the reads never hit EOF.
                try? outPipe.fileHandleForWriting.close()
                try? errPipe.fileHandleForWriting.close()

                let reader = DispatchQueue.global(qos: .utility)
                reader.async {
                    box.setOut(outPipe.fileHandleForReading.readDataToEndOfFile())
                    group.leave()
                }
                reader.async {
                    box.setErr(errPipe.fileHandleForReading.readDataToEndOfFile())
                    group.leave()
                }
            }

            var timer: DispatchWorkItem?
            if let timeout {
                let item = DispatchWorkItem {
                    guard box.markTimedOutIfRunning() else { return }
                    process.terminate()
                    // A child that ignores SIGTERM would hold the fetch forever.
                    let pid = process.processIdentifier
                    DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                        if !box.isFinished { kill(pid, SIGKILL) }
                    }
                }
                timer = item
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: item)
            }

            group.notify(queue: .global()) {
                timer?.cancel()
                if box.claimResume() { continuation.resume(returning: box.result()) }
            }
        }
    }
}

/// Collects process results from several GCD callbacks.
private final class RunBox: @unchecked Sendable {
    private let lock = NSLock()
    private var out = Data()
    private var err = Data()
    private var status: Int32 = 0
    private var finished = false
    private var timedOut = false

    private var resumed = false

    var isFinished: Bool { lock.withLock { finished } }
    var wasTimedOut: Bool { lock.withLock { timedOut } }

    /// True for the first caller only, so the continuation resumes exactly once.
    func claimResume() -> Bool {
        lock.withLock {
            defer { resumed = true }
            return !resumed
        }
    }

    func setOut(_ data: Data) { lock.withLock { out = data } }
    func setErr(_ data: Data) { lock.withLock { err = data } }

    func finish(status: Int32) {
        lock.withLock {
            self.status = status
            finished = true
        }
    }

    /// True when the process has not exited yet; the caller then terminates it.
    func markTimedOutIfRunning() -> Bool {
        lock.withLock {
            guard !finished else { return false }
            timedOut = true
            return true
        }
    }

    func result() -> (status: Int32, stdout: Data, stderr: String) {
        lock.withLock {
            (timedOut ? 124 : status, out, String(decoding: err, as: UTF8.self))
        }
    }
}
