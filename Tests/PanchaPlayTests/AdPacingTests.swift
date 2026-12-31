import XCTest
@testable import PanchaPlay

final class AdPacingTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 0)

    func testFirstAdFollowsTheThirdSolve() {
        var pacing = AdPacing()
        XCTAssertFalse(pacing.recordSolve(now: start))
        XCTAssertFalse(pacing.recordSolve(now: start))
        XCTAssertTrue(pacing.recordSolve(now: start))
    }

    func testAnAdThatWasNotShownStaysDue() {
        var pacing = AdPacing()
        for _ in 0..<3 { _ = pacing.recordSolve(now: start) }
        XCTAssertTrue(pacing.recordSolve(now: start))
    }

    func testShownAdsNeedThreeMoreSolvesAndAGap() {
        var pacing = AdPacing()
        for _ in 0..<3 { _ = pacing.recordSolve(now: start) }
        pacing.shown(now: start)
        XCTAssertFalse(pacing.recordSolve(now: start + 600))
        XCTAssertFalse(pacing.recordSolve(now: start + 600))
        XCTAssertTrue(pacing.recordSolve(now: start + 600))
        pacing.shown(now: start + 600)
        for _ in 0..<3 { XCTAssertFalse(pacing.recordSolve(now: start + 700)) }
        XCTAssertTrue(pacing.recordSolve(now: start + 780))
    }
}
