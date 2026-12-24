import ApplicationServices
import Carbon
import Foundation
import LayoutSwitcherCore

/// Owns the macOS Quartz CGEventTap on the main run loop for zero-hop,
/// synchronous keyboard layout switching and shortcut interception.
final class EventTapController: ObservableObject {
    @Published private(set) var isTapActive: Bool = false
    @Published private(set) var isRecordingShortcut: Bool = false
    @Published private(set) var lastError: String?

    private let stateMachine = KeyEventStateMachine()
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var watchdogTimer: Timer?
    private var useHIDTap: Bool = false

    // Shortcut recorder state
    private var recordCompletion: ((KeyShortcut?) -> Void)?
    private var recordingPeakModifiers: KeyModifiers = []
    private var recordingModifierKeyCodes: [UInt16] = []
    private var recordingUsedRegularKey = false

    var onAction: ((SwitchAction) -> Void)?
    var onKeyDownForStats: ((UInt16, KeyModifiers, Bool) -> Void)?
    var onStatusRefreshNeeded: (() -> Void)?

    init() {
        startWatchdog()
    }

    deinit {
        watchdogTimer?.invalidate()
        stop()
    }

    func updateSettings(_ settings: SwitcherSettings) {
        let tapLocationChanged = (useHIDTap != settings.useHIDEventTap)
        useHIDTap = settings.useHIDEventTap
        stateMachine.settings = settings
        if tapLocationChanged && eventTap != nil {
            restart()
        }
    }

    func start() {
        guard eventTap == nil else {
            ensureTapEnabled()
            return
        }

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.flagsChanged.rawValue)

        let tapLocation: CGEventTapLocation = useHIDTap ? .cghidEventTap : .cgSessionEventTap
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        let callback: CGEventTapCallBack = { _, type, event, refcon in
            guard let refcon else {
                return Unmanaged.passUnretained(event)
            }
            let controller = Unmanaged<EventTapController>.fromOpaque(refcon).takeUnretainedValue()
            return controller.handleTapEvent(type: type, event: event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: tapLocation,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: userInfo
        ) else {
            isTapActive = false
            lastError = "Не вдалося запустити перехоплювач клавіш. Надайте дозвіл Accessibility."
            return
        }

        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            isTapActive = false
            lastError = "Не вдалося підключити RunLoopSource."
            return
        }

        eventTap = tap
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        isTapActive = CGEvent.tapIsEnabled(tap: tap)
        lastError = nil
    }

    func stop() {
        cancelRecording()
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        isTapActive = false
        stateMachine.reset()
    }

    func restart() {
        stop()
        start()
    }

    // MARK: - Shortcut Recording

    func beginRecordingShortcut(completion: @escaping (KeyShortcut?) -> Void) {
        cancelRecording()
        recordCompletion = completion
        recordingPeakModifiers = []
        recordingModifierKeyCodes = []
        recordingUsedRegularKey = false
        isRecordingShortcut = true
        stateMachine.reset()
    }

    func cancelRecording() {
        guard isRecordingShortcut else { return }
        let completion = recordCompletion
        recordCompletion = nil
        recordingPeakModifiers = []
        recordingModifierKeyCodes = []
        recordingUsedRegularKey = false
        isRecordingShortcut = false
        completion?(nil)
    }

    private func finishRecording(with shortcut: KeyShortcut?) {
        let completion = recordCompletion
        recordCompletion = nil
        recordingPeakModifiers = []
        recordingModifierKeyCodes = []
        recordingUsedRegularKey = false
        isRecordingShortcut = false
        completion?(shortcut)
    }

    // MARK: - Core CGEventTap Callback

    private func handleTapEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                isTapActive = CGEvent.tapIsEnabled(tap: tap)
            }
            stateMachine.reset()
            return Unmanaged.passUnretained(event)
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        let modifiers = convertModifiers(event.flags)
        let isAutoRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0

        if isRecordingShortcut {
            return handleRecordingEvent(type: type, keyCode: keyCode, modifiers: modifiers, event: event)
        }

        let kind: RawKeyEvent.Kind
        switch type {
        case .keyDown:
            kind = .keyDown
        case .keyUp:
            kind = .keyUp
        case .flagsChanged:
            kind = .flagsChanged
        default:
            return Unmanaged.passUnretained(event)
        }

        let rawEvent = RawKeyEvent(
            kind: kind,
            keyCode: keyCode,
            modifiers: modifiers,
            isAutoRepeat: isAutoRepeat,
            timestamp: ProcessInfo.processInfo.systemUptime
        )

        let decision = stateMachine.process(rawEvent)
        if decision.action != .none {
            onAction?(decision.action)
        } else if kind == .keyDown && !decision.shouldConsume {
            onKeyDownForStats?(keyCode, modifiers, isAutoRepeat)
        }

        return decision.shouldConsume ? nil : Unmanaged.passUnretained(event)
    }

    private func handleRecordingEvent(
        type: CGEventType,
        keyCode: UInt16,
        modifiers: KeyModifiers,
        event: CGEvent
    ) -> Unmanaged<CGEvent>? {
        let primary = modifiers.primaryOnly

        switch type {
        case .keyDown:
            if keyCode == VirtualKeyCode.escape && primary.isEmpty {
                DispatchQueue.main.async { [weak self] in
                    self?.cancelRecording()
                }
                return nil
            }

            let candidate = KeyShortcut.keyCombo(keyCode: keyCode, modifiers: primary)
            if candidate.isValid {
                recordingUsedRegularKey = true
                DispatchQueue.main.async { [weak self] in
                    self?.finishRecording(with: candidate)
                }
                return nil
            }
            return nil

        case .keyUp:
            return nil

        case .flagsChanged:
            if keyCode == VirtualKeyCode.functionKey || keyCode == VirtualKeyCode.capsLock {
                return Unmanaged.passUnretained(event)
            }

            if !primary.isEmpty {
                recordingPeakModifiers.formUnion(primary)
                if !recordingModifierKeyCodes.contains(keyCode) {
                    recordingModifierKeyCodes.append(keyCode)
                }
                return Unmanaged.passUnretained(event)
            }

            // All primary modifiers released -> finalize modifier chord or single-side modifier tap
            guard !recordingUsedRegularKey else {
                recordingPeakModifiers = []
                recordingModifierKeyCodes = []
                recordingUsedRegularKey = false
                return Unmanaged.passUnretained(event)
            }

            let peak = recordingPeakModifiers
            let keys = recordingModifierKeyCodes
            recordingPeakModifiers = []
            recordingModifierKeyCodes = []

            if peak.rawValue.nonzeroBitCount == 1, keys.count == 1 {
                let single = KeyShortcut.singleModifierTap(keyCode: keys[0])
                if single.isValid {
                    DispatchQueue.main.async { [weak self] in
                        self?.finishRecording(with: single)
                    }
                }
            } else if peak.rawValue.nonzeroBitCount >= 2 {
                let chord = KeyShortcut.modifierChord(modifiers: peak)
                if chord.isValid {
                    DispatchQueue.main.async { [weak self] in
                        self?.finishRecording(with: chord)
                    }
                }
            }
            return Unmanaged.passUnretained(event)

        default:
            return Unmanaged.passUnretained(event)
        }
    }

    // MARK: - Watchdog & Helpers

    private func startWatchdog() {
        watchdogTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.onStatusRefreshNeeded?()

            if self.eventTap == nil {
                if AXIsProcessTrusted() {
                    self.start()
                }
            } else {
                self.ensureTapEnabled()
            }
        }
    }

    private func ensureTapEnabled() {
        guard let tap = eventTap else {
            isTapActive = false
            return
        }
        if !CGEvent.tapIsEnabled(tap: tap) {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        isTapActive = CGEvent.tapIsEnabled(tap: tap)
    }

    private func convertModifiers(_ flags: CGEventFlags) -> KeyModifiers {
        var result: KeyModifiers = []
        if flags.contains(.maskControl) { result.insert(.control) }
        if flags.contains(.maskAlternate) { result.insert(.option) }
        if flags.contains(.maskShift) { result.insert(.shift) }
        if flags.contains(.maskCommand) { result.insert(.command) }
        if flags.contains(.maskSecondaryFn) { result.insert(.fn) }
        return result
    }
}
