import AppKit
import Foundation
import Observation
import UsageCore

/// Wires `UsageCore` decisions to wall-clock sleeps and system notifications. Every timing decision lives in `RefreshPolicy`, `RefreshSchedule` and
/// `ResetWatch`; this type only starts and awaits work.
@MainActor
@Observable
final class UsageStore {
    private(set) var state = AppState()
    /// Ticks at every whole minute so countdowns stay live.
    private(set) var now = Date()
    /// The session percent the open panel last showed. In memory only; it decides
    /// whether the next open plays the refill.
    var lastShownUsed: Int?

    @ObservationIgnored private let policy = RefreshPolicy()
    @ObservationIgnored private var schedule = RefreshSchedule()
    @ObservationIgnored private let client: UsageClient
    @ObservationIgnored private let calendar = Calendar.autoupdatingCurrent
    @ObservationIgnored private let logsRoot = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".claude/projects", isDirectory: true)

    @ObservationIgnored private var fetchTask: Task<Void, Never>?
    @ObservationIgnored private var scheduleTask: Task<Void, Never>?
    @ObservationIgnored private var resetTask: Task<Void, Never>?
    @ObservationIgnored private var resetSequenceActive = false
    @ObservationIgnored private var tickTask: Task<Void, Never>?
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    /// Last result of each source; `SourcePicker` merges them per window.
    @ObservationIgnored private var cacheReading: UsageReading?
    @ObservationIgnored private var statuslineReading: UsageReading?
    @ObservationIgnored private var statuslineWatch: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var scanning = false
    @ObservationIgnored private var lastScan: Date?

    init() {
        client = UsageClient(cli: ClaudeCLI(), cache: UsageCache())
        startTicking()
        startWakeObserver()
        watchStatusline()
        trigger(.launch)
        startScan()
    }

    // MARK: entry points for views

    func panelOpened() {
        now = Date()
        trigger(.panelOpened)
    }

    /// Refresh button and Retry.
    func refreshNow() {
        trigger(.manual)
    }

    func trigger(_ reason: RefreshTrigger) {
        let moment = Date()
        guard policy.shouldFetch(
            reason, now: moment, lastAttempt: schedule.lastAttempt, lastSuccess: schedule.lastSuccess,
            backoffUntil: schedule.backoffUntil, inFlight: state.isFetching)
        else { return }

        state.isFetching = true
        schedule.recordAttempt(at: moment)
        startScan()
        fetchTask = Task { [client] in
            do throws(UsageFetchError) {
                let snapshot = try await client.fetch()
                finishFetch(.success(snapshot))
            } catch {
                finishFetch(.failure(error))
            }
        }
    }

    private func finishFetch(_ result: Result<UsageSnapshot, UsageFetchError>) {
        let moment = Date()
        now = moment
        state.isFetching = false
        switch result {
        case .success(let snapshot):
            schedule.recordSuccess(at: moment)
            cacheReading = UsageReading(snapshot)
            let merged = SourcePicker.merge(cache: cacheReading, statusline: statuslineReading, now: moment) ?? snapshot
            state.apply(success: merged, at: moment)
        case .failure(let error):
            schedule.recordFailure(error, at: moment, policy: policy)
            state.apply(error: error)
        }
        armResetWatch()
        scheduleNext()
    }

    // MARK: next timer fetch

    /// Sleeps until the wall-clock deadline of the next due fetch. `floor` keeps a
    /// rejected timer fetch from spinning.
    private func scheduleNext(floor: Date? = nil) {
        scheduleTask?.cancel()
        scheduleTask = nil
        var due = schedule.nextDue(policy: policy)
        if let floor { due = max(due, floor) }
        scheduleTask = Task { [weak self] in
            guard await Self.sleep(until: due), !Task.isCancelled, let self else { return }
            self.trigger(.timer)
            if !self.state.isFetching {
                self.scheduleNext(floor: Date().addingTimeInterval(self.policy.minGap))
            }
        }
    }

    /// `Task.sleep` runs on a clock that can disagree with the wall clock, so the
    /// deadline is re-checked after every wake-up. Returns false when cancelled.
    private nonisolated static func sleep(until deadline: Date) async -> Bool {
        while true {
            let remaining = deadline.timeIntervalSinceNow
            if remaining.isNaN || remaining <= 0 { return !Task.isCancelled }
            // Capped so a far-off or non-finite deadline never reaches Task.sleep as is.
            do { try await Task.sleep(for: .seconds(min(remaining, 86_400))) } catch { return false }
        }
    }

    // MARK: minute tick

    private func startTicking() {
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                let reference = Date().timeIntervalSinceReferenceDate
                let nextMinute = Date(timeIntervalSinceReferenceDate: (reference / 60).rounded(.down) * 60 + 60)
                guard await Self.sleep(until: nextMinute) else { return }
                guard let self else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        now = Date()
        readStatusline()
        if let lastScan, !calendar.isDate(lastScan, inSameDayAs: now) { startScan() }
    }

    // MARK: statusline file

    /// The bridge replaces the file inside this folder, which is a write event on the folder.
    private func watchStatusline() {
        let folder = AppSupport.directory()
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.readStatusline() }
        }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        statuslineWatch = source
        readStatusline()
    }

    private func readStatusline() {
        statuslineReading = StatuslineBridge.read()
        // Expiry is judged on every call (each minute tick too), not only when the file changes.
        let now = Date()
        guard let merged = SourcePicker.merge(cache: cacheReading, statusline: statuslineReading, now: now),
              merged != state.snapshot else { return }
        state.update(snapshot: merged, at: Date())
        armResetWatch()
    }

    // MARK: wake

    private func startWakeObserver() {
        wakeTask = Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(
                named: NSWorkspace.didWakeNotification)
            {
                guard let self else { return }
                // The old timers ran on a clock that counted the sleep: stop them so
                // they cannot fire at wake. Only the wake fetch below runs.
                self.now = Date()
                self.scheduleTask?.cancel()
                self.scheduleTask = nil
                if !self.resetSequenceActive {
                    self.resetTask?.cancel()
                    self.resetTask = nil
                }
                try? await Task.sleep(for: .seconds(5))
                self.now = Date()
                self.trigger(.wake)
                if !self.state.isFetching {
                    self.armResetWatch()
                    self.scheduleNext()
                }
            }
        }
    }

    // MARK: reset time passed

    /// Waits for the earliest reset time, then runs the 10 s / 60 s / 120 s retry sequence.
    private func armResetWatch() {
        guard !resetSequenceActive else { return }
        resetTask?.cancel()
        resetTask = nil
        guard let target = ResetWatch.nextTarget(state.snapshot, now: Date(), gaveUp: state.resetGaveUp) else {
            return
        }
        let delays = policy.resetRetryDelays()
        resetTask = Task { [weak self] in
            guard await Self.sleep(until: target.addingTimeInterval(delays[0])),
                  !Task.isCancelled, let self else { return }
            // No suspension between the cancellation check and this flag.
            self.resetSequenceActive = true
            await self.runResetSequence(delays: delays)
        }
    }

    private func runResetSequence(delays: [TimeInterval]) async {
        defer {
            resetSequenceActive = false
            resetTask = nil
            armResetWatch()
        }
        for (index, delay) in delays.enumerated() {
            if index > 0 {
                guard await Self.sleep(until: Date().addingTimeInterval(delay)) else { return }
            }
            trigger(.resetPassed)
            await fetchTask?.value
            if !ResetWatch.hasPassed(state.snapshot, now: Date()) { return }
        }
        state.resetGaveUp = true
    }

    // MARK: log scan

    private func startScan() {
        guard !scanning else { return }
        scanning = true
        let scanner = LogScanner(root: logsRoot, calendar: calendar)
        let moment = Date()
        Task {
            let result = await Task.detached { scanner.scan(now: moment) }.value
            state.today = result
            lastScan = moment
            scanning = false
        }
    }
}
