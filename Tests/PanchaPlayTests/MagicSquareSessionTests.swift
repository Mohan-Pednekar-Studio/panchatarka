import XCTest
@testable import PanchaPlay

final class MagicSquareSessionTests: XCTestCase {
    func testGeneratedBothBandsAndExactRestore() throws {
        for band in MagicSquareSession.supported {
            let game = try XCTUnwrap(MagicSquareSession.generate(difficulty: band, seed: 12345))
            XCTAssertEqual(game.puzzle.difficulty, band)
            let restored = try XCTUnwrap(MagicSquareSession.restore(game.snapshot))
            XCTAssertEqual(restored.puzzle, game.puzzle)
            XCTAssertEqual(restored.entries, game.entries)
            XCTAssertFalse(game.solved)
        }
    }
    func testGivenLockedInputUndoAndCompletion() throws {
        var game = try XCTUnwrap(MagicSquareSession.generate(difficulty: .beginner, seed: 12345))
        let given = try XCTUnwrap(game.puzzle.givens.firstIndex(where: { $0 != nil }))
        let blank = try XCTUnwrap(game.puzzle.givens.firstIndex(where: { $0 == nil }))
        XCTAssertFalse(game.enter(nil, at: given))
        XCTAssertFalse(game.enter(100, at: blank))
        XCTAssertFalse(game.enter(1, at: -1))
        XCTAssertTrue(game.enter(game.puzzle.solution[blank], at: blank))
        XCTAssertTrue(game.hasProgress || game.solved)
        if !game.solved {
            XCTAssertFalse(game.enter(game.puzzle.solution[blank], at: blank))
            game.undo()
            XCTAssertNil(game.entries[blank])
            XCTAssertFalse(game.canUndo)
        }
        for cell in game.entries.indices where game.puzzle.givens[cell] == nil {
            _ = game.enter(game.puzzle.solution[cell], at: cell)
        }
        XCTAssertTrue(game.solved)
        XCTAssertTrue(game.conflicts.isEmpty)
        XCTAssertFalse(game.enter(nil, at: blank))
        XCTAssertFalse(game.canUndo)
    }
    func testRejectMalformedSave() throws {
        let game = try XCTUnwrap(MagicSquareSession.generate(difficulty: .beginner, seed: 12345))
        let snap = game.snapshot
        XCTAssertNil(MagicSquareSession.restore(.init(recipeVersion: 0, difficulty: snap.difficulty, seed: snap.seed, entries: snap.entries)))
        XCTAssertNil(MagicSquareSession.restore(.init(recipeVersion: 2, difficulty: snap.difficulty, seed: snap.seed, entries: [])))
        var corrupt = snap.entries
        let given = try XCTUnwrap(game.puzzle.givens.firstIndex(where: { $0 != nil }))
        corrupt[given] = nil
        XCTAssertNil(MagicSquareSession.restore(.init(recipeVersion: 2, difficulty: snap.difficulty, seed: snap.seed, entries: corrupt)))
    }
}
