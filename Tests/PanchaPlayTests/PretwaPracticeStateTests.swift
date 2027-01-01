import Foundation
import PuzzleMechanics
import XCTest
@testable import PanchaPlay

final class PretwaPracticeStateTests: XCTestCase {
    func testHintsSolveEveryLevelAndSavesReplay() throws {
        for level in PretwaGenerator.supportedDifficulties {
            var game = try XCTUnwrap(PretwaPracticeState.generate(difficulty: level, seed: 7))
            XCTAssertFalse(game.canUndo)
            var steps = 0
            while case .pretwa(let from, let to)? = game.hint, steps < 30 {
                XCTAssertNotNil(game.play(from: from, to: to))
                let data = try JSONEncoder().encode(game.snapshot)
                let snapshot = try JSONDecoder().decode(PretwaPracticeState.Snapshot.self, from: data)
                XCTAssertEqual(PretwaPracticeState.restore(snapshot)?.snapshot, game.snapshot)
                steps += 1
            }
            XCTAssertEqual(game.session.status, .won, "\(level)")
        }
    }

    func testUndoAndRefusedSaves() throws {
        var game = try XCTUnwrap(PretwaPracticeState.generate(difficulty: .easy, seed: 7))
        let start = game.snapshot
        guard case .pretwa(let from, let to)? = game.hint else { return XCTFail("no hint") }
        XCTAssertNotNil(game.play(from: from, to: to))
        XCTAssertTrue(game.undo())
        XCTAssertEqual(game.snapshot, start)
        XCTAssertNil(game.play(from: -1, to: 0))
        XCTAssertNil(PretwaPracticeState.restore(.init(family: "mill-placement", recipeVersion: 1,
                                                       difficulty: .easy, seed: 7, inputs: [])))
        XCTAssertNil(PretwaPracticeState.restore(.init(family: PretwaPracticeState.family, recipeVersion: 1,
                                                       difficulty: .easy, seed: 7,
                                                       inputs: [.init(from: 0, to: 0)])))
    }
}
