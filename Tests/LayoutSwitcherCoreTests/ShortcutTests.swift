import LayoutSwitcherCore
import XCTest

final class ShortcutTests: XCTestCase {
    func testShortcutDisplayStrings() {
        XCTAssertEqual(KeyShortcut.controlSpace.displayString, "⌃Space")
        XCTAssertEqual(KeyShortcut.commandSpace.displayString, "⌘Space")
        XCTAssertEqual(KeyShortcut.optionShift.displayString, "⌥⇧")
        XCTAssertEqual(KeyShortcut.leftCommandTap.displayString, "Лівий ⌘")
        XCTAssertEqual(KeyShortcut.rightCommandTap.displayString, "Правий ⌘")
    }

    func testShortcutValidation() {
        XCTAssertTrue(KeyShortcut.controlSpace.isValid)
        XCTAssertTrue(KeyShortcut.optionShift.isValid)
        XCTAssertTrue(KeyShortcut.leftCommandTap.isValid)
        XCTAssertTrue(KeyShortcut.keyCombo(keyCode: VirtualKeyCode.f18, modifiers: []).isValid)

        // Regular key without modifier should not be accepted as a global shortcut
        XCTAssertFalse(KeyShortcut.keyCombo(keyCode: VirtualKeyCode.a, modifiers: []).isValid)
        // Single modifier chord should use singleModifierTap instead
        XCTAssertFalse(KeyShortcut.modifierChord(modifiers: [.command]).isValid)
    }

    func testSettingsCodableRoundTrip() throws {
        let original = SwitcherSettings(
            isEnabled: true,
            globeKeyEnabled: true,
            globeTapMaxDurationMs: 300,
            cycleShortcut: .commandSpace,
            secondaryCycleShortcut: .optionShift,
            capsLockSwitchEnabled: true,
            perLayoutShortcuts: [
                "com.apple.keylayout.US": .leftCommandTap,
                "com.apple.keylayout.Ukrainian": .rightCommandTap
            ],
            perAppMemoryEnabled: true,
            launchAtLogin: false,
            showCodeInMenuBar: true,
            showCursorIndicator: true,
            cursorIndicatorPosition: .right,
            cursorIndicatorStyle: .glass,
            cursorIndicatorSize: .compact,
            cursorIndicatorDurationMs: 450,
            useHIDEventTap: false
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(SwitcherSettings.self, from: data)
        XCTAssertEqual(decoded, original)
    }
}
