import LayoutSwitcherCore
import XCTest

final class LanguageFilterTests: XCTestCase {
    func testExcludesRussianLayoutsByLanguageCode() {
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.layout.a", localizedName: "Custom", languages: ["ru"]))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.layout.b", localizedName: "Custom", languages: ["ru-RU"]))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.layout.c", localizedName: "Custom", languages: ["RU_UA"]))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.layout.d", localizedName: "Custom", languages: ["rus"]))
    }

    func testExcludesRussianLayoutsByIdentifierAndName() {
        XCTAssertTrue(LanguageFilter.isExcluded(id: "com.apple.keylayout.Russian", localizedName: "Russian", languages: []))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "com.apple.keylayout.RussianWin", localizedName: "Russian – PC", languages: []))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "com.apple.keylayout.Russian-Phonetic", localizedName: "Russian – Phonetic", languages: []))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.id", localizedName: "Російська", languages: []))
        XCTAssertTrue(LanguageFilter.isExcluded(id: "custom.id", localizedName: "Русская", languages: []))
    }

    func testAllowsUkrainianEnglishAndOtherLayouts() {
        let us = KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S.", languages: ["en"])
        let ua = KeyboardLayout(id: "com.apple.keylayout.Ukrainian-PC", localizedName: "Ukrainian – PC", languages: ["uk"])
        let uaWithSecondaryRu = KeyboardLayout(id: "com.apple.keylayout.Ukrainian-PC", localizedName: "Ukrainian – PC", languages: ["uk", "ru"])
        let pl = KeyboardLayout(id: "com.apple.keylayout.PolishPro", localizedName: "Polish", languages: ["pl"])
        let de = KeyboardLayout(id: "com.apple.keylayout.German", localizedName: "German", languages: ["de"])
        let be = KeyboardLayout(id: "com.apple.keylayout.Belarusian", localizedName: "Belarusian", languages: ["be"])

        XCTAssertTrue(LanguageFilter.isAllowed(us))
        XCTAssertTrue(LanguageFilter.isAllowed(ua))
        XCTAssertTrue(LanguageFilter.isAllowed(uaWithSecondaryRu))
        XCTAssertTrue(LanguageFilter.isAllowed(pl))
        XCTAssertTrue(LanguageFilter.isAllowed(de))
        XCTAssertTrue(LanguageFilter.isAllowed(be))

        XCTAssertEqual(us.shortCode, "EN")
        XCTAssertEqual(ua.shortCode, "UA")
        XCTAssertEqual(pl.shortCode, "PL")
        XCTAssertEqual(de.shortCode, "DE")
    }

    func testCyclerSkipsRussianLayoutsAndCyclesCleanly() {
        let us = KeyboardLayout(id: "com.apple.keylayout.US", localizedName: "U.S.", languages: ["en"])
        let ru = KeyboardLayout(id: "com.apple.keylayout.Russian", localizedName: "Russian", languages: ["ru"])
        let ua = KeyboardLayout(id: "com.apple.keylayout.Ukrainian", localizedName: "Ukrainian", languages: ["uk"])

        let filtered = LanguageFilter.filterAllowed([us, ru, ua])
        XCTAssertEqual(filtered.map(\.id), [us.id, ua.id])

        XCTAssertEqual(LayoutCycler.nextLayout(after: us.id, in: [us, ru, ua])?.id, ua.id)
        XCTAssertEqual(LayoutCycler.nextLayout(after: ua.id, in: [us, ru, ua])?.id, us.id)
        // Jumping out of an excluded layout lands on the first allowed layout
        XCTAssertEqual(LayoutCycler.nextLayout(after: ru.id, in: [us, ru, ua])?.id, us.id)
    }
}
