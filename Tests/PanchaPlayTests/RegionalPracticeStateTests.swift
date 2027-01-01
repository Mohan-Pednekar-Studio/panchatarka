import Foundation
import PuzzleMechanics
import XCTest
@testable import PanchaPlay

final class RegionalPracticeStateTests: XCTestCase {
    /// Hints win, every step saves and replays, and undo returns to the start.
    private func check<Game: PracticeGame>(_ start: Game) throws {
        var game = start
        XCTAssertFalse(game.canUndo)
        var steps = 0
        while !game.solved, steps < 100, let move = game.hint {
            XCTAssertTrue(game.apply(move))
            if steps == 0, !game.solved {
                var back = game
                XCTAssertTrue(back.undo())
                XCTAssertEqual(back.snapshot, start.snapshot)
            }
            let data = try JSONEncoder().encode(game.snapshot)
            let snapshot = try JSONDecoder().decode(Game.Snapshot.self, from: data)
            XCTAssertEqual(Game.restore(snapshot)?.snapshot, game.snapshot)
            steps += 1
        }
        XCTAssertTrue(game.solved)
        XCTAssertFalse(game.apply(.undo))
    }

    func testEveryNewPuzzleCanBeSolvedAndReplayed() throws {
        for level in TigerTrapGenerator.supportedDifficulties {
            try check(try XCTUnwrap(TigerTrapPracticeState.generate(difficulty: level, seed: 7)))
        }
        for level in SeedCaptureGenerator.supportedDifficulties {
            try check(try XCTUnwrap(SeedCapturePracticeState.generate(difficulty: level, seed: 7)))
        }
        try check(try XCTUnwrap(RingMazePracticeState.generate(difficulty: .beginner, seed: 7)))
    }

    func testNewPuzzlesHaveTheirOwnSaves() {
        let keys = [TigerTrapPracticeState.saveKey, SeedCapturePracticeState.saveKey, RingMazePracticeState.saveKey]
        XCTAssertEqual(Set(keys).count, keys.count)
        XCTAssertEqual(TigerTrapPracticeState.family, PracticeFamily.baghBandi.rawValue)
        XCTAssertEqual(SeedCapturePracticeState.family, PracticeFamily.vaiLungThlan.rawValue)
        XCTAssertEqual(RingMazePracticeState.family, PracticeFamily.chakravyuha.rawValue)
    }
}
