import Foundation
import XCTest
@testable import PanchaPlay

final class LocalDailyPresentationTests: XCTestCase {
    func testOnlyCompleteActualAdmittedRoutesAndReplayedProgressArePresentable() throws {
        let date = ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z")!
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: calendar, difficulty: .beginner))
        let prepared = try XCTUnwrap(LocalDailyPrepared.prepare(plan))
        let token = LocalDailySessionToken(admission: prepared.admission, revision: 1)
        let initial = LocalDailyReadySession(token: token, boards: prepared.boards, completedCount: 0)
        XCTAssertEqual(try XCTUnwrap(DailyPresentation(initial)).completed.count, 0)
        XCTAssertNil(DailyPresentation(.init(token: token, boards: Array(prepared.boards.dropLast()), completedCount: 0)))
        XCTAssertNil(DailyPresentation(.init(token: token, boards: prepared.boards, completedCount: 1)))
        let first = try XCTUnwrap(prepared.boards.first)
        let other = try XCTUnwrap(prepared.boards.first(where: { $0.slot != first.slot }))
        let mixed = prepared.boards.map { $0.slot == first.slot ? LocalDailyBoard(slot: first.slot, payload: other.payload) : $0 }
        XCTAssertNil(DailyPresentation(.init(token: token, boards: mixed, completedCount: 0)))

        let magic = try XCTUnwrap(prepared.boards.first(where: { $0.slot.family == .magic }))
        guard case .magic(let snapshot) = magic.payload,
              let actual = MagicSquareSession.restore(snapshot) else { return XCTFail("Expected real generated board") }
        let solved = LocalDailyBoard(slot: magic.slot, payload: .magic(.init(recipeVersion: snapshot.recipeVersion,
            difficulty: snapshot.difficulty, seed: snapshot.seed, entries: actual.puzzle.solution.map(Optional.some))))
        var progress = LocalDailyProgress(prepared: prepared)
        XCTAssertEqual(progress.record(solved, at: date, calendar: calendar), .completed)
        let actualBoards = prepared.boards.map { board in progress.snapshot.boards.first(where: { $0.slot == board.slot }) ?? board }
        let actualSession = LocalDailyReadySession(token: .init(admission: prepared.admission, revision: 2),
                                                   boards: actualBoards, completedCount: try XCTUnwrap(progress.completedCount(at: date, calendar: calendar)))
        XCTAssertEqual(try XCTUnwrap(DailyPresentation(actualSession)).completed, Set([magic.slot]))
    }
}
