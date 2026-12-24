import Foundation

/// Aggregated typing statistics for a single language code (e.g. "EN", "UA").
public struct LanguageUsageStats: Codable, Equatable, Sendable {
    public let shortCode: String
    public var characters: Int
    public var activeSeconds: TimeInterval

    public init(shortCode: String, characters: Int = 0, activeSeconds: TimeInterval = 0) {
        self.shortCode = shortCode
        self.characters = characters
        self.activeSeconds = activeSeconds
    }
}

/// Persistent snapshot of per-language character counts and active typing time.
public struct TypingStatsSnapshot: Codable, Equatable, Sendable {
    public var allTime: [String: LanguageUsageStats]
    public var daily: [String: [String: LanguageUsageStats]]

    public init(
        allTime: [String: LanguageUsageStats] = [:],
        daily: [String: [String: LanguageUsageStats]] = [:]
    ) {
        self.allTime = allTime
        self.daily = daily
    }

    public func sortedAllTime() -> [LanguageUsageStats] {
        sortStats(Array(allTime.values))
    }

    public func sortedDaily(for date: Date = Date()) -> [LanguageUsageStats] {
        let key = TypingStatsTracker.dayKey(for: date)
        return sortStats(Array((daily[key] ?? [:]).values))
    }

    private func sortStats(_ items: [LanguageUsageStats]) -> [LanguageUsageStats] {
        items
            .filter { $0.characters > 0 || $0.activeSeconds > 0 }
            .sorted {
                if $0.characters != $1.characters {
                    return $0.characters > $1.characters
                }
                if $0.activeSeconds != $1.activeSeconds {
                    return $0.activeSeconds > $1.activeSeconds
                }
                return $0.shortCode < $1.shortCode
            }
    }
}

/// Deterministic, zero-I/O state machine for tracking per-language typed characters
/// and active typing time using a bounded idle window.
public final class TypingStatsTracker {
    public private(set) var snapshot: TypingStatsSnapshot
    public let idleTimeout: TimeInterval
    private let maxDailyDays: Int

    private var activeLayoutShortCode: String?
    private var lastActivityTimestamp: TimeInterval?

    public init(
        snapshot: TypingStatsSnapshot = TypingStatsSnapshot(),
        idleTimeout: TimeInterval = 10.0,
        maxDailyDays: Int = 30
    ) {
        self.snapshot = snapshot
        self.idleTimeout = max(1.0, idleTimeout)
        self.maxDailyDays = max(1, maxDailyDays)
    }

    /// Records a non-consumed keyDown event if it represents a countable text character.
    @discardableResult
    public func recordKeyDown(
        keyCode: UInt16,
        modifiers: KeyModifiers,
        isAutoRepeat: Bool,
        layoutShortCode: String?,
        timestamp: TimeInterval,
        date: Date = Date()
    ) -> Bool {
        guard !isAutoRepeat else { return false }
        guard !modifiers.contains(.command), !modifiers.contains(.control) else { return false }
        guard VirtualKeyCode.isCountableTextKey(keyCode) else { return false }
        guard let code = layoutShortCode, !code.isEmpty else { return false }

        let day = Self.dayKey(for: date)
        advanceActiveSession(upTo: timestamp, dayKey: day)

        incrementCharacters(for: code, dayKey: day)
        activeLayoutShortCode = code
        lastActivityTimestamp = timestamp
        pruneOldDaysIfNeeded(keepingDay: day)
        return true
    }

    /// Attributes elapsed active time up to the layout switch and transfers an open session
    /// to the newly selected language (without starting a new session if currently idle).
    public func handleLayoutChanged(
        to newShortCode: String?,
        timestamp: TimeInterval,
        date: Date = Date()
    ) {
        let day = Self.dayKey(for: date)
        let hadOpenSession = advanceActiveSession(upTo: timestamp, dayKey: day)

        if hadOpenSession, let code = newShortCode, !code.isEmpty {
            activeLayoutShortCode = code
            lastActivityTimestamp = timestamp
        } else {
            activeLayoutShortCode = nil
            lastActivityTimestamp = nil
        }
    }

    /// Flushes active time up to `timestamp`. Keeps the session open only if still within `idleTimeout`.
    public func flushElapsed(at timestamp: TimeInterval, date: Date = Date()) {
        let day = Self.dayKey(for: date)
        let stillActive = advanceActiveSession(upTo: timestamp, dayKey: day)
        if stillActive {
            lastActivityTimestamp = timestamp
        } else {
            activeLayoutShortCode = nil
            lastActivityTimestamp = nil
        }
    }

    /// Closes any open typing session (e.g. on system sleep, pause, or app termination).
    public func pauseSession(at timestamp: TimeInterval, date: Date = Date()) {
        let day = Self.dayKey(for: date)
        _ = advanceActiveSession(upTo: timestamp, dayKey: day)
        activeLayoutShortCode = nil
        lastActivityTimestamp = nil
    }

    public func reset() {
        snapshot = TypingStatsSnapshot()
        activeLayoutShortCode = nil
        lastActivityTimestamp = nil
    }

    // MARK: - Helpers

    /// Adds elapsed time to `activeLayoutShortCode` if a session is open.
    /// Returns `true` if `timestamp` is still within `idleTimeout` of `lastActivityTimestamp`.
    @discardableResult
    private func advanceActiveSession(upTo timestamp: TimeInterval, dayKey: String) -> Bool {
        guard let code = activeLayoutShortCode,
              let last = lastActivityTimestamp else {
            return false
        }

        let delta = max(0, timestamp - last)
        let withinWindow = delta <= idleTimeout
        let credited = min(delta, idleTimeout)

        if credited > 0 {
            addActiveSeconds(credited, for: code, dayKey: dayKey)
        }

        return withinWindow
    }

    private func incrementCharacters(for code: String, dayKey: String) {
        var total = snapshot.allTime[code] ?? LanguageUsageStats(shortCode: code)
        total.characters += 1
        snapshot.allTime[code] = total

        var dayMap = snapshot.daily[dayKey] ?? [:]
        var dayEntry = dayMap[code] ?? LanguageUsageStats(shortCode: code)
        dayEntry.characters += 1
        dayMap[code] = dayEntry
        snapshot.daily[dayKey] = dayMap
    }

    private func addActiveSeconds(_ seconds: TimeInterval, for code: String, dayKey: String) {
        var total = snapshot.allTime[code] ?? LanguageUsageStats(shortCode: code)
        total.activeSeconds += seconds
        snapshot.allTime[code] = total

        var dayMap = snapshot.daily[dayKey] ?? [:]
        var dayEntry = dayMap[code] ?? LanguageUsageStats(shortCode: code)
        dayEntry.activeSeconds += seconds
        dayMap[code] = dayEntry
        snapshot.daily[dayKey] = dayMap
    }

    private func pruneOldDaysIfNeeded(keepingDay: String) {
        guard snapshot.daily.count > maxDailyDays else { return }
        let sortedKeys = snapshot.daily.keys.sorted()
        let overflow = snapshot.daily.count - maxDailyDays
        for key in sortedKeys.prefix(overflow) where key != keepingDay {
            snapshot.daily.removeValue(forKey: key)
        }
    }

    public static func dayKey(for date: Date) -> String {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        let y = components.year ?? 1970
        let m = components.month ?? 1
        let d = components.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }
}

public enum TypingStatsFormatter {
    public static func formatCharacters(_ count: Int) -> String {
        let word = ukrainianPlural(count, one: "символ", few: "символи", many: "символів")
        return "\(count) \(word)"
    }

    public static func formatDuration(_ seconds: TimeInterval) -> String {
        let totalSeconds = max(0, Int(seconds.rounded()))
        if totalSeconds < 60 {
            let word = ukrainianPlural(totalSeconds, one: "секунда", few: "секунди", many: "секунд")
            return "\(totalSeconds) \(word)"
        }

        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60

        var parts: [String] = []
        if days > 0 {
            parts.append("\(days) \(ukrainianPlural(days, one: "день", few: "дні", many: "днів"))")
        }
        if hours > 0 {
            parts.append("\(hours) \(ukrainianPlural(hours, one: "година", few: "години", many: "годин"))")
        }
        if minutes > 0 {
            parts.append("\(minutes) \(ukrainianPlural(minutes, one: "хвилина", few: "хвилини", many: "хвилин"))")
        }
        return parts.joined(separator: ", ")
    }

    public static func ukrainianPlural(_ number: Int, one: String, few: String, many: String) -> String {
        let n = abs(number)
        let mod100 = n % 100
        let mod10 = n % 10
        if mod100 >= 11 && mod100 <= 19 {
            return many
        }
        if mod10 == 1 {
            return one
        }
        if mod10 >= 2 && mod10 <= 4 {
            return few
        }
        return many
    }
}
