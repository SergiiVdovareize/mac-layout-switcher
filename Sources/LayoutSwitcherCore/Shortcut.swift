import Foundation

/// Normalized modifier flags (independent of AppKit/CoreGraphics so core logic stays portable and testable).
public struct KeyModifiers: OptionSet, Codable, Equatable, Hashable, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let control = KeyModifiers(rawValue: 1 << 0)
    public static let option  = KeyModifiers(rawValue: 1 << 1)
    public static let shift   = KeyModifiers(rawValue: 1 << 2)
    public static let command = KeyModifiers(rawValue: 1 << 3)
    public static let fn      = KeyModifiers(rawValue: 1 << 4)

    /// Standard chord modifiers (excluding Fn/Globe, which is handled distinctly).
    public static let primary: KeyModifiers = [.control, .option, .shift, .command]

    public var primaryOnly: KeyModifiers {
        intersection(.primary)
    }

    public var symbolString: String {
        var result = ""
        if contains(.control) { result += "⌃" }
        if contains(.option)  { result += "⌥" }
        if contains(.shift)   { result += "⇧" }
        if contains(.command) { result += "⌘" }
        if contains(.fn)      { result += "🌐" }
        return result
    }
}

/// Represents a user-configurable shortcut for switching layouts.
public enum KeyShortcut: Codable, Equatable, Hashable, Sendable {
    /// Standard shortcut: one or more modifiers + a regular key (e.g. Ctrl+Space, Cmd+Space).
    /// Triggers immediately on keyDown and swallows both keyDown and matching keyUp.
    case keyCombo(keyCode: UInt16, modifiers: KeyModifiers)

    /// Multi-modifier chord without a regular key (e.g. Option+Shift, Cmd+Shift, Ctrl+Shift).
    /// Triggers cleanly on modifier release if no regular key was pressed while held.
    case modifierChord(modifiers: KeyModifiers)

    /// Single specific modifier key tap (e.g. Left Cmd, Right Cmd, Left Option, Right Option).
    /// Triggers cleanly on release if pressed alone within the tap duration threshold.
    case singleModifierTap(keyCode: UInt16)

    // MARK: - Popular Presets

    public static let controlSpace = KeyShortcut.keyCombo(keyCode: VirtualKeyCode.space, modifiers: [.control])
    public static let commandSpace = KeyShortcut.keyCombo(keyCode: VirtualKeyCode.space, modifiers: [.command])
    public static let optionSpace = KeyShortcut.keyCombo(keyCode: VirtualKeyCode.space, modifiers: [.option])
    public static let optionShift = KeyShortcut.modifierChord(modifiers: [.option, .shift])
    public static let commandShift = KeyShortcut.modifierChord(modifiers: [.command, .shift])
    public static let controlShift = KeyShortcut.modifierChord(modifiers: [.control, .shift])
    public static let leftCommandTap = KeyShortcut.singleModifierTap(keyCode: VirtualKeyCode.leftCommand)
    public static let rightCommandTap = KeyShortcut.singleModifierTap(keyCode: VirtualKeyCode.rightCommand)

    public var displayString: String {
        switch self {
        case let .keyCombo(keyCode, modifiers):
            return "\(modifiers.symbolString)\(VirtualKeyCode.displayName(for: keyCode))"
        case let .modifierChord(modifiers):
            return modifiers.symbolString
        case let .singleModifierTap(keyCode):
            return VirtualKeyCode.displayName(for: keyCode)
        }
    }

    public var isValid: Bool {
        switch self {
        case let .keyCombo(keyCode, modifiers):
            return !VirtualKeyCode.isModifierKeyCode(keyCode) && (!modifiers.primaryOnly.isEmpty || isFunctionKey(keyCode))
        case let .modifierChord(modifiers):
            // Must have at least 2 primary modifiers for a chord (single modifiers use singleModifierTap)
            return modifiers.primaryOnly.rawValue.nonzeroBitCount >= 2
        case let .singleModifierTap(keyCode):
            switch keyCode {
            case VirtualKeyCode.leftCommand, VirtualKeyCode.rightCommand,
                 VirtualKeyCode.leftOption, VirtualKeyCode.rightOption,
                 VirtualKeyCode.leftControl, VirtualKeyCode.rightControl,
                 VirtualKeyCode.leftShift, VirtualKeyCode.rightShift:
                return true
            default:
                return false
            }
        }
    }

    private func isFunctionKey(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case VirtualKeyCode.f1, VirtualKeyCode.f2, VirtualKeyCode.f3, VirtualKeyCode.f4,
             VirtualKeyCode.f5, VirtualKeyCode.f6, VirtualKeyCode.f7, VirtualKeyCode.f8,
             VirtualKeyCode.f9, VirtualKeyCode.f10, VirtualKeyCode.f11, VirtualKeyCode.f12,
             VirtualKeyCode.f13, VirtualKeyCode.f14, VirtualKeyCode.f15, VirtualKeyCode.f16,
             VirtualKeyCode.f17, VirtualKeyCode.f18, VirtualKeyCode.f19, VirtualKeyCode.f20:
            return true
        default:
            return false
        }
    }
}
