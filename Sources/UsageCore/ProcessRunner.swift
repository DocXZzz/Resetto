import Foundation

public protocol ProcessRunner: Sendable {
    /// `environment == nil` inherits the current environment. Stdin, stdout and stderr go to
    /// /dev/null, and only process exit is awaited, so a lingering grandchild cannot hold the
    /// call. On timeout the process is terminated and the status is 124; a launch failure is 127.
    func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?
    ) async -> Int32
}

public struct FoundationProcessRunner: ProcessRunner {
    public init() {}

    public func run(
        _ path: String, _ args: [String], environment: [String: String]?,
        currentDirectory: URL?, timeout: TimeInterval?
    ) async -> Int32 {
        await withCheckedContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = args
            if let environment { process.environment = environment }
            if let currentDirectory { process.currentDirectoryURL = currentDirectory }
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice

            let box = RunBox()
            process.terminationHandler = { finished in
                box.finish(status: finished.terminationStatus)
                continuation.resume(returning: box.result())
            }

            do {
                try process.run()
            } catch {
                continuation.resume(returning: 127)
                return
            }

            if let timeout {
                // After exit the item is a no-op: markTimedOutIfRunning() is false.
                let item = DispatchWorkItem {
                    guard box.markTimedOutIfRunning() else { return }
                    process.terminate()
                    // A child that ignores SIGTERM would hold the fetch forever.
                    let pid = process.processIdentifier
                    DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                        if !box.isFinished { kill(pid, SIGKILL) }
                    }
                }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: item)
            }
        }
    }
}

/// Shares the exit state between the termination handler and the timeout timer.
private final class RunBox: @unchecked Sendable {
    private let lock = NSLock()
    private var status: Int32 = 0
    private var finished = false
    private var timedOut = false

    var isFinished: Bool { lock.withLock { finished } }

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

    func result() -> Int32 {
        lock.withLock { timedOut ? 124 : status }
    }
}
