import Foundation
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

    func testTakingBackTheLatestIsFreeAndEarlierOnesCostMore() {
        var clock = PracticeClock(puzzle: "a")
        clock.move(from: [nil, nil, nil], to: [1, nil, nil], at: at(0))
        clock.move(from: [1, nil, nil], to: [1, 2, nil], at: at(0))
        clock.move(from: [1, 2, nil], to: [1, 2, 3], at: at(0))
        clock.move(from: [1, 2, 3], to: [1, 2, nil], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 0, "the latest entry is free")
        clock.move(from: [1, 2, nil], to: [1, nil, nil], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 1)
        clock.move(from: [1, nil, nil], to: [1, 5, nil], at: at(0))
        clock.move(from: [1, 5, nil], to: [1, 6, nil], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 1, "overwriting the latest is free")
        clock.move(from: [1, 6, nil], to: [4, 6, nil], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 3, "overwriting an earlier one costs, and more each time")
    }

    func testHintsAndRestartCostNothingAndTheCountCarriesOn() {
        var clock = PracticeClock(puzzle: "a")
        clock.move(from: [nil, nil], to: [1, nil], at: at(0))
        clock.move(from: [1, nil], to: [1, 2], at: at(0))
        clock.move(from: [1, 2], to: [3, 2], free: true, at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 0)
        clock.move(from: [3, 2], to: [3, nil], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 1)
        clock.forgetLatest()
        clock.move(from: [nil, nil], to: [7, nil], at: at(0))
        clock.move(from: [7, nil], to: [7, 8], at: at(0))
        clock.move(from: [7, 8], to: [9, 8], at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 3)
    }

    func testOnlyTheFirstUndoAfterAMoveIsFreeInAMoveSequence() {
        var clock = PracticeClock(puzzle: "a")
        for count in 0..<3 {
            clock.move(from: PracticeClock.entries(moves: count), to: PracticeClock.entries(moves: count + 1), at: at(0))
        }
        clock.move(from: PracticeClock.entries(moves: 3), to: PracticeClock.entries(moves: 2), at: at(0))
        clock.move(from: PracticeClock.entries(moves: 2), to: PracticeClock.entries(moves: 1), at: at(0))
        clock.move(from: PracticeClock.entries(moves: 1), to: PracticeClock.entries(moves: 0), at: at(0))
        XCTAssertEqual(clock.elapsed(at: at(0)), 3)
    }

    func testAClockSavedWithoutPenaltyFieldsStillLoads() throws {
        let saved = Data(#"{"puzzle":"a","started":true,"finished":false,"banked":12}"#.utf8)
        let clock = try JSONDecoder().decode(PracticeClock.self, from: saved)
        XCTAssertEqual(clock.elapsed(at: at(0)), 12)
    }

    func testTimeText() {
        XCTAssertEqual(PracticeClock.text(0), "0:00")
        XCTAssertEqual(PracticeClock.text(65.9), "1:05")
        XCTAssertEqual(PracticeClock.text(3_725), "1:02:05")
    }
}
