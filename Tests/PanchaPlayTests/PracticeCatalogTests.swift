import Foundation
import XCTest
@testable import PanchaPlay

final class PracticeCatalogTests: XCTestCase {
    func testEveryPracticeFamilyIsInExactlyOneTrail() {
        let available = PracticeFamily.allCases
        let grouped = PracticeTrail.allCases.flatMap(\.families)
        XCTAssertEqual(available.count, 14)
        XCTAssertEqual(PracticeFamily.publicCases.count, 7)
        XCTAssertEqual(grouped.count, available.count)
        XCTAssertEqual(Set(grouped), Set(available))
        XCTAssertEqual(Set(grouped).count, grouped.count)
    }

    func testFivePracticeShortcutsAreDistinctAvailableFamilies() {
        XCTAssertEqual(PracticeFamily.featured.count, 5)
        XCTAssertEqual(Set(PracticeFamily.featured).count, 5)
        XCTAssertTrue(Set(PracticeFamily.featured).isSubset(of: Set(PracticeFamily.allCases)))
    }

    func testSearchUsesExistingMultilingualNamesAndAliases() {
        let locale = Locale(identifier: "en_IN")
        for family in PracticeFamily.allCases {
            for query in [family.name, family.regionalName, family.description] {
                XCTAssertTrue(PracticeFamily.matching(query, locale: locale).contains(family), query)
            }
        }
        XCTAssertEqual(PracticeFamily.matching("  MAGIC square ", locale: locale), [.magic, .pandiagonal])
        XCTAssertEqual(PracticeFamily.matching("pándiagonal", locale: locale), [.pandiagonal])
        XCTAssertEqual(PracticeFamily.matching("knights tour", locale: locale), [.knight])
        XCTAssertEqual(PracticeFamily.matching("goat tiger", locale: locale), [.hunt])
        XCTAssertEqual(PracticeFamily.matching("பல்லாங்குழி", locale: locale), [.relay])
        XCTAssertEqual(PracticeFamily.matching("तुरगपद", locale: locale), [.knight])
        XCTAssertEqual(PracticeFamily.matching("ಸಾಲು ಮನೆ ಆಟ", locale: locale), [.mill])
        XCTAssertEqual(PracticeFamily.matching("  \n ", locale: locale), PracticeFamily.allCases)
        XCTAssertTrue(PracticeFamily.matching("nothing-like-this", locale: locale).isEmpty)
        XCTAssertEqual(PracticeFamily.matching("", locale: locale), PracticeFamily.allCases)
    }

    func testSearchSupportsRomanPlaceNamesAndRegionalScripts() {
        let locale = Locale(identifier: "en_IN")
        #if PANCHATARKA_PUBLIC
        XCTAssertEqual(PracticeFamily.available, PracticeFamily.publicCases)
        XCTAssertEqual(PracticeFamily.available.count, 7)
        #else
        XCTAssertEqual(PracticeFamily.available, PracticeFamily.allCases)
        XCTAssertEqual(PracticeFamily.available.count, 14)
        #endif
        for (family, aliases) in [(PracticeFamily.pretwa, ["Bihar", "बिहार"]),
                                  (.dashGuti, ["Varanasi", "वाराणसी"]),
                                  (.terhuchu, ["Terhuchu", "Terhüchü"])] {
            for alias in aliases {
                XCTAssertEqual(PracticeFamily.matching(alias, locale: locale),
                               PracticeFamily.available.contains(family) ? [family] : [], alias)
            }
        }
        XCTAssertEqual(PracticeFamily.matching("bihar pretwa", locale: locale),
                       PracticeFamily.available.contains(.pretwa) ? [.pretwa] : [])
        XCTAssertEqual(PracticeFamily.matching("varanasi dash guti", locale: locale),
                       PracticeFamily.available.contains(.dashGuti) ? [.dashGuti] : [])
        XCTAssertTrue(PracticeFamily.matching("bihar dash guti", locale: locale).isEmpty)
    }

    func testSearchIncludesExistingVisibleTrailCategories() {
        let locale = Locale(identifier: "en_IN")
        for trail in PracticeTrail.allCases {
            XCTAssertEqual(Set(PracticeFamily.matching(trail.name, locale: locale)), Set(trail.families))
        }
        XCTAssertEqual(PracticeFamily.matching("strategy knight", locale: locale), [.knight])
    }

    func testEveryFamilyHasDistinctVisibleIdentityAndRegionalName() {
        XCTAssertEqual(Set(PracticeFamily.allCases.map(\.name)).count, 14)
        for family in PracticeFamily.allCases {
            XCTAssertFalse(family.name.isEmpty)
            XCTAssertFalse(family.regionalName.isEmpty)
            XCTAssertFalse(family.description.isEmpty)
            XCTAssertFalse(family.symbol.isEmpty)
        }
    }
}
