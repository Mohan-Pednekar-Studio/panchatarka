import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class RestartTests: XCTestCase {
    func testRestartClearsEntriesAndUndo() throws {
        var magic = try XCTUnwrap(MagicSquareSession.generate(difficulty: .beginner, seed: 12345))
        let cell = try XCTUnwrap(magic.puzzle.givens.firstIndex(of: nil))
        let start = magic.entries
        XCTAssertTrue(magic.enter(magic.puzzle.solution[cell] == magic.puzzle.symbols[0] ? magic.puzzle.symbols[1] : magic.puzzle.symbols[0], at: cell))
        magic.restart()
        XCTAssertEqual(magic.entries, start)
        XCTAssertFalse(magic.canUndo)

        var meru = try XCTUnwrap(MeruPracticeState.generate(difficulty: .beginner, seed: 11))
        let stone = try XCTUnwrap(meru.puzzle.givens.firstIndex(of: nil))
        XCTAssertTrue(meru.type(1, at: stone))
        meru.restart()
        XCTAssertEqual(meru.entries, meru.puzzle.givens)
        XCTAssertFalse(meru.canUndo)

        var loop = try XCTUnwrap(LoopPracticeState.generate(difficulty: .easy, seed: 42))
        let edge = try XCTUnwrap(loop.puzzle.fixed.firstIndex(of: nil))
        XCTAssertTrue(loop.cycle(at: edge))
        loop.restart()
        XCTAssertEqual(loop.links, loop.puzzle.fixed)
        XCTAssertFalse(loop.canUndo)
    }

    func testRestartReplaysTheSamePuzzleFromItsStart() throws {
        var mill = try XCTUnwrap(MillPracticeState.generate(difficulty: .beginner, seed: 42))
        let millStart = mill.snapshot
        XCTAssertNotNil(mill.play(point: try XCTUnwrap(mill.session.legal.first)))
        mill.restart()
        XCTAssertEqual(mill.snapshot, millStart)

        var relay = try XCTUnwrap(RelayPracticeState.generate(difficulty: .beginner, seed: 42))
        let relayStart = relay.snapshot
        XCTAssertNotNil(relay.play(pit: try XCTUnwrap(relay.session.legalPits.first)))
        relay.restart()
        XCTAssertEqual(relay.snapshot, relayStart)

        var hunt = try XCTUnwrap(HuntPracticeState.generate(difficulty: .beginner, seed: 42))
        let huntStart = hunt.snapshot
        let move = try XCTUnwrap(hunt.session.legalMoves.first)
        XCTAssertNotNil(hunt.play(from: try XCTUnwrap(move.from), to: move.to))
        hunt.restart()
        XCTAssertEqual(hunt.snapshot, huntStart)
    }

    func testRestartTakesTheSharedScreenPuzzlesBackToTheirStart() throws {
        var leap = try XCTUnwrap(LeapPracticeState.generate(game: .pretwa, difficulty: .easy, seed: 7))
        try assertRestarts(&leap)
        var tigers = try XCTUnwrap(TigerTrapPracticeState.generate(
            difficulty: try XCTUnwrap(TigerTrapGenerator.supportedDifficulties.first), seed: 7))
        try assertRestarts(&tigers)
        var seeds = try XCTUnwrap(SeedCapturePracticeState.generate(
            difficulty: try XCTUnwrap(SeedCaptureGenerator.supportedDifficulties.first), seed: 7))
        try assertRestarts(&seeds)
        var maze = try XCTUnwrap(RingMazePracticeState.generate(
            difficulty: try XCTUnwrap(RingMazeGenerator.supportedDifficulties.first), seed: 7))
        try assertRestarts(&maze)
    }

    private func assertRestarts<Game: PracticeGame>(_ game: inout Game) throws {
        let start = game.snapshot
        let move = try XCTUnwrap(game.hint)
        XCTAssertTrue(game.apply(move))
        XCTAssertNotEqual(game.snapshot, start)
        game.restart()
        XCTAssertEqual(game.snapshot, start)
    }
}
