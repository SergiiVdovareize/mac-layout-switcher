import Foundation

public enum CursorIndicatorPosition: String, Codable, CaseIterable, Sendable {
    case above
    case below
    case right
    case left

    public var displayName: String {
        switch self {
        case .above: return "Зверху"
        case .below: return "Знизу"
        case .right: return "Праворуч"
        case .left: return "Ліворуч"
        }
    }
}

public enum CursorIndicatorStyle: String, Codable, CaseIterable, Sendable {
    case accent
    case glass
    case dark
    case light

    public var displayName: String {
        switch self {
        case .accent: return "Акцентний"
        case .glass: return "Скло"
        case .dark: return "Темний"
        case .light: return "Світлий"
        }
    }
}

public enum CursorIndicatorSize: String, Codable, CaseIterable, Sendable {
    case compact
    case medium
    case large

    public var displayName: String {
        switch self {
        case .compact: return "Малий"
        case .medium: return "Середній"
        case .large: return "Великий"
        }
    }
}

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
    public var cursorIndicatorPosition: CursorIndicatorPosition
    public var cursorIndicatorStyle: CursorIndicatorStyle
    public var cursorIndicatorSize: CursorIndicatorSize
    public var cursorIndicatorDurationMs: Int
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
        cursorIndicatorPosition: CursorIndicatorPosition = .above,
        cursorIndicatorStyle: CursorIndicatorStyle = .accent,
        cursorIndicatorSize: CursorIndicatorSize = .medium,
        cursorIndicatorDurationMs: Int = 650,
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
        self.cursorIndicatorPosition = cursorIndicatorPosition
        self.cursorIndicatorStyle = cursorIndicatorStyle
        self.cursorIndicatorSize = cursorIndicatorSize
        self.cursorIndicatorDurationMs = cursorIndicatorDurationMs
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
        cursorIndicatorPosition = try c.decodeIfPresent(CursorIndicatorPosition.self, forKey: .cursorIndicatorPosition) ?? .above
        cursorIndicatorStyle = try c.decodeIfPresent(CursorIndicatorStyle.self, forKey: .cursorIndicatorStyle) ?? .accent
        cursorIndicatorSize = try c.decodeIfPresent(CursorIndicatorSize.self, forKey: .cursorIndicatorSize) ?? .medium
        cursorIndicatorDurationMs = try c.decodeIfPresent(Int.self, forKey: .cursorIndicatorDurationMs) ?? 650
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

    public var cursorIndicatorDurationSeconds: TimeInterval {
        TimeInterval(max(200, min(2500, cursorIndicatorDurationMs))) / 1000.0
    }
}
