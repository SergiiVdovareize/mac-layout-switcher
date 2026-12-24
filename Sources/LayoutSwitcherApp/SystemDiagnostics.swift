import AppKit
import ApplicationServices
import Carbon
import Foundation

/// Inspects macOS permissions, conflicting system shortcuts, Globe key configuration,
/// Secure Input state, and provides one-click remediation helpers.
@MainActor
final class SystemDiagnostics: ObservableObject {
    enum GlobeKeySystemAction: Int {
        case doNothing = 0
        case changeInputSource = 1
        case showEmojiAndSymbols = 2
        case startDictation = 3
        case unknown = -1

        var localizedDescription: String {
            switch self {
            case .doNothing: return "Нічого не робити (ідеально)"
            case .changeInputSource: return "Змінити джерело вводу (конфліктує з 🌐)"
            case .showEmojiAndSymbols: return "Показати емодзі та символи (конфліктує з 🌐)"
            case .startDictation: return "Почати диктування (конфліктує з 🌐)"
            case .unknown: return "Невідомо"
            }
        }
    }

    @Published private(set) var isAccessibilityGranted: Bool = false
    @Published private(set) var isSecureInputEnabled: Bool = false
    @Published private(set) var globeKeyAction: GlobeKeySystemAction = .unknown
    @Published private(set) var isFloatingIndicatorEnabled: Bool = true
    @Published private(set) var hasEnabledSystemInputHotkeys: Bool = false

    init() {
        refresh()
    }

    func refresh() {
        isAccessibilityGranted = AXIsProcessTrusted()
        isSecureInputEnabled = IsSecureEventInputEnabled()
        globeKeyAction = readGlobeKeyAction()
        isFloatingIndicatorEnabled = readFloatingIndicatorEnabled()
        hasEnabledSystemInputHotkeys = readSystemInputHotkeysEnabled()
    }

    func promptAccessibilityPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func openKeyboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Sets macOS "Press 🌐 key to" -> "Do Nothing" (AppleFnUsageType = 0).
    func setGlobeKeyToDoNothing() {
        runDefaults(["write", "com.apple.HIToolbox", "AppleFnUsageType", "-int", "0"])
        refresh()
    }

    /// Disables the macOS Sonoma+ floating language indicator pill near the text cursor.
    func setFloatingIndicator(enabled: Bool) {
        runDefaults(["write", "kCFPreferencesAnyApplication", "TSMLanguageIndicatorEnabled", "-bool", enabled ? "true" : "false"])
        runCommand("/usr/bin/killall", arguments: ["cfprefsd"])
        runCommand("/usr/bin/killall", arguments: ["-9", "CursorUIViewService"])
        refresh()
    }

    // MARK: - Private Readers

    private func readGlobeKeyAction() -> GlobeKeySystemAction {
        guard let defaults = UserDefaults(suiteName: "com.apple.HIToolbox"),
              defaults.object(forKey: "AppleFnUsageType") != nil else {
            return .doNothing
        }
        let val = defaults.integer(forKey: "AppleFnUsageType")
        return GlobeKeySystemAction(rawValue: val) ?? .unknown
    }

    private func readFloatingIndicatorEnabled() -> Bool {
        if let val = CFPreferencesCopyValue(
            "TSMLanguageIndicatorEnabled" as CFString,
            kCFPreferencesAnyApplication,
            kCFPreferencesCurrentUser,
            kCFPreferencesAnyHost
        ) as? Bool {
            return val
        }
        return true
    }

    private func readSystemInputHotkeysEnabled() -> Bool {
        guard let defaults = UserDefaults(suiteName: "com.apple.symbolichotkeys"),
              let dict = defaults.dictionary(forKey: "AppleSymbolicHotKeys") else {
            return false
        }

        // 60 = Select the previous input source, 61 = Select next source in Input menu
        for key in ["60", "61"] {
            if let entry = dict[key] as? [String: Any],
               let enabled = entry["enabled"] as? Bool,
               enabled {
                return true
            }
        }
        return false
    }

    private func runDefaults(_ arguments: [String]) {
        runCommand("/usr/bin/defaults", arguments: arguments)
    }

    private func runCommand(_ path: String, arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        try? process.run()
        process.waitUntilExit()
    }
}
