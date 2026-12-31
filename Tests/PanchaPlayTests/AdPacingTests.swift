import XCTest
@testable import PanchaPlay

final class AdPacingTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)

    private func solve(_ pacing: inout AdPacing, _ count: Int) {
        for _ in 0..<count { pacing.recordSolve() }
    }

    func testFirstAdFollowsTheThirdSolve() {
        var pacing = AdPacing()
        solve(&pacing, 2)
        XCTAssertFalse(pacing.isDue(now: start))
        solve(&pacing, 1)
        XCTAssertTrue(pacing.isDue(now: start))
        // Asking again, as a second tap would, changes nothing.
        XCTAssertTrue(pacing.isDue(now: start))
    }

    func testShownAdsNeedThreeMoreSolvesAndAGap() {
        var pacing = AdPacing()
        solve(&pacing, 3)
        pacing.shown(now: start)
        solve(&pacing, 2)
        XCTAssertFalse(pacing.isDue(now: start + 600))
        solve(&pacing, 1)
        XCTAssertFalse(pacing.isDue(now: start + 179))
        XCTAssertTrue(pacing.isDue(now: start + 180))
    }
}
