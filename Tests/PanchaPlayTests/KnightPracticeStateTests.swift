import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class KnightPracticeStateTests:XCTestCase{
    func testReplayGivenProtectionAndUniqueSolve()throws{
        XCTAssertEqual(KnightPracticeState.supported,[.beginner,.easy,.medium,.hard])
        XCTAssertNil(KnightPracticeState.generate(difficulty:.expert,seed:42))
        for level in KnightPracticeState.supported {
            var game=try XCTUnwrap(KnightPracticeState.generate(difficulty:level,seed:42))
            let initial=game.snapshot
            let empty=try XCTUnwrap(game.entries.firstIndex{$0==nil})
            let given=try XCTUnwrap(game.puzzle.givens.firstIndex{$0 != nil})
            XCTAssertFalse(game.enter(nil,at:given))
            XCTAssertFalse(game.enter(game.puzzle.cellCount+1,at:empty))
            XCTAssertFalse(game.enter(1,at:-1))
            XCTAssertEqual(game.snapshot,initial)
            XCTAssertTrue(game.enter(game.puzzle.solution[empty],at:empty))
            let restored=try XCTUnwrap(KnightPracticeState.restore(game.snapshot))
            XCTAssertEqual(restored.entries,game.entries)
            XCTAssertEqual(restored.puzzle,game.puzzle)
            XCTAssertFalse(restored.canUndo)
            if game.canUndo {
                XCTAssertTrue(game.undo());XCTAssertEqual(game.snapshot,initial)
            }
            for i in game.puzzle.givens.indices where game.puzzle.givens[i]==nil {
                if !game.solved{_ = game.enter(game.puzzle.solution[i],at:i)}
            }
            XCTAssertTrue(game.solved)
            XCTAssertTrue(game.conflicts.isEmpty)
            XCTAssertFalse(game.enter(nil,at:empty))
            let snap=game.snapshot
            XCTAssertTrue(try XCTUnwrap(KnightPracticeState.restore(snap)).solved)
            var broken=snap.entries;broken[given]=nil
            XCTAssertNil(KnightPracticeState.restore(.init(family:snap.family,recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,entries:broken)))
            XCTAssertNil(KnightPracticeState.restore(.init(family:"magic",recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,entries:snap.entries)))
            XCTAssertNil(KnightPracticeState.restore(.init(family:snap.family,recipeVersion:1,difficulty:snap.difficulty,seed:snap.seed,entries:snap.entries)))
        }
    }
}
