import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class LoopPracticeStateTests:XCTestCase {
    func testLocalSnapshotAndLockedLinks()throws {
        for difficulty in LoopPracticeGenerator.supportedDifficulties {
            var practice=try XCTUnwrap(LoopPracticeState.generate(difficulty:difficulty,seed:42))
            let initial=practice.snapshot
            let empty=try XCTUnwrap(practice.links.firstIndex{$0==nil})
            XCTAssertFalse(practice.cycle(at:-1))
            XCTAssertEqual(initial,practice.snapshot)
            XCTAssertTrue(practice.cycle(at:empty))
            XCTAssertEqual(practice.links[empty],true)
            XCTAssertTrue(practice.cycle(at:empty))
            XCTAssertEqual(practice.links[empty],false)
            XCTAssertTrue(practice.undo())
            XCTAssertEqual(practice.links[empty],true)
            let restored=try XCTUnwrap(LoopPracticeState.restore(practice.snapshot))
            XCTAssertEqual(practice.links,restored.links)
            XCTAssertFalse(restored.canUndo)
            if let fixed=practice.puzzle.fixed.firstIndex(where:{$0 != nil}) {
                XCTAssertFalse(practice.set(nil,at:fixed))
                var bad=practice.snapshot.links;bad[fixed]=nil
                let s=practice.snapshot
                XCTAssertNil(LoopPracticeState.restore(.init(family:s.family,recipeVersion:s.recipeVersion,difficulty:s.difficulty,seed:s.seed,links:bad)))
            }
            XCTAssertFalse(practice.solved)
            XCTAssertNil(practice.boundary)
        }
    }
    func testAllActualRuleCompletionsAndMalformedSnapshot()throws {
        var game=try XCTUnwrap(LoopPracticeState.generate(difficulty:.easy,seed:42))
        // Discover the unique legal complete state through the public rule
        // validator, not a hidden solution or privileged game input.
        let unknown=game.links.indices.filter{game.links[$0]==nil}
        let solutions=(0..<(1<<unknown.count)).compactMap{mask->[Bool?]? in
            var x=game.links
            for (i,e) in unknown.enumerated(){x[e]=(mask & (1<<i)) != 0}
            return game.puzzle.isSolved(x) ? x:nil
        }
        XCTAssertEqual(solutions.count,1)
        let solution=try XCTUnwrap(solutions.first)
        for i in unknown{XCTAssertTrue(game.set(solution[i],at:i))}
        XCTAssertTrue(game.solved)
        XCTAssertNotNil(game.boundary)
        XCTAssertFalse(game.undo())
        for i in unknown{XCTAssertFalse(game.set(nil,at:i))}
        let snap=game.snapshot
        XCTAssertTrue(try XCTUnwrap(LoopPracticeState.restore(snap)).solved)
        XCTAssertNil(LoopPracticeState.restore(.init(family:"magic",recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,links:snap.links)))
        XCTAssertNil(LoopPracticeState.restore(.init(family:snap.family,recipeVersion:0,difficulty:snap.difficulty,seed:snap.seed,links:snap.links)))
        XCTAssertNil(LoopPracticeState.restore(.init(family:snap.family,recipeVersion:snap.recipeVersion,difficulty:snap.difficulty,seed:snap.seed,links:[])))
    }
}
