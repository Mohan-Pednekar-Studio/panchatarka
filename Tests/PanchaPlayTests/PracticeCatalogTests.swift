import XCTest
@testable import PanchaPlay

final class PracticeCatalogTests: XCTestCase {
    func testEveryPracticeFamilyIsInExactlyOneTrail() {
        let available = PracticeFamily.allCases
        let grouped = PracticeTrail.allCases.flatMap(\.families)
        XCTAssertEqual(available.count, 7)
        XCTAssertEqual(grouped.count, available.count)
        XCTAssertEqual(Set(grouped), Set(available))
        XCTAssertEqual(Set(grouped).count, grouped.count)
    }

    func testFivePracticeShortcutsAreDistinctAvailableFamilies() {
        XCTAssertEqual(PracticeFamily.featured.count, 5)
        XCTAssertEqual(Set(PracticeFamily.featured).count, 5)
        XCTAssertTrue(Set(PracticeFamily.featured).isSubset(of: Set(PracticeFamily.allCases)))
    }

    func testEveryFamilyHasDistinctVisibleIdentityAndRegionalName() {
        XCTAssertEqual(Set(PracticeFamily.allCases.map(\.name)).count, 7)
        for family in PracticeFamily.allCases {
            XCTAssertFalse(family.name.isEmpty)
            XCTAssertFalse(family.regionalName.isEmpty)
            XCTAssertFalse(family.description.isEmpty)
            XCTAssertFalse(family.symbol.isEmpty)
        }
    }
}
