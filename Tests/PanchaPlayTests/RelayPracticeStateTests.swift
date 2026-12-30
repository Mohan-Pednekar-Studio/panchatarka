import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class RelayPracticeStateTests:XCTestCase {
    func testInputOnlyReplayUndoAndWonFreeze()throws{
        for level in RelaySowingPracticeGenerator.supportedDifficulties {
            let initial=try XCTUnwrap(RelayPracticeState.generate(difficulty:level,seed:42))
            var won=0
            for pit in initial.session.legalPits {
                var game=initial
                XCTAssertNil(game.play(pit:-1));XCTAssertEqual(game.snapshot,initial.snapshot)
                XCTAssertNotNil(game.play(pit:pit))
                let restored=try XCTUnwrap(RelayPracticeState.restore(game.snapshot))
                XCTAssertEqual(restored.session.pits,game.session.pits)
                XCTAssertEqual(restored.session.held,game.session.held)
                XCTAssertEqual(restored.session.status,game.session.status)
                XCTAssertEqual(restored.session.collected,game.session.collected)
                if game.session.status == .won {
                    won+=1;XCTAssertFalse(game.undo());XCTAssertNil(game.play(pit:pit))
                }else if game.session.status == .playing{
                    var canWin=false
                    for next in game.session.legalPits{
                        var follow=game
                        _=follow.play(pit:next)
                        if follow.session.status == .won {
                            canWin=true;XCTAssertFalse(follow.undo())
                            XCTAssertTrue(try XCTUnwrap(RelayPracticeState.restore(follow.snapshot)).session.status == .won)
                        }
                    }
                    if canWin{won+=1}
                }
                if game.canUndo{XCTAssertTrue(game.undo());XCTAssertEqual(game.snapshot,initial.snapshot)}
            }
            XCTAssertEqual(won,1)
            let snap=initial.snapshot
            XCTAssertNil(RelayPracticeState.restore(.init(family:"magic-square",recipeVersion:snap.recipeVersion,difficulty:level,seed:snap.seed,inputs:[])))
            XCTAssertNil(RelayPracticeState.restore(.init(family:snap.family,recipeVersion:0,difficulty:level,seed:snap.seed,inputs:[])))
            XCTAssertNil(RelayPracticeState.restore(.init(family:snap.family,recipeVersion:snap.recipeVersion,difficulty:level,seed:snap.seed,inputs:[99])))
            XCTAssertNil(RelayPracticeState.restore(.init(family:snap.family,recipeVersion:snap.recipeVersion,difficulty:level,seed:snap.seed,inputs:[0,0,0])))
        }
    }
}
