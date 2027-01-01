import Foundation
import XCTest
@testable import PanchaPlay

final class MeruPracticeStateTests: XCTestCase {
    func testTypingUndoAndGivensAreProtected() throws {
        var state = try XCTUnwrap(MeruPracticeState.generate(difficulty: .beginner, seed: 11))
        let open = try XCTUnwrap(state.puzzle.givens.firstIndex(of: nil))
        let given = try XCTUnwrap(state.puzzle.givens.firstIndex { $0 != nil })
        XCTAssertFalse(state.type(1, at: given))
        XCTAssertFalse(state.type(0, at: open))
        XCTAssertTrue(state.type(1, at: open))
        XCTAssertTrue(state.type(4, at: open))
        XCTAssertEqual(state.entries[open], 14)
        XCTAssertTrue(state.type(9, at: open))
        XCTAssertEqual(state.entries[open], 9, "149 passes the largest stone, so 9 starts again")
        XCTAssertTrue(state.undo())
        XCTAssertEqual(state.entries[open], 14)
        XCTAssertTrue(state.enter(nil, at: open))
        XCTAssertFalse(state.solved)
    }

    func testHintsAloneSolveEveryBand() throws {
        for difficulty in MeruPracticeState.supported {
            var state = try XCTUnwrap(MeruPracticeState.generate(difficulty: difficulty, seed: 9))
            while case .squareEnter(let stone, let value)? = state.hint(selected: nil) {
                XCTAssertTrue(state.enter(value, at: stone))
            }
            XCTAssertTrue(state.solved)
        }
    }

    func testSnapshotsReplayAndRejectTampering() throws {
        for difficulty in MeruPracticeState.supported {
            var state = try XCTUnwrap(MeruPracticeState.generate(difficulty: difficulty, seed: 5))
            let open = try XCTUnwrap(state.puzzle.givens.firstIndex(of: nil))
            XCTAssertTrue(state.type(3, at: open))
            let decoded = try JSONDecoder().decode(MeruPracticeState.Snapshot.self,
                                                   from: JSONEncoder().encode(state.snapshot))
            XCTAssertEqual(MeruPracticeState.restore(decoded)?.entries, state.entries)
            let given = try XCTUnwrap(state.puzzle.givens.firstIndex { $0 != nil })
            var entries = state.entries
            entries[given] = nil
            XCTAssertNil(MeruPracticeState.restore(.init(family: decoded.family, recipeVersion: decoded.recipeVersion,
                                                         difficulty: difficulty, seed: decoded.seed, entries: entries)))
        }
    }
}
