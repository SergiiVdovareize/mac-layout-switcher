import Foundation

/// Normalized keyboard event fed into the deterministic state machine.
public struct RawKeyEvent: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case keyDown
        case keyUp
        case flagsChanged
    }

    public let kind: Kind
    public let keyCode: UInt16
    public let modifiers: KeyModifiers
    public let isAutoRepeat: Bool
    public let timestamp: TimeInterval

    public init(
        kind: Kind,
        keyCode: UInt16,
        modifiers: KeyModifiers,
        isAutoRepeat: Bool = false,
        timestamp: TimeInterval
    ) {
        self.kind = kind
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.isAutoRepeat = isAutoRepeat
        self.timestamp = timestamp
    }
}

/// Action emitted by the state machine in response to an event.
public enum SwitchAction: Equatable, Sendable {
    case none
    case switchNext
    case switchNextResettingCapsLock
    case selectLayout(id: String)
    case toggleCapsLockHardware
}

/// Result of processing a single keyboard event.
public struct EventDecision: Equatable, Sendable {
    public let action: SwitchAction
    public let shouldConsume: Bool

    public init(action: SwitchAction = .none, shouldConsume: Bool = false) {
        self.action = action
        self.shouldConsume = shouldConsume
    }

    public static let passThrough = EventDecision(action: .none, shouldConsume: false)
}

/// Ultra-fast, zero-allocation-friendly state machine for Globe/Fn tap,
/// key-combo interception, modifier-only chords, single-side modifier taps, and Caps Lock switching.
///
/// Key design properties for fast typists:
/// - Key combos (e.g. Ctrl+Space, Cmd+Space) fire synchronously on `keyDown` and swallow both `keyDown` & `keyUp`.
/// - Rollover protection: `keyUp` of a previously typed character while Fn or a modifier is held
///   does NOT cancel the tap — only a NEW `keyDown` cancels tap-on-release gestures.
public final class KeyEventStateMachine {
    public var settings: SwitcherSettings

    // Globe / Fn tracking
    private var fnIsDown = false
    private var fnDownTimestamp: TimeInterval = 0
    private var fnDirty = false

    // Modifier chord / single-modifier tap tracking
    private var modifierGestureActive = false
    private var modifierGestureStart: TimeInterval = 0
    private var modifierGestureDirty = false
    private var modifierGesturePeakModifiers: KeyModifiers = []
    private var modifierGestureDownKeyCodes: [UInt16] = []

    // Caps Lock tracking
    private var capsLockDownTimestamp: TimeInterval?
    private var capsLockDirty = false

    // Swallowed keyDown keyCodes whose matching keyUp should also be swallowed
    private var swallowedKeyCodes: Set<UInt16> = []

    public init(settings: SwitcherSettings = .default) {
        self.settings = settings
    }

    public func reset() {
        fnIsDown = false
        fnDownTimestamp = 0
        fnDirty = false
        modifierGestureActive = false
        modifierGestureStart = 0
        modifierGestureDirty = false
        modifierGesturePeakModifiers = []
        modifierGestureDownKeyCodes.removeAll(keepingCapacity: true)
        capsLockDownTimestamp = nil
        capsLockDirty = false
        swallowedKeyCodes.removeAll(keepingCapacity: true)
    }

    public func process(_ event: RawKeyEvent) -> EventDecision {
        guard settings.isEnabled else {
            return .passThrough
        }

        switch event.kind {
        case .keyDown:
            return handleKeyDown(event)
        case .keyUp:
            return handleKeyUp(event)
        case .flagsChanged:
            return handleFlagsChanged(event)
        }
    }

    // MARK: - Key Down / Key Up

    private func handleKeyDown(_ event: RawKeyEvent) -> EventDecision {
        // Any regular key pressed while Fn, modifiers, or Caps Lock are held marks those tap gestures dirty.
        if fnIsDown {
            fnDirty = true
        }
        if modifierGestureActive {
            modifierGestureDirty = true
        }
        if capsLockDownTimestamp != nil {
            capsLockDirty = true
        }

        // Check key-combo shortcuts (direct per-layout first, then cycle shortcuts).
        let activePrimary = event.modifiers.primaryOnly
        if let matchedAction = matchKeyCombo(keyCode: event.keyCode, modifiers: activePrimary) {
            swallowedKeyCodes.insert(event.keyCode)
            if event.isAutoRepeat {
                // Swallow key repeat so spaces/characters never leak, without spamming switches.
                return EventDecision(action: .none, shouldConsume: true)
            }
            return EventDecision(action: matchedAction, shouldConsume: true)
        }

        return .passThrough
    }

    private func handleKeyUp(_ event: RawKeyEvent) -> EventDecision {
        // Notice: We intentionally do NOT mark fnDirty / modifierGestureDirty on keyUp,
        // so fast-typing rollover (releasing the previous letter right after pressing Fn/modifier) works cleanly!
        if swallowedKeyCodes.remove(event.keyCode) != nil {
            return EventDecision(action: .none, shouldConsume: true)
        }
        return .passThrough
    }

    // MARK: - Flags Changed (Modifiers, Globe/Fn, Caps Lock)

    private func handleFlagsChanged(_ event: RawKeyEvent) -> EventDecision {
        // 1. Caps Lock handling (keyCode == 57)
        if event.keyCode == VirtualKeyCode.capsLock && settings.capsLockSwitchEnabled {
            return handleCapsLockFlagsChanged(event)
        }

        // 2. Globe / Fn handling (keyCode == 63 or .fn flag transitions)
        let fnDecision = handleFnFlagsChanged(event)
        if fnDecision.action != .none {
            return fnDecision
        }

        // 3. Primary modifier chord & single-side modifier tap tracking
        let modDecision = handlePrimaryModifierFlagsChanged(event)
        return modDecision
    }

    private func handleCapsLockFlagsChanged(_ event: RawKeyEvent) -> EventDecision {
        // On macOS, Caps Lock generates a flagsChanged event on press AND on release.
        // Guard with a 3-second ceiling so an unpaired press (e.g. across Secure Input) never desyncs.
        if let downTime = capsLockDownTimestamp, (event.timestamp - downTime) <= 3.0 {
            let heldDuration = event.timestamp - downTime
            let wasDirty = capsLockDirty
            capsLockDownTimestamp = nil
            capsLockDirty = false

            if !wasDirty && heldDuration < settings.capsLockHoldThresholdSeconds {
                // Short tap: instant layout switch + hardware Caps Lock reset
                return EventDecision(action: .switchNextResettingCapsLock, shouldConsume: true)
            } else if !wasDirty {
                // Deliberate long hold: toggle actual Caps Lock state
                return EventDecision(action: .toggleCapsLockHardware, shouldConsume: true)
            }
            return EventDecision(action: .none, shouldConsume: true)
        } else {
            capsLockDownTimestamp = event.timestamp
            capsLockDirty = false
            return EventDecision(action: .none, shouldConsume: true)
        }
    }

    private func handleFnFlagsChanged(_ event: RawKeyEvent) -> EventDecision {
        let nowHasFn = event.modifiers.contains(.fn)

        // If another primary modifier is pressed while Fn is down, treat Fn as modifier (e.g. Fn+Ctrl+...)
        if fnIsDown && !event.modifiers.primaryOnly.isEmpty {
            fnDirty = true
        }

        if event.keyCode == VirtualKeyCode.functionKey {
            if nowHasFn && !fnIsDown {
                fnIsDown = true
                fnDownTimestamp = event.timestamp
                fnDirty = !event.modifiers.primaryOnly.isEmpty
                // Also dirty any concurrent primary modifier gesture
                if modifierGestureActive {
                    modifierGestureDirty = true
                }
                return .passThrough
            } else if !nowHasFn && fnIsDown {
                let elapsed = event.timestamp - fnDownTimestamp
                let shouldSwitch = settings.globeKeyEnabled
                    && !fnDirty
                    && elapsed <= settings.globeTapMaxDurationSeconds

                fnIsDown = false
                fnDownTimestamp = 0
                fnDirty = false

                if shouldSwitch {
                    return EventDecision(action: .switchNext, shouldConsume: true)
                }
                return .passThrough
            }
        } else {
            // Sync fnIsDown if fn state changed indirectly (e.g. after sleep or focus change)
            if fnIsDown && !nowHasFn {
                fnIsDown = false
                fnDirty = false
            }
        }

        return .passThrough
    }

    private func handlePrimaryModifierFlagsChanged(_ event: RawKeyEvent) -> EventDecision {
        let primary = event.modifiers.primaryOnly

        if !primary.isEmpty {
            if !modifierGestureActive {
                modifierGestureActive = true
                modifierGestureStart = event.timestamp
                modifierGestureDirty = fnIsDown
                modifierGesturePeakModifiers = primary
                modifierGestureDownKeyCodes = isPrimaryModifierKeyCode(event.keyCode) ? [event.keyCode] : []
            } else {
                modifierGesturePeakModifiers.formUnion(primary)
                if isPrimaryModifierKeyCode(event.keyCode) && !modifierGestureDownKeyCodes.contains(event.keyCode) {
                    modifierGestureDownKeyCodes.append(event.keyCode)
                }
            }
            return .passThrough
        }

        // All primary modifiers have just been released!
        guard modifierGestureActive else {
            return .passThrough
        }

        let elapsed = event.timestamp - modifierGestureStart
        let wasDirty = modifierGestureDirty
        let peakModifiers = modifierGesturePeakModifiers
        let downKeyCodes = modifierGestureDownKeyCodes

        modifierGestureActive = false
        modifierGestureStart = 0
        modifierGestureDirty = false
        modifierGesturePeakModifiers = []
        modifierGestureDownKeyCodes.removeAll(keepingCapacity: true)

        guard !wasDirty, elapsed <= settings.modifierTapMaxDurationSeconds else {
            return .passThrough
        }

        // 1. Single-side modifier tap (exactly one modifier key was pressed and released alone)
        if peakModifiers.rawValue.nonzeroBitCount == 1, downKeyCodes.count == 1 {
            let tappedKeyCode = downKeyCodes[0]
            if let action = matchSingleModifierTap(keyCode: tappedKeyCode) {
                return EventDecision(action: action, shouldConsume: false)
            }
        }

        // 2. Multi-modifier chord (e.g. Option+Shift, Command+Shift, Control+Shift)
        if peakModifiers.rawValue.nonzeroBitCount >= 2 {
            if let action = matchModifierChord(modifiers: peakModifiers) {
                return EventDecision(action: action, shouldConsume: false)
            }
        }

        return .passThrough
    }

    // MARK: - Shortcut Matching

    private func allConfiguredBindings() -> [(KeyShortcut, SwitchAction)] {
        var result: [(KeyShortcut, SwitchAction)] = []

        // Direct per-layout shortcuts take priority (sorted by layout ID for determinism)
        for layoutID in settings.perLayoutShortcuts.keys.sorted() {
            if let shortcut = settings.perLayoutShortcuts[layoutID], shortcut.isValid {
                result.append((shortcut, .selectLayout(id: layoutID)))
            }
        }

        if let primary = settings.cycleShortcut, primary.isValid {
            result.append((primary, .switchNext))
        }

        if let secondary = settings.secondaryCycleShortcut, secondary.isValid {
            result.append((secondary, .switchNext))
        }

        return result
    }

    private func matchKeyCombo(keyCode: UInt16, modifiers: KeyModifiers) -> SwitchAction? {
        for (shortcut, action) in allConfiguredBindings() {
            if case let .keyCombo(expectedKeyCode, expectedModifiers) = shortcut,
               expectedKeyCode == keyCode,
               expectedModifiers.primaryOnly == modifiers {
                return action
            }
        }
        return nil
    }

    private func matchModifierChord(modifiers: KeyModifiers) -> SwitchAction? {
        for (shortcut, action) in allConfiguredBindings() {
            if case let .modifierChord(expectedModifiers) = shortcut,
               expectedModifiers.primaryOnly == modifiers {
                return action
            }
        }
        return nil
    }

    private func matchSingleModifierTap(keyCode: UInt16) -> SwitchAction? {
        for (shortcut, action) in allConfiguredBindings() {
            if case let .singleModifierTap(expectedKeyCode) = shortcut,
               expectedKeyCode == keyCode {
                return action
            }
        }
        return nil
    }

    private func isPrimaryModifierKeyCode(_ keyCode: UInt16) -> Bool {
        switch keyCode {
        case VirtualKeyCode.leftCommand, VirtualKeyCode.rightCommand,
             VirtualKeyCode.leftShift, VirtualKeyCode.rightShift,
             VirtualKeyCode.leftOption, VirtualKeyCode.rightOption,
             VirtualKeyCode.leftControl, VirtualKeyCode.rightControl:
            return true
        default:
            return false
        }
    }
}
