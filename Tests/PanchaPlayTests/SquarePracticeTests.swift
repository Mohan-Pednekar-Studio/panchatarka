import XCTest
@testable import PanchaPlay

final class SquarePracticeTests: XCTestCase {
    func testFamilyNamespaceAndExistingSaveFormatAreIndependent() throws {
        var magic=try XCTUnwrap(SquarePractice.generate(family:.magic,difficulty:.beginner,seed:12345))
        let pandiagonal=try XCTUnwrap(SquarePractice.generate(family:.pandiagonal,difficulty:.easy,seed:12345))
        XCTAssertNotEqual(magic.family.saveKey,pandiagonal.family.saveKey)
        XCTAssertTrue(magic.id != pandiagonal.id)
        let cell=try XCTUnwrap(magic.entries.firstIndex{$0==nil})
        XCTAssertTrue(magic.enter(1,at:cell))
        let data=try XCTUnwrap(magic.snapshotData())
        let old=try XCTUnwrap(MagicSquareSession.restore(JSONDecoder().decode(MagicSquareSession.Snapshot.self,from:data)))
        XCTAssertEqual(old.entries,magic.entries)
        XCTAssertEqual(SquarePractice.restore(family:.magic,data:data)?.entries,magic.entries)
        let other=try XCTUnwrap(pandiagonal.snapshotData())
        XCTAssertEqual(SquarePractice.restore(family:.pandiagonal,data:other)?.entries,pandiagonal.entries)
        XCTAssertNil(SquarePractice.restore(family:.pandiagonal,data:data))
        XCTAssertNil(SquarePractice.restore(family:.magic,data:other))
    }
}
