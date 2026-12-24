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
    public var showCursorIndicator: Bool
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
        showCursorIndicator: Bool = true,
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
        self.showCursorIndicator = showCursorIndicator
        self.useHIDEventTap = useHIDEventTap
        self.preferredOrder = preferredOrder
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        globeKeyEnabled = try c.decodeIfPresent(Bool.self, forKey: .globeKeyEnabled) ?? true
        globeTapMaxDurationMs = try c.decodeIfPresent(Int.self, forKey: .globeTapMaxDurationMs) ?? 350
        cycleShortcut = try c.decodeIfPresent(KeyShortcut.self, forKey: .cycleShortcut)
        secondaryCycleShortcut = try c.decodeIfPresent(KeyShortcut.self, forKey: .secondaryCycleShortcut)
        capsLockSwitchEnabled = try c.decodeIfPresent(Bool.self, forKey: .capsLockSwitchEnabled) ?? false
        capsLockHoldThresholdMs = try c.decodeIfPresent(Int.self, forKey: .capsLockHoldThresholdMs) ?? 350
        modifierTapMaxDurationMs = try c.decodeIfPresent(Int.self, forKey: .modifierTapMaxDurationMs) ?? 400
        perLayoutShortcuts = try c.decodeIfPresent([String: KeyShortcut].self, forKey: .perLayoutShortcuts) ?? [:]
        perAppMemoryEnabled = try c.decodeIfPresent(Bool.self, forKey: .perAppMemoryEnabled) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        showCodeInMenuBar = try c.decodeIfPresent(Bool.self, forKey: .showCodeInMenuBar) ?? true
        showCursorIndicator = try c.decodeIfPresent(Bool.self, forKey: .showCursorIndicator) ?? true
        useHIDEventTap = try c.decodeIfPresent(Bool.self, forKey: .useHIDEventTap) ?? false
        preferredOrder = try c.decodeIfPresent([String].self, forKey: .preferredOrder) ?? []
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
