import XCTest
import PuzzleMechanics
@testable import PanchaPlay
final class MillPracticeStateTests:XCTestCase {
    func testReplayAndUndo()throws{
        for level in MillPlacementGenerator.supportedDifficulties {
            let initial=try XCTUnwrap(MillPracticeState.generate(difficulty:level,seed:42))
            var success=0
            for point in initial.session.legal{
                var s=initial
                XCTAssertNil(s.play(point:-1));XCTAssertEqual(s.snapshot,initial.snapshot)
                _=try XCTUnwrap(s.play(point:point))
                let copy=try XCTUnwrap(MillPracticeState.restore(s.snapshot))
                XCTAssertEqual(copy.session.player,s.session.player)
                XCTAssertEqual(copy.session.defender,s.session.defender)
                XCTAssertEqual(copy.session.status,s.session.status)
                if s.session.status == .won {
                    success+=1
                    XCTAssertFalse(s.undo())
                    XCTAssertNil(s.play(point:point))
                }else{
                    if s.session.status == .playing{
                        for next in s.session.legal{
                            var t=s
                            _=try XCTUnwrap(t.play(point:next))
                            if t.session.status == .won{
                                success+=1
                                XCTAssertFalse(t.undo())
                                let restored=try XCTUnwrap(MillPracticeState.restore(t.snapshot))
                                XCTAssertEqual(restored.session.completedLine,t.session.completedLine)
                            }
                        }
                    }
                    XCTAssertTrue(s.undo());XCTAssertEqual(s.snapshot,initial.snapshot)
                }
            }
            XCTAssertGreaterThan(success,0)
            let snap=initial.snapshot
            XCTAssertNil(MillPracticeState.restore(.init(family:"wrong",recipeVersion:snap.recipeVersion,difficulty:level,seed:snap.seed,inputs:[])))
            XCTAssertNil(MillPracticeState.restore(.init(family:snap.family,recipeVersion:0,difficulty:level,seed:snap.seed,inputs:[])))
            XCTAssertNil(MillPracticeState.restore(.init(family:snap.family,recipeVersion:snap.recipeVersion,difficulty:level,seed:snap.seed,inputs:[-1])))
        }
    }
}
