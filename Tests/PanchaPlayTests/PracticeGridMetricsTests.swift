import XCTest
@testable import PanchaPlay

final class PracticeGridMetricsTests: XCTestCase {
    func testSixColumnGridFitsCompactPhoneWithoutReducingTouchTarget() {
        // PracticePage's existing horizontal margins are 18pt each; the
        // board is offered 284pt on a 320pt view, before its own padding.
        let offered = 320.0 - 2 * 18.0
        let regular = PracticeGridMetrics.regular(columns: 6, scaledCell: 44)
        let compact = PracticeGridMetrics.compact(columns: 6, scaledCell: 44)
        XCTAssertEqual(regular.minimumWidth, 291)
        XCTAssertEqual(compact.minimumWidth, 282)
        XCTAssertGreaterThan(regular.minimumWidth, offered)
        XCTAssertLessThanOrEqual(compact.minimumWidth, offered)
        XCTAssertEqual(compact.minimumCell, 44)
    }

    func testFiveColumnsKeepRegularSpacingOnCompactPhone() {
        let metrics = PracticeGridMetrics.regular(columns: 5, scaledCell: 44)
        XCTAssertEqual(metrics.minimumWidth, 244)
        XCTAssertLessThanOrEqual(metrics.minimumWidth, 284)
    }

    func testSmallerTypeNeverShrinksTargetsAndLargerTypeIncreasesRequiredWidth() {
        XCTAssertEqual(PracticeGridMetrics.compact(columns: 6, scaledCell: 36).minimumCell, 44)
        let enlarged = PracticeGridMetrics.compact(columns: 6, scaledCell: 60)
        XCTAssertEqual(enlarged.minimumCell, 60)
        XCTAssertEqual(enlarged.minimumWidth, 378)
        XCTAssertGreaterThan(enlarged.minimumWidth, 284)
    }

    func testColumnsFollowTheWindow() {
        let phone = PanchaWindowLayout(width: 390, height: 750, accessibilityText: false)
        XCTAssertEqual(phone.columns, 1)
        XCTAssertFalse(phone.beside)
        XCTAssertEqual(phone.pageWidth, 520)
        let portrait = PanchaWindowLayout(width: 820, height: 1100, accessibilityText: false)
        XCTAssertEqual(portrait.columns, 2)
        XCTAssertFalse(portrait.beside)
        XCTAssertEqual(portrait.pageWidth, 680)
        let landscape = PanchaWindowLayout(width: 1180, height: 750, accessibilityText: false)
        XCTAssertTrue(landscape.beside)
        XCTAssertEqual(landscape.pageWidth, 1_000)
        XCTAssertEqual(landscape.boardLimit, 350)
        XCTAssertEqual(PanchaWindowLayout(width: 1133, height: 700, accessibilityText: false).boardLimit, 320)
        XCTAssertEqual(PanchaWindowLayout(width: 1180, height: 750, accessibilityText: true).columns, 1)
    }

    func testTodayBalanceUsesOnlyGenuineSpareViewportHeight() {
        let tall = PanchaTodayBalance(viewport: 750, header: 52, body: 500)
        XCTAssertEqual(tall.height, 750)
        XCTAssertEqual(tall.spare, 190)
        XCTAssertEqual(tall.bodyOffset, 155)
        XCTAssertEqual(tall.height - (tall.bodyOffset + 500), 95)

        let short = PanchaTodayBalance(viewport: 490, header: 52, body: 500)
        XCTAssertEqual(short.height, 560)
        XCTAssertEqual(short.spare, 0)
        XCTAssertEqual(short.bodyOffset, 60)

        let exact = PanchaTodayBalance(viewport: 560, header: 52, body: 500)
        XCTAssertEqual(exact, short)

        // Accessibility/iPad/26.0 fallback supplies no minimum viewport.
        let fallback = PanchaTodayBalance(viewport: 0, header: 52, body: 500)
        XCTAssertEqual(fallback, short)

        // Removing a utility row automatically rebalances from its measured
        // content, rather than adding a fixed amount of white space.
        let fewerRows = PanchaTodayBalance(viewport: 750, header: 52, body: 456)
        XCTAssertEqual(fewerRows.height, 750)
        XCTAssertEqual(fewerRows.bodyOffset, 177)
        XCTAssertEqual(fewerRows.height - (fewerRows.bodyOffset + 456), 117)
    }
}
