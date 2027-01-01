import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class PracticeHintTests: XCTestCase {
    private func first<T>(_ make: (UInt64) -> T?) throws -> T {
        var found: T?
        for seed in 1...200 where found == nil { found = make(UInt64(seed)) }
        return try XCTUnwrap(found)
    }

    func testCellPrefersSelectionThenEmptyThenWrong() {
        let solution = [1, 2, 3]
        let all: (Int) -> Bool = { _ in true }
        XCTAssertEqual(PracticeHint.cell(entries: [9, nil, 3], solution: solution, selected: 0, editable: all)?.index, 0)
        XCTAssertEqual(PracticeHint.cell(entries: [9, nil, 3], solution: solution, selected: 2, editable: all)?.index, 1)
        XCTAssertEqual(PracticeHint.cell(entries: [9, 2, 3], solution: solution, selected: nil, editable: all)?.value, 1)
        XCTAssertNil(PracticeHint.cell(entries: [1, 2, 3], solution: solution, selected: nil, editable: all))
    }

    func testHintsAloneSolveTheNumberPuzzles() throws {
        var square = try first { SquarePractice.generate(family: .magic, difficulty: .easy, seed: $0) }
        guard case .magic(let magic) = square else { return XCTFail() }
        while let next = PracticeHint.cell(entries: square.entries, solution: magic.puzzle.solution,
                                           selected: nil, editable: square.editable) {
            XCTAssertTrue(square.enter(next.value, at: next.index))
        }
        XCTAssertTrue(square.solved)
    }

    func testHintsAloneSolveEveryTacticalBand() throws {
        for difficulty in [Difficulty.beginner, .easy, .medium] {
            var hunt = try first { HuntPracticeState.generate(difficulty: difficulty, seed: $0) }
            while case .hunt(let from, let to)? = hunt.hint { XCTAssertNotNil(hunt.play(from: from, to: to)) }
            XCTAssertEqual(hunt.session.status, .won)

            var relay = try first { RelayPracticeState.generate(difficulty: difficulty, seed: $0) }
            while case .relay(let pit)? = relay.hint { XCTAssertNotNil(relay.play(pit: pit)) }
            XCTAssertEqual(relay.session.status, .won)

            var mill = try first { MillPracticeState.generate(difficulty: difficulty, seed: $0) }
            while case .mill(let point)? = mill.hint { XCTAssertNotNil(mill.play(point: point)) }
            XCTAssertEqual(mill.session.status, .won)
        }
    }

    func testHintsAloneSolveTheLoop() throws {
        var loop = try first { LoopPracticeState.generate(difficulty: .easy, seed: $0) }
        while case .loopSet(let edge, let value)? = loop.hint { XCTAssertTrue(loop.set(value, at: edge)) }
        XCTAssertTrue(loop.solved)
    }
}
