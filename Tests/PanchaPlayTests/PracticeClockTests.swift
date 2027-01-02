import Foundation
import PuzzleMechanics
import XCTest
@testable import PanchaPlay

final class PracticeClockTests: XCTestCase {
    private func at(_ seconds: TimeInterval) -> Date { Date(timeIntervalSinceReferenceDate: seconds) }

    func testStartsOnlyOnPlayAndStopsWhilePaused() {
        var clock = PracticeClock(puzzle: "a")
        XCTAssertFalse(clock.started)
        XCTAssertFalse(clock.paused)
        XCTAssertEqual(clock.elapsed(at: at(100)), 0)
        clock.play(at: at(100))
        clock.play(at: at(105))
        clock.pause(at: at(110))
        XCTAssertTrue(clock.paused)
        XCTAssertEqual(clock.elapsed(at: at(500)), 10)
        clock.play(at: at(500))
        clock.finish(at: at(505))
        clock.play(at: at(600))
        XCTAssertFalse(clock.paused)
        XCTAssertEqual(clock.elapsed(at: at(700)), 15)
    }

    func testReopenedBoardIsPausedAndOtherBoardsStartFresh() throws {
        let name = "PracticeClockTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var clock = PracticeClock(puzzle: "a")
        clock.play(at: at(0))
        clock.pause(at: at(30))
        clock.play(at: at(40))
        clock.save(key: "clock", to: defaults)
        let reopened = PracticeClock.load(key: "clock", puzzle: "a", from: defaults)
        XCTAssertTrue(reopened.paused)
        XCTAssertEqual(reopened.elapsed(at: at(999)), 30)
        XCTAssertFalse(PracticeClock.load(key: "clock", puzzle: "b", from: defaults).started)
    }

    func testAMoveSavesTheTimeSoFarWithoutAPause() throws {
        let name = "PracticeClockTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var clock = PracticeClock(puzzle: "a")
        clock.play(at: at(100))
        let first = clock
        clock.play(at: at(130))
        XCTAssertNotEqual(clock, first, "an accepted move must change the clock so it is saved")
        XCTAssertEqual(clock.elapsed(at: at(140)), 40)
        clock.save(key: "clock", to: defaults)
        let reopened = PracticeClock.load(key: "clock", puzzle: "a", from: defaults)
        XCTAssertTrue(reopened.paused)
        XCTAssertEqual(reopened.elapsed(at: at(150)), 30)
    }

    // These are the real accepted SquarePractice edits from the visible
    // numeric controls. The UI's clock keeper treats each changed board
    // snapshot as play(at:), which banks only normal elapsed time.
    func testOlderUndoOverwriteAndEraseKeepOnlyActualElapsedTime() throws {
        let cases: [(SquareFamily, Difficulty)] = [(.magic, .beginner), (.pandiagonal, .easy)]
        for (family, band) in cases {
            var board = try XCTUnwrap(SquarePractice.generate(family: family, difficulty: band, seed: 12345))
            var clock = PracticeClock(puzzle: board.id)
            let answer: [Int]
            switch board {
            case .magic(let state): answer = state.puzzle.solution
            case .pandiagonal(let state): answer = state.puzzle.solution
            }
            let empty = board.entries.indices.filter(board.editable)
            XCTAssertGreaterThan(empty.count, 1)
            let first = empty[0], second = empty[1]
            let wrong = board.symbols.filter { $0 != answer[first] }
            XCTAssertGreaterThan(wrong.count, 1)
            var states = [board.entries]
            var seconds: TimeInterval = 100
            let edits: [(Int, Int?)] = [(first, wrong[0]), (second, answer[second]),
                                       (first, wrong[1]), (second, nil)]
            for (index, value) in edits {
                XCTAssertTrue(board.enter(value, at: index))
                XCTAssertFalse(board.solved)
                states.append(board.entries)
                clock.play(at: at(seconds))
                XCTAssertEqual(clock.elapsed(at: at(seconds)), seconds - 100)
                XCTAssertEqual(clock.elapsed(at: at(seconds + 1)), seconds - 99)
                XCTAssertFalse(clock.paused)
                seconds += 3
            }
            // Take back multiple edits, including earlier ones. Restore
            // the exact board and do not add even one artificial second.
            for prior in states.dropLast().reversed() {
                XCTAssertTrue(board.canUndo)
                board.undo()
                XCTAssertEqual(board.entries, prior)
                clock.play(at: at(seconds))
                XCTAssertEqual(clock.elapsed(at: at(seconds)), seconds - 100)
                XCTAssertEqual(clock.elapsed(at: at(seconds + 1)), seconds - 99)
                XCTAssertFalse(clock.paused)
                seconds += 3
            }
            XCTAssertFalse(board.canUndo)
            XCTAssertEqual(board.entries, states[0])
            // Undoing back to the initial board must not reset real time.
            XCTAssertEqual(clock.elapsed(at: at(seconds)), seconds - 100)
            XCTAssertTrue(clock.started)
        }
    }

    func testTimeText() {
        XCTAssertEqual(PracticeClock.text(0), "0:00")
        XCTAssertEqual(PracticeClock.text(65.9), "1:05")
        XCTAssertEqual(PracticeClock.text(3_725), "1:02:05")
    }
}
