import XCTest
@testable import LayoutSwitcherCore

final class TypingStatsTrackerTests: XCTestCase {
    func testCountsAlphabetDigitsAndSymbolsButExcludesSpaceReturnAndControls() {
        let tracker = TypingStatsTracker(idleTimeout: 10.0)
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        // Countable keys: letters, digits, punctuation, shifted/option symbols
        XCTAssertTrue(tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 1.0, date: now))
        XCTAssertTrue(tracker.recordKeyDown(keyCode: VirtualKeyCode.one, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 1.5, date: now))
        XCTAssertTrue(tracker.recordKeyDown(keyCode: VirtualKeyCode.slash, modifiers: [.shift], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 2.0, date: now))
        XCTAssertTrue(tracker.recordKeyDown(keyCode: VirtualKeyCode.two, modifiers: [.option], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 2.5, date: now))

        // Excluded keys: Space, Return, Tab, Delete, Escape, Arrows, F-keys
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.space, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.0, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.returnKey, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.1, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.tab, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.2, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.delete, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.3, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.escape, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.4, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.leftArrow, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.5, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.f1, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.6, date: now))

        // Excluded modifiers & auto-repeat
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.c, modifiers: [.command], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.7, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [.control], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.8, date: now))
        XCTAssertFalse(tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: true, layoutShortCode: "EN", timestamp: 3.9, date: now))

        let en = tracker.snapshot.allTime["EN"]
        XCTAssertEqual(en?.characters, 4)
        XCTAssertEqual(en?.activeSeconds ?? -1, 1.5, accuracy: 0.001)
    }

    func testActiveTimeCapsAtIdleTimeoutAndDoesNotDoubleCountOnFlush() {
        let tracker = TypingStatsTracker(idleTimeout: 10.0)
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: false, layoutShortCode: "UA", timestamp: 10.0, date: now)
        // 4s later -> within idleTimeout, adds 4s
        tracker.recordKeyDown(keyCode: VirtualKeyCode.s, modifiers: [], isAutoRepeat: false, layoutShortCode: "UA", timestamp: 14.0, date: now)
        // 25s later -> exceeds 10s idleTimeout, caps at +10s (total 14s)
        tracker.recordKeyDown(keyCode: VirtualKeyCode.d, modifiers: [], isAutoRepeat: false, layoutShortCode: "UA", timestamp: 39.0, date: now)
        // Flush 20s after last key -> caps at +10s and closes session
        tracker.flushElapsed(at: 59.0, date: now)
        // Second flush after session closed -> adds 0s
        tracker.flushElapsed(at: 80.0, date: now)

        let ua = tracker.snapshot.allTime["UA"]
        XCTAssertEqual(ua?.characters, 3)
        XCTAssertEqual(ua?.activeSeconds ?? -1, 24.0, accuracy: 0.001)
    }

    func testLayoutSwitchMidTypingAttributesTimeToPreviousLanguage() {
        let tracker = TypingStatsTracker(idleTimeout: 10.0)
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 1.0, date: now)
        tracker.handleLayoutChanged(to: "UA", timestamp: 4.0, date: now)
        tracker.recordKeyDown(keyCode: VirtualKeyCode.s, modifiers: [], isAutoRepeat: false, layoutShortCode: "UA", timestamp: 6.0, date: now)
        tracker.pauseSession(at: 7.5, date: now)

        XCTAssertEqual(tracker.snapshot.allTime["EN"]?.characters, 1)
        XCTAssertEqual(tracker.snapshot.allTime["EN"]?.activeSeconds ?? -1, 3.0, accuracy: 0.001)
        XCTAssertEqual(tracker.snapshot.allTime["UA"]?.characters, 1)
        XCTAssertEqual(tracker.snapshot.allTime["UA"]?.activeSeconds ?? -1, 3.5, accuracy: 0.001)
    }

    func testResetClearsSnapshot() {
        let tracker = TypingStatsTracker(idleTimeout: 10.0)
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 1.0, date: now)
        tracker.reset()

        XCTAssertTrue(tracker.snapshot.allTime.isEmpty)
        XCTAssertTrue(tracker.snapshot.daily.isEmpty)
    }

    func testPrunesOldDailyEntriesBeyondMaxDailyDays() {
        let tracker = TypingStatsTracker(idleTimeout: 10.0, maxDailyDays: 2)
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = day1.addingTimeInterval(86_400)
        let day3 = day1.addingTimeInterval(2 * 86_400)

        tracker.recordKeyDown(keyCode: VirtualKeyCode.a, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 1.0, date: day1)
        tracker.recordKeyDown(keyCode: VirtualKeyCode.b, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 2.0, date: day2)
        tracker.recordKeyDown(keyCode: VirtualKeyCode.c, modifiers: [], isAutoRepeat: false, layoutShortCode: "EN", timestamp: 3.0, date: day3)

        XCTAssertEqual(tracker.snapshot.daily.count, 2)
        XCTAssertNil(tracker.snapshot.daily[TypingStatsTracker.dayKey(for: day1)])
        XCTAssertNotNil(tracker.snapshot.daily[TypingStatsTracker.dayKey(for: day2)])
        XCTAssertNotNil(tracker.snapshot.daily[TypingStatsTracker.dayKey(for: day3)])
        XCTAssertEqual(tracker.snapshot.allTime["EN"]?.characters, 3)
    }

    func testUkrainianPluralAndHumanDurationFormatting() {
        XCTAssertEqual(TypingStatsFormatter.formatCharacters(1), "1 символ")
        XCTAssertEqual(TypingStatsFormatter.formatCharacters(2), "2 символи")
        XCTAssertEqual(TypingStatsFormatter.formatCharacters(5), "5 символів")
        XCTAssertEqual(TypingStatsFormatter.formatCharacters(21), "21 символ")
        XCTAssertEqual(TypingStatsFormatter.formatCharacters(114), "114 символів")

        XCTAssertEqual(TypingStatsFormatter.formatDuration(42), "42 секунди")
        XCTAssertEqual(TypingStatsFormatter.formatDuration(13 * 60), "13 хвилин")
        XCTAssertEqual(TypingStatsFormatter.formatDuration(2 * 3600 + 13 * 60), "2 години, 13 хвилин")
        XCTAssertEqual(
            TypingStatsFormatter.formatDuration(2 * 86_400 + 16 * 3600 + 13 * 60),
            "2 дні, 16 годин, 13 хвилин"
        )
    }
}
