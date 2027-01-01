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

    func testTimeText() {
        XCTAssertEqual(PracticeClock.text(0), "0:00")
        XCTAssertEqual(PracticeClock.text(65.9), "1:05")
        XCTAssertEqual(PracticeClock.text(3_725), "1:02:05")
    }
}
