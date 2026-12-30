import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class HuntPracticeStateTests: XCTestCase {
    func testInvalidTapDoesNotChangeSnapshotAndReplayIsDeterministic() throws {
        for level in HuntPracticeGenerator.supportedDifficulties {
            var practice = try XCTUnwrap(HuntPracticeState.generate(difficulty: level, seed: 42))
            let initial = practice.snapshot
            XCTAssertFalse(practice.hasProgress)
            XCTAssertNil(practice.play(from: -1, to: 23))
            XCTAssertEqual(initial, practice.snapshot)
            let first = try XCTUnwrap(practice.session.legalMoves.first)
            let from = try XCTUnwrap(first.from)
            XCTAssertNotNil(practice.play(from: from, to: first.to))
            let saved = try JSONEncoder().encode(practice.snapshot)
            let restored = try XCTUnwrap(HuntPracticeState.restore(
                JSONDecoder().decode(HuntPracticeState.Snapshot.self, from: saved)))
            XCTAssertEqual(practice.session.board, restored.session.board)
            XCTAssertEqual(practice.session.status, restored.session.status)
            XCTAssertEqual(practice.session.remainingHunterTurns, restored.session.remainingHunterTurns)
            XCTAssertEqual(practice.inputs, restored.inputs)
            let snapshot = practice.snapshot
            if practice.canUndo {
                XCTAssertTrue(practice.undo())
                XCTAssertEqual(practice.snapshot, initial)
                XCTAssertEqual(practice.session.board, practice.session.puzzle.board)
            } else {
                XCTAssertEqual(snapshot, practice.snapshot)
            }
        }
    }

    func testMalformedAndPostTerminalHistoryRejected() throws {
        let p = try XCTUnwrap(HuntPracticeState.generate(difficulty: .beginner, seed: 42))
        let s = p.snapshot
        func candidate(family: String = "hunt", version: Int = 1, moves: [HuntPracticeState.Input]) -> HuntPracticeState.Snapshot {
            .init(family: family, recipeVersion: version, difficulty: s.difficulty, seed: s.seed, inputs: moves)
        }
        XCTAssertNil(HuntPracticeState.restore(candidate(family: "magic", moves: [])))
        XCTAssertNil(HuntPracticeState.restore(candidate(version: 0, moves: [])))
        XCTAssertNil(HuntPracticeState.restore(candidate(moves: [.init(from: 99, to: 0)])))
        let first = try XCTUnwrap(p.session.legalMoves.first)
        let move = HuntPracticeState.Input(from: try XCTUnwrap(first.from), to: first.to)
        XCTAssertNil(HuntPracticeState.restore(candidate(moves: [move, move])))
    }
}
