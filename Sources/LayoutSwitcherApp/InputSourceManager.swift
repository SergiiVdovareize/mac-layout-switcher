import Carbon
import Foundation
import LayoutSwitcherCore

/// Manages macOS Carbon Text Input Sources with in-memory caching for sub-5ms switching
/// and strict exclusion of Russian keyboard layouts.
final class InputSourceManager: ObservableObject {
    @Published private(set) var availableLayouts: [KeyboardLayout] = []
    @Published private(set) var currentLayout: KeyboardLayout?
    @Published private(set) var hasExcludedLayoutsInSystem: Bool = false

    private var sourceByID: [String: TISInputSource] = [:]
    private var preferredOrder: [String] = []

    // Fast-switch optimistic guard to avoid stale TISCopyCurrentKeyboardInputSource
    // when switching twice within <200ms while typing rapidly.
    private var optimisticLayoutID: String?
    private var optimisticTimestamp: TimeInterval = 0
    private let optimisticTTL: TimeInterval = 0.25

    var onLayoutChanged: ((KeyboardLayout) -> Void)?

    init() {
        reloadAvailableLayouts()
        refreshCurrentLayout(clearOptimistic: true)
        observeSystemNotifications()
    }

    deinit {
        DistributedNotificationCenter.default().removeObserver(self)
    }

    func updatePreferredOrder(_ order: [String]) {
        preferredOrder = order
        reloadAvailableLayouts()
    }

    func reloadAvailableLayouts() {
        guard let cfList = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] else {
            return
        }

        var rawLayouts: [KeyboardLayout] = []
        var map: [String: TISInputSource] = [:]
        var excludedFound = false

        for source in cfList {
            guard let category = stringProperty(source, key: kTISPropertyInputSourceCategory),
                  category == (kTISCategoryKeyboardInputSource as String) else {
                continue
            }
            guard boolProperty(source, key: kTISPropertyInputSourceIsSelectCapable),
                  boolProperty(source, key: kTISPropertyInputSourceIsEnabled) else {
                continue
            }
            guard let id = stringProperty(source, key: kTISPropertyInputSourceID) else { continue }
            let name = stringProperty(source, key: kTISPropertyLocalizedName) ?? id
            let languages = languagesProperty(source)

            if LanguageFilter.isExcluded(id: id, localizedName: name, languages: languages) {
                excludedFound = true
                continue
            }

            let layout = KeyboardLayout(id: id, localizedName: name, languages: languages)
            rawLayouts.append(layout)
            map[id] = source
        }

        let ordered = LayoutCycler.orderedLayouts(available: rawLayouts, preferredOrder: preferredOrder)
        self.sourceByID = map
        self.availableLayouts = ordered
        self.hasExcludedLayoutsInSystem = excludedFound
    }

    func refreshCurrentLayout(clearOptimistic: Bool = false) {
        if clearOptimistic {
            optimisticLayoutID = nil
            optimisticTimestamp = 0
        }

        let currentSource = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
        guard let currentID = stringProperty(currentSource, key: kTISPropertyInputSourceID) else {
            return
        }

        if let cached = availableLayouts.first(where: { $0.id == currentID }) {
            if currentLayout?.id != cached.id {
                currentLayout = cached
                onLayoutChanged?(cached)
            }
            return
        }

        let name = stringProperty(currentSource, key: kTISPropertyLocalizedName) ?? currentID
        let languages = languagesProperty(currentSource)

        if LanguageFilter.isExcluded(id: currentID, localizedName: name, languages: languages) {
            // Never expose or treat excluded layouts as supported active layouts.
            currentLayout = nil
            return
        }

        let fallback = KeyboardLayout(id: currentID, localizedName: name, languages: languages)
        if currentLayout?.id != fallback.id {
            currentLayout = fallback
            onLayoutChanged?(fallback)
        }
    }

    /// Synchronously switches to the next allowed keyboard layout.
    /// Must be called on the main thread (CGEventTap runs on main RunLoop).
    @discardableResult
    func switchToNextLayout() -> KeyboardLayout? {
        if availableLayouts.isEmpty {
            reloadAvailableLayouts()
        }

        let now = ProcessInfo.processInfo.systemUptime
        let activeID: String?
        if let optID = optimisticLayoutID, (now - optimisticTimestamp) < optimisticTTL {
            activeID = optID
        } else {
            let currentSource = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
            activeID = stringProperty(currentSource, key: kTISPropertyInputSourceID)
        }

        guard let next = LayoutCycler.nextLayout(after: activeID, in: availableLayouts) else {
            return nil
        }

        return selectLayout(id: next.id)
    }

    /// Synchronously selects a specific allowed keyboard layout by its input source ID.
    @discardableResult
    func selectLayout(id: String) -> KeyboardLayout? {
        if LanguageFilter.isExcluded(id: id, localizedName: id, languages: []) {
            return nil
        }

        if sourceByID[id] == nil {
            reloadAvailableLayouts()
        }

        guard let targetSource = sourceByID[id],
              let targetLayout = availableLayouts.first(where: { $0.id == id }) else {
            return nil
        }

        let status = TISSelectInputSource(targetSource)
        if status == noErr {
            optimisticLayoutID = targetLayout.id
            optimisticTimestamp = ProcessInfo.processInfo.systemUptime
            if currentLayout?.id != targetLayout.id {
                currentLayout = targetLayout
                onLayoutChanged?(targetLayout)
            }
            return targetLayout
        }

        // Refresh cache once if TISInputSource handle went stale
        reloadAvailableLayouts()
        if let refreshedSource = sourceByID[id], TISSelectInputSource(refreshedSource) == noErr {
            optimisticLayoutID = targetLayout.id
            optimisticTimestamp = ProcessInfo.processInfo.systemUptime
            currentLayout = targetLayout
            onLayoutChanged?(targetLayout)
            return targetLayout
        }

        return nil
    }

    // MARK: - Notifications & Helpers

    private func observeSystemNotifications() {
        let center = DistributedNotificationCenter.default()

        center.addObserver(
            forName: NSNotification.Name(rawValue: kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.refreshCurrentLayout(clearOptimistic: true)
        }

        center.addObserver(
            forName: NSNotification.Name(rawValue: kTISNotifyEnabledKeyboardInputSourcesChanged as String),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.reloadAvailableLayouts()
            self?.refreshCurrentLayout(clearOptimistic: true)
        }
    }

    private func stringProperty(_ source: TISInputSource, key: CFString) -> String? {
        guard let rawPtr = TISGetInputSourceProperty(source, key) else { return nil }
        return Unmanaged<CFString>.fromOpaque(rawPtr).takeUnretainedValue() as String
    }

    private func boolProperty(_ source: TISInputSource, key: CFString) -> Bool {
        guard let rawPtr = TISGetInputSourceProperty(source, key) else { return false }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(rawPtr).takeUnretainedValue())
    }

    private func languagesProperty(_ source: TISInputSource) -> [String] {
        guard let rawPtr = TISGetInputSourceProperty(source, kTISPropertyInputSourceLanguages) else {
            return []
        }
        return Unmanaged<CFArray>.fromOpaque(rawPtr).takeUnretainedValue() as? [String] ?? []
    }

    static func printDiagnostics() {
        print("Accessibility trusted: \(AXIsProcessTrusted())")
        print("Secure Event Input: \(IsSecureEventInputEnabled())")
        if let list = TISCreateInputSourceList(nil, false)?.takeRetainedValue() as? [TISInputSource] {
            for s in list {
                let str = { (k: CFString) -> String in
                    guard let p = TISGetInputSourceProperty(s, k) else { return "nil" }
                    return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String
                }
                let boolVal = { (k: CFString) -> Bool in
                    guard let p = TISGetInputSourceProperty(s, k) else { return false }
                    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(p).takeUnretainedValue())
                }
                let langs: [String] = {
                    guard let p = TISGetInputSourceProperty(s, kTISPropertyInputSourceLanguages) else { return [] }
                    return Unmanaged<CFArray>.fromOpaque(p).takeUnretainedValue() as? [String] ?? []
                }()
                let id = str(kTISPropertyInputSourceID)
                let name = str(kTISPropertyLocalizedName)
                let cat = str(kTISPropertyInputSourceCategory)
                let sel = boolVal(kTISPropertyInputSourceIsSelectCapable)
                let en = boolVal(kTISPropertyInputSourceIsEnabled)
                let excluded = LanguageFilter.isExcluded(id: id, localizedName: name, languages: langs)
                print("id=\(id) | name=\(name) | cat=\(cat) | sel=\(sel) | en=\(en) | langs=\(langs) | excluded=\(excluded)")
            }
        }
    }
}
