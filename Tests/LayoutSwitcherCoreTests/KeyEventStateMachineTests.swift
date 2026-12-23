import LayoutSwitcherCore
import XCTest

final class KeyEventStateMachineTests: XCTestCase {
    func testGlobeShortTapSwitchesOnRelease() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(globeKeyEnabled: true, globeTapMaxDurationMs: 350))

        let d1 = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [.fn], timestamp: 10.00))
        XCTAssertEqual(d1.action, .none)

        let d2 = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [], timestamp: 10.08))
        XCTAssertEqual(d2.action, .switchNext)
        XCTAssertTrue(d2.shouldConsume)
    }

    func testGlobeLongHoldDoesNotSwitch() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(globeKeyEnabled: true, globeTapMaxDurationMs: 300))

        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [.fn], timestamp: 1.0))
        let release = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [], timestamp: 1.5))
        XCTAssertEqual(release.action, .none)
    }

    func testGlobeUsedAsModifierWithBackspaceOrArrowDoesNotSwitch() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(globeKeyEnabled: true))

        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [.fn], timestamp: 2.00))
        _ = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.delete, modifiers: [.fn], timestamp: 2.05))
        _ = sm.process(RawKeyEvent(kind: .keyUp, keyCode: VirtualKeyCode.delete, modifiers: [.fn], timestamp: 2.10))
        let release = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [], timestamp: 2.15))

        XCTAssertEqual(release.action, .none)
    }

    func testFastTypingRolloverStillTriggersGlobeTap() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(globeKeyEnabled: true))

        // Fast typist: presses 'a', hits Fn BEFORE releasing 'a', releases 'a', releases Fn
        _ = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.a, modifiers: [], timestamp: 5.00))
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [.fn], timestamp: 5.02))
        _ = sm.process(RawKeyEvent(kind: .keyUp, keyCode: VirtualKeyCode.a, modifiers: [.fn], timestamp: 5.04))
        let fnUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.functionKey, modifiers: [], timestamp: 5.07))

        XCTAssertEqual(fnUp.action, .switchNext)
    }

    func testControlSpaceTriggersOnKeyDownAndSwallowsKeyUpAndRepeat() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(cycleShortcut: .controlSpace))

        let keyDown = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.space, modifiers: [.control], timestamp: 1.00))
        XCTAssertEqual(keyDown.action, .switchNext)
        XCTAssertTrue(keyDown.shouldConsume)

        let autoRepeat = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.space, modifiers: [.control], isAutoRepeat: true, timestamp: 1.15))
        XCTAssertEqual(autoRepeat.action, .none)
        XCTAssertTrue(autoRepeat.shouldConsume)

        let keyUp = sm.process(RawKeyEvent(kind: .keyUp, keyCode: VirtualKeyCode.space, modifiers: [.control], timestamp: 1.20))
        XCTAssertEqual(keyUp.action, .none)
        XCTAssertTrue(keyUp.shouldConsume)

        // Regular space afterwards passes through normally
        let normalSpace = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.space, modifiers: [], timestamp: 1.25))
        XCTAssertEqual(normalSpace, .passThrough)
    }

    func testModifierOnlyChordOptionShiftTriggersOnReleaseOnlyIfClean() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(cycleShortcut: .optionShift))

        // Clean Option+Shift tap
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftOption, modifiers: [.option], timestamp: 1.00))
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftShift, modifiers: [.option, .shift], timestamp: 1.03))
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftShift, modifiers: [.option], timestamp: 1.08))
        let finalUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftOption, modifiers: [], timestamp: 1.10))
        XCTAssertEqual(finalUp.action, .switchNext)

        // Option+Shift+K should NOT switch layouts
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftOption, modifiers: [.option], timestamp: 2.00))
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftShift, modifiers: [.option, .shift], timestamp: 2.02))
        _ = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.k, modifiers: [.option, .shift], timestamp: 2.05))
        _ = sm.process(RawKeyEvent(kind: .keyUp, keyCode: VirtualKeyCode.k, modifiers: [.option, .shift], timestamp: 2.08))
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftShift, modifiers: [.option], timestamp: 2.10))
        let dirtyUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftOption, modifiers: [], timestamp: 2.12))
        XCTAssertEqual(dirtyUp.action, .none)
    }

    func testDirectPerLayoutSingleModifierTapsLeftAndRightCommand() {
        let settings = SwitcherSettings(
            cycleShortcut: .controlSpace,
            perLayoutShortcuts: [
                "com.apple.keylayout.US": .leftCommandTap,
                "com.apple.keylayout.Ukrainian": .rightCommandTap
            ]
        )
        let sm = KeyEventStateMachine(settings: settings)

        // Left Command tap -> US
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftCommand, modifiers: [.command], timestamp: 1.00))
        let leftUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftCommand, modifiers: [], timestamp: 1.09))
        XCTAssertEqual(leftUp.action, .selectLayout(id: "com.apple.keylayout.US"))

        // Right Command tap -> Ukrainian
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.rightCommand, modifiers: [.command], timestamp: 2.00))
        let rightUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.rightCommand, modifiers: [], timestamp: 2.09))
        XCTAssertEqual(rightUp.action, .selectLayout(id: "com.apple.keylayout.Ukrainian"))

        // Cmd+C should NOT trigger Left Command tap
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftCommand, modifiers: [.command], timestamp: 3.00))
        _ = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.c, modifiers: [.command], timestamp: 3.04))
        _ = sm.process(RawKeyEvent(kind: .keyUp, keyCode: VirtualKeyCode.c, modifiers: [.command], timestamp: 3.07))
        let cmdCUp = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.leftCommand, modifiers: [], timestamp: 3.10))
        XCTAssertEqual(cmdCUp.action, .none)
    }

    func testCapsLockShortTapVsLongHold() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(capsLockSwitchEnabled: true, capsLockHoldThresholdMs: 350))

        // Short tap -> switch & reset hardware Caps Lock
        let down1 = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.capsLock, modifiers: [], timestamp: 1.00))
        XCTAssertTrue(down1.shouldConsume)
        let up1 = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.capsLock, modifiers: [], timestamp: 1.12))
        XCTAssertEqual(up1.action, .switchNextResettingCapsLock)
        XCTAssertTrue(up1.shouldConsume)

        // Long hold -> toggle actual Caps Lock
        _ = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.capsLock, modifiers: [], timestamp: 2.00))
        let up2 = sm.process(RawKeyEvent(kind: .flagsChanged, keyCode: VirtualKeyCode.capsLock, modifiers: [], timestamp: 2.50))
        XCTAssertEqual(up2.action, .toggleCapsLockHardware)
        XCTAssertTrue(up2.shouldConsume)
    }

    func testDisabledStatePassesEverythingThrough() {
        let sm = KeyEventStateMachine(settings: SwitcherSettings(isEnabled: false, globeKeyEnabled: true, cycleShortcut: .controlSpace))
        let decision = sm.process(RawKeyEvent(kind: .keyDown, keyCode: VirtualKeyCode.space, modifiers: [.control], timestamp: 1.0))
        XCTAssertEqual(decision, .passThrough)
    }
}
