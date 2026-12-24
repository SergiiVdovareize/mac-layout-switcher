import AppKit
import Foundation
import LayoutSwitcherCore

/// Persists per-language typing statistics locally in Application Support
/// with in-memory tracking and periodic background disk flushes.
@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var snapshot: TypingStatsSnapshot

    private let tracker: TypingStatsTracker
    private let fileURL: URL
    private let ioQueue = DispatchQueue(label: "dev.sergiivdovareize.layout-switcher.stats-io", qos: .utility)
    private var saveTimer: Timer?
    private var sleepObserver: NSObjectProtocol?
    private var isDirty = false

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        let dir = appSupport.appendingPathComponent("LayoutSwitcher", isDirectory: true)
        self.fileURL = dir.appendingPathComponent("stats.json")

        let loaded = Self.loadSnapshot(from: self.fileURL)
        self.tracker = TypingStatsTracker(snapshot: loaded, idleTimeout: 10.0)
        self.snapshot = loaded

        startSaveTimer()
        observeSleep()
    }

    deinit {
        saveTimer?.invalidate()
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
        }
    }

    func recordKeyDown(keyCode: UInt16, modifiers: KeyModifiers, isAutoRepeat: Bool, layoutShortCode: String?) {
        let counted = tracker.recordKeyDown(
            keyCode: keyCode,
            modifiers: modifiers,
            isAutoRepeat: isAutoRepeat,
            layoutShortCode: layoutShortCode,
            timestamp: ProcessInfo.processInfo.systemUptime
        )
        if counted {
            isDirty = true
        }
    }

    func recordLayoutChanged(to shortCode: String?) {
        let before = tracker.snapshot
        tracker.handleLayoutChanged(to: shortCode, timestamp: ProcessInfo.processInfo.systemUptime)
        if tracker.snapshot != before {
            isDirty = true
        }
    }

    func refreshForDisplay() {
        tracker.flushElapsed(at: ProcessInfo.processInfo.systemUptime)
        snapshot = tracker.snapshot
    }

    func pauseSessionAndSave() {
        tracker.pauseSession(at: ProcessInfo.processInfo.systemUptime)
        snapshot = tracker.snapshot
        saveToDisk(sync: true)
    }

    func reset() {
        tracker.reset()
        snapshot = tracker.snapshot
        isDirty = true
        saveToDisk(sync: false)
    }

    // MARK: - Private

    private func startSaveTimer() {
        let timer = Timer(timeInterval: 20.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.tracker.flushElapsed(at: ProcessInfo.processInfo.systemUptime)
                if self.snapshot != self.tracker.snapshot {
                    self.snapshot = self.tracker.snapshot
                }
                if self.isDirty {
                    self.saveToDisk(sync: false)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        saveTimer = timer
    }

    private func observeSleep() {
        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.pauseSessionAndSave()
            }
        }
    }

    private func saveToDisk(sync: Bool) {
        guard let data = try? JSONEncoder().encode(tracker.snapshot) else { return }
        isDirty = false
        let url = fileURL

        let work: @Sendable () -> Void = {
            let dir = url.deletingLastPathComponent()
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try? data.write(to: url, options: [.atomic])
        }

        if sync {
            ioQueue.sync(execute: work)
        } else {
            ioQueue.async(execute: work)
        }
    }

    private static func loadSnapshot(from url: URL) -> TypingStatsSnapshot {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(TypingStatsSnapshot.self, from: data) else {
            return TypingStatsSnapshot()
        }
        return decoded
    }
}
