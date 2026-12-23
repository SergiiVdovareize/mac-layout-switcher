import AppKit
import Foundation
import LayoutSwitcherCore

/// Optionally remembers the last active allowed keyboard layout for each application
/// and restores it when switching back to that application.
final class PerAppLayoutTracker {
    private var isEnabled: Bool = false
    private var layoutByBundleID: [String: String] = [:]
    private weak var inputSourceManager: InputSourceManager?
    private var observer: NSObjectProtocol?

    init(inputSourceManager: InputSourceManager) {
        self.inputSourceManager = inputSourceManager
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            self?.handleAppActivated(notification)
        }
    }

    deinit {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
    }

    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
    }

    func recordLayoutForFrontmostApp(_ layout: KeyboardLayout) {
        guard isEnabled,
              LanguageFilter.isAllowed(layout),
              let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier else {
            return
        }
        layoutByBundleID[bundleID] = layout.id
    }

    private func handleAppActivated(_ notification: Notification) {
        guard isEnabled,
              let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bundleID = app.bundleIdentifier,
              let savedLayoutID = layoutByBundleID[bundleID] else {
            return
        }

        if inputSourceManager?.currentLayout?.id != savedLayoutID {
            _ = inputSourceManager?.selectLayout(id: savedLayoutID)
        }
    }
}
