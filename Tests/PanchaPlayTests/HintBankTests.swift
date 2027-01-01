import XCTest
@testable import PanchaPlay

final class HintBankTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_000_000)

    private func empty() -> HintBank { HintBank(stored: 0, since: start) }

    func testStartsFullAndSpendsOneAHint() throws {
        let bank = HintBank(since: start)
        XCTAssertEqual(bank.stored, 10)
        XCTAssertEqual(try XCTUnwrap(bank.spending(at: start)).stored, 9)
        XCTAssertNil(empty().spending(at: start))
    }

    func testOneGrowsBackEachHourUpToCapacity() {
        XCTAssertEqual(empty().settled(at: start + 3599).stored, 0)
        XCTAssertEqual(empty().settled(at: start + 3600).stored, 1)
        XCTAssertEqual(empty().settled(at: start + 5400).settled(at: start + 7200).stored, 2)
        XCTAssertEqual(empty().settled(at: start + 100 * 3600).stored, 10)
        XCTAssertEqual(empty().settled(at: start - 3600).stored, 0)
    }

    func testTimeSpentFullDoesNotCount() throws {
        let spent = try XCTUnwrap(HintBank(since: start).spending(at: start + 5 * 3600))
        XCTAssertEqual(spent.settled(at: start + 5 * 3600 + 60).stored, 9)
    }

    func testAHintThatFailsIsRefunded() throws {
        let spent = try XCTUnwrap(HintBank(since: start).spending(at: start))
        XCTAssertEqual(spent.refunding(at: start).stored, 10)
    }

    func testAVideoGivesFive() {
        XCTAssertEqual(empty().earningVideo(at: start).stored, 5)
    }
}
