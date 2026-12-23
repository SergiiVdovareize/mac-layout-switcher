import Foundation

/// Persistent user configuration for the layout switcher.
public struct SwitcherSettings: Codable, Equatable, Sendable {
    public var isEnabled: Bool
    public var globeKeyEnabled: Bool
    public var globeTapMaxDurationMs: Int
    public var cycleShortcut: KeyShortcut?
    public var secondaryCycleShortcut: KeyShortcut?
    public var capsLockSwitchEnabled: Bool
    public var capsLockHoldThresholdMs: Int
    public var modifierTapMaxDurationMs: Int
    public var perLayoutShortcuts: [String: KeyShortcut]
    public var perAppMemoryEnabled: Bool
    public var launchAtLogin: Bool
    public var showCodeInMenuBar: Bool
    public var useHIDEventTap: Bool
    public var preferredOrder: [String]

    public init(
        isEnabled: Bool = true,
        globeKeyEnabled: Bool = true,
        globeTapMaxDurationMs: Int = 350,
        cycleShortcut: KeyShortcut? = .controlSpace,
        secondaryCycleShortcut: KeyShortcut? = nil,
        capsLockSwitchEnabled: Bool = false,
        capsLockHoldThresholdMs: Int = 350,
        modifierTapMaxDurationMs: Int = 400,
        perLayoutShortcuts: [String: KeyShortcut] = [:],
        perAppMemoryEnabled: Bool = false,
        launchAtLogin: Bool = false,
        showCodeInMenuBar: Bool = true,
        useHIDEventTap: Bool = false,
        preferredOrder: [String] = []
    ) {
        self.isEnabled = isEnabled
        self.globeKeyEnabled = globeKeyEnabled
        self.globeTapMaxDurationMs = globeTapMaxDurationMs
        self.cycleShortcut = cycleShortcut
        self.secondaryCycleShortcut = secondaryCycleShortcut
        self.capsLockSwitchEnabled = capsLockSwitchEnabled
        self.capsLockHoldThresholdMs = capsLockHoldThresholdMs
        self.modifierTapMaxDurationMs = modifierTapMaxDurationMs
        self.perLayoutShortcuts = perLayoutShortcuts
        self.perAppMemoryEnabled = perAppMemoryEnabled
        self.launchAtLogin = launchAtLogin
        self.showCodeInMenuBar = showCodeInMenuBar
        self.useHIDEventTap = useHIDEventTap
        self.preferredOrder = preferredOrder
    }

    public static let `default` = SwitcherSettings()

    public var globeTapMaxDurationSeconds: TimeInterval {
        TimeInterval(max(100, min(1000, globeTapMaxDurationMs))) / 1000.0
    }

    public var modifierTapMaxDurationSeconds: TimeInterval {
        TimeInterval(max(100, min(1000, modifierTapMaxDurationMs))) / 1000.0
    }

    public var capsLockHoldThresholdSeconds: TimeInterval {
        TimeInterval(max(150, min(1000, capsLockHoldThresholdMs))) / 1000.0
    }
}
