import Foundation
import PuzzleMechanics
import XCTest
@testable import PanchaPlay

final class LeapPracticeStateTests: XCTestCase {
    func testHintsSolveEveryGameAndSavesReplay() throws {
        for kind in LeapGame.allCases {
            for level in LeapGenerator.supportedDifficulties {
                var game = try XCTUnwrap(LeapPracticeState.generate(game: kind, difficulty: level, seed: 7))
                XCTAssertFalse(game.canUndo)
                var steps = 0
                while case .leap(let from, let to)? = game.hint, steps < 30 {
                    XCTAssertNotNil(game.play(from: from, to: to))
                    let data = try JSONEncoder().encode(game.snapshot)
                    let snapshot = try JSONDecoder().decode(LeapPracticeState.Snapshot.self, from: data)
                    XCTAssertEqual(LeapPracticeState.restore(snapshot)?.snapshot, game.snapshot)
                    steps += 1
                }
                XCTAssertEqual(game.session.status, .won, "\(kind) \(level)")
            }
        }
    }

    func testEachGameKeepsItsOwnSaveAndUndoReturnsToTheStart() throws {
        XCTAssertEqual(Set(LeapGame.allCases.map(LeapPracticeState.saveKey)).count, LeapGame.allCases.count)
        XCTAssertEqual(LeapPracticeState.saveKey(.pretwa), "panchatarka.practice.pretwa.v1")
        var game = try XCTUnwrap(LeapPracticeState.generate(game: .pretwa, difficulty: .easy, seed: 7))
        let start = game.snapshot
        guard case .leap(let from, let to)? = game.hint else { return XCTFail("no hint") }
        XCTAssertNotNil(game.play(from: from, to: to))
        XCTAssertTrue(game.undo())
        XCTAssertEqual(game.snapshot, start)
        XCTAssertNil(game.play(from: -1, to: 0))
        XCTAssertNil(LeapPracticeState.restore(.init(family: "mill", recipeVersion: 1,
                                                     difficulty: .easy, seed: 7, inputs: [])))
        XCTAssertNil(LeapPracticeState.restore(.init(family: "pretwa", recipeVersion: 1,
                                                     difficulty: .easy, seed: 7,
                                                     inputs: [.init(from: 0, to: 0)])))
    }
}
