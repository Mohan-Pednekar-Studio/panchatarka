import XCTest
@testable import PanchaPlay

final class PandiagonalSessionTests: XCTestCase {
    func testBothBandsAndRestoreExactProgress() throws {
        for level in PandiagonalSession.supported {
            var game=try XCTUnwrap(PandiagonalSession.generate(difficulty:level,seed:12345))
            let blank=try XCTUnwrap(game.entries.firstIndex{$0==nil})
            let given=try XCTUnwrap(game.puzzle.givens.firstIndex{$0 != nil})
            XCTAssertFalse(game.enter(nil,at:given))
            XCTAssertFalse(game.enter(17,at:blank))
            XCTAssertFalse(game.enter(1,at:-1))
            XCTAssertTrue(game.enter(game.puzzle.solution[blank],at:blank))
            let restored=try XCTUnwrap(PandiagonalSession.restore(game.snapshot))
            XCTAssertEqual(restored.puzzle,game.puzzle)
            XCTAssertEqual(restored.entries,game.entries)
            XCTAssertFalse(restored.canUndo)
            if !game.solved {
                game.undo()
                XCTAssertNil(game.entries[blank])
            }
            for cell in game.entries.indices where game.puzzle.givens[cell]==nil {
                _=game.enter(game.puzzle.solution[cell],at:cell)
            }
            XCTAssertTrue(game.solved)
            XCTAssertTrue(game.conflicts.isEmpty)
            XCTAssertFalse(game.enter(nil,at:blank))
        }
    }
    func testMalformedSaveNeverOverwritesClues() throws {
        let p=try XCTUnwrap(PandiagonalSession.generate(difficulty:.beginner,seed:43))
        let snap=p.snapshot
        let given=try XCTUnwrap(p.puzzle.givens.firstIndex{$0 != nil})
        var entries=snap.entries;entries[given]=nil
        XCTAssertNil(PandiagonalSession.restore(.init(recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,entries:entries)))
        XCTAssertNil(PandiagonalSession.restore(.init(recipeVersion:0,difficulty:snap.difficulty,seed:snap.seed,entries:snap.entries)))
        XCTAssertNil(PandiagonalSession.restore(.init(recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,entries:[])))
        XCTAssertNil(PandiagonalSession.restore(.init(recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,entries:snap.entries,family:"magic")))
        XCTAssertNotEqual(PandiagonalSession.saveKey,"panchatarka.practice.magic-square.v2")
    }
}
