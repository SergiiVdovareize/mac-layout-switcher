import Foundation

/// Represents a selectable keyboard layout (input source) on macOS.
public struct KeyboardLayout: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let localizedName: String
    public let languages: [String]
    public let shortCode: String

    public init(id: String, localizedName: String, languages: [String], shortCode: String? = nil) {
        self.id = id
        self.localizedName = localizedName
        self.languages = languages
        self.shortCode = shortCode ?? Self.deriveShortCode(id: id, localizedName: localizedName, languages: languages)
    }

    public static func deriveShortCode(id: String, localizedName: String, languages: [String]) -> String {
        let lowerID = id.lowercased()
        if lowerID.contains("ukrainian") { return "UA" }
        if lowerID.hasSuffix(".us") || lowerID.contains("usinternational") || lowerID.contains("abc") { return "EN" }
        if lowerID.contains("british") { return "GB" }
        if lowerID.contains("polish") { return "PL" }
        if lowerID.contains("german") { return "DE" }
        if lowerID.contains("french") { return "FR" }
        if lowerID.contains("spanish") { return "ES" }
        if lowerID.contains("italian") { return "IT" }
        if lowerID.contains("czech") { return "CZ" }
        if lowerID.contains("slovak") { return "SK" }

        if let firstLang = languages.first, !firstLang.isEmpty {
            let base = firstLang.split(whereSeparator: { $0 == "-" || $0 == "_" }).first.map(String.init) ?? firstLang
            let upper = base.uppercased()
            if upper == "UK" { return "UA" }
            return String(upper.prefix(2))
        }

        let letters = localizedName.unicodeScalars.filter { CharacterSet.letters.contains($0) }
        let fallback = String(String.UnicodeScalarView(letters)).uppercased()
        return fallback.isEmpty ? "??" : String(fallback.prefix(2))
    }
}

/// Filters out unsupported/excluded keyboard layouts.
/// Russian input sources are completely excluded from discovery, UI, and switching.
public enum LanguageFilter {
    private static let excludedTokens: Set<String> = [
        "russian",
        "russianwin",
        "russianpc",
        "russianphonetic",
        "russianlegacy",
        "російська",
        "російськ",
        "русская",
        "русский"
    ]

    public static func isExcluded(id: String, localizedName: String, languages: [String]) -> Bool {
        if containsExcludedToken(in: id) || containsExcludedToken(in: localizedName) {
            return true
        }

        if let primaryRaw = languages.first {
            let primary = primaryRaw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if primary == "ru" || primary.hasPrefix("ru-") || primary.hasPrefix("ru_") || primary == "rus" {
                return true
            }
        }

        return false
    }

    public static func isAllowed(_ layout: KeyboardLayout) -> Bool {
        !isExcluded(id: layout.id, localizedName: layout.localizedName, languages: layout.languages)
    }

    public static func filterAllowed(_ layouts: [KeyboardLayout]) -> [KeyboardLayout] {
        layouts.filter(isAllowed)
    }

    private static func containsExcludedToken(in text: String) -> Bool {
        let lower = text.lowercased()
        let parts = lower.components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        for part in parts {
            if excludedTokens.contains(part) {
                return true
            }
            if part.hasPrefix("russian") || part.hasPrefix("російськ") || part.hasPrefix("русск") {
                return true
            }
        }
        return false
    }
}

/// Deterministic layout cycling with protection against rapid-switch races.
public enum LayoutCycler {
    public static func orderedLayouts(
        available: [KeyboardLayout],
        preferredOrder: [String]
    ) -> [KeyboardLayout] {
        let allowed = LanguageFilter.filterAllowed(available)
        guard !preferredOrder.isEmpty else { return allowed }

        let indexByID = Dictionary(uniqueKeysWithValues: preferredOrder.enumerated().map { ($1, $0) })
        return allowed.enumerated().sorted { lhs, rhs in
            let lRank = indexByID[lhs.element.id]
            let rRank = indexByID[rhs.element.id]
            switch (lRank, rRank) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.offset < rhs.offset
            }
        }.map(\.element)
    }

    public static func nextLayout(
        after currentID: String?,
        in layouts: [KeyboardLayout]
    ) -> KeyboardLayout? {
        let allowed = LanguageFilter.filterAllowed(layouts)
        guard !allowed.isEmpty else { return nil }
        guard allowed.count > 1 else { return allowed[0] }

        if let currentID, let idx = allowed.firstIndex(where: { $0.id == currentID }) {
            let nextIdx = (idx + 1) % allowed.count
            return allowed[nextIdx]
        }

        // If current layout is unknown or excluded (e.g. Russian), jump immediately to the first allowed layout.
        return allowed[0]
    }
}
