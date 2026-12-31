import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class PracticeLevelTests: XCTestCase {
    func testMagicSquareOffersFiveLevelsThatGenerateAndReplay() throws {
        XCTAssertEqual(MagicSquareSession.supported, Difficulty.allCases)
        for band in MagicSquareSession.supported {
            for seed in UInt64(1)...4 {
                let game = try XCTUnwrap(MagicSquareSession.generate(difficulty: band, seed: seed), "\(band) \(seed)")
                XCTAssertEqual(game.puzzle.difficulty, band)
                let restored = try XCTUnwrap(MagicSquareSession.restore(game.snapshot))
                XCTAssertEqual(restored.puzzle.givens, game.puzzle.givens)
            }
        }
    }

    func testThreeTurnBoardsSaveAndRestoreAfterTwoMoves() throws {
        for seed in UInt64(1)...4 {
            var mill = try XCTUnwrap(MillPracticeState.generate(difficulty: .medium, seed: seed))
            for _ in 0..<2 {
                guard case .mill(let point)? = mill.hint else { return XCTFail("no hint") }
                XCTAssertNotNil(mill.play(point: point))
            }
            XCTAssertEqual(MillPracticeState.restore(mill.snapshot)?.snapshot, mill.snapshot)

            var relay = try XCTUnwrap(RelayPracticeState.generate(difficulty: .medium, seed: seed))
            while case .relay(let pit)? = relay.hint { XCTAssertNotNil(relay.play(pit: pit)) }
            XCTAssertEqual(relay.session.status, .won)
            XCTAssertEqual(RelayPracticeState.restore(relay.snapshot)?.snapshot, relay.snapshot)
        }
    }

    func testDaySavedUnderThePreviousEngineStillMatches() throws {
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let date = try XCTUnwrap(ISO8601DateFormatter().date(from: "2027-01-01T06:00:00Z"))
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: calendar, difficulty: .beginner))
        let current = try XCTUnwrap(LocalDailyPrepared.prepare(plan)).admission
        func saved(_ revision: String) -> LocalDailyAdmission {
            .init(version: current.version, engineRevision: revision, day: current.day,
                  difficulty: current.difficulty, receipts: current.receipts)
        }
        XCTAssertTrue(saved("f8bcdc6a8be4d811017706b774f4b05a1a41607a").matches(current))
        XCTAssertFalse(saved(String(repeating: "0", count: 40)).matches(current))
    }

    func testNotesStayWithTheirBoard() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "PracticeLevelTests"))
        defer { defaults.removePersistentDomain(forName: "PracticeLevelTests") }
        var notes = PanchaNotes(puzzle: "a")
        notes.toggle(3, at: 0)
        notes.toggle(1, at: 0)
        notes.toggle(3, at: 0)
        XCTAssertEqual(notes[0], [1])
        XCTAssertFalse(notes.isEmpty)
        XCTAssertEqual(PanchaNotes.spoken(nil, notes: notes[0]), "empty, notes 1")
        XCTAssertEqual(PanchaNotes.spoken(4, notes: notes[0]), "4")
        notes.save(key: "notes", to: defaults)
        XCTAssertEqual(PanchaNotes.load(key: "notes", puzzle: "a", from: defaults)[0], [1])
        XCTAssertEqual(PanchaNotes.load(key: "notes", puzzle: "b", from: defaults)[0], [])
    }
}
