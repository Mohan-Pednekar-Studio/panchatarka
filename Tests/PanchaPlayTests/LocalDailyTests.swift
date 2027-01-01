import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class LocalDailyTests: XCTestCase {
    private func date(_ iso: String) -> Date {
        ISO8601DateFormatter().date(from: iso)!
    }

    func testPinnedCivilDayAndStableDeterministicSelection() throws {
        let india = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let utc = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Etc/UTC"))
        XCTAssertNil(LocalDailyCalendar(timeZoneID: "not-a-timezone"))
        let before = date("2026-12-30T18:29:59Z")
        let after = date("2026-12-30T18:30:00Z")
        let early = try XCTUnwrap(LocalDailyPlan.make(at: before, calendar: india, difficulty: .beginner))
        let same = try XCTUnwrap(LocalDailyPlan.make(at: date("2026-12-30T00:00:00Z"), calendar: india, difficulty: .beginner))
        let next = try XCTUnwrap(LocalDailyPlan.make(at: after, calendar: india, difficulty: .beginner))
        XCTAssertEqual(early.slots, same.slots)
        XCTAssertNotEqual(early.day, next.day)
        XCTAssertNotEqual(early.slots.map(\.requestedSeed), next.slots.map(\.requestedSeed))
        let utcPlan = try XCTUnwrap(LocalDailyPlan.make(at: before, calendar: utc, difficulty: .beginner))
        XCTAssertEqual(early.slots.map(\.requestedSeed), utcPlan.slots.map(\.requestedSeed))
        XCTAssertNotEqual(early.day, utcPlan.day)
        let newYork = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "America/New_York"))
        XCTAssertEqual(newYork.day(at: date("2026-03-08T06:59:59Z")), newYork.day(at: date("2026-03-08T07:00:00Z")))
    }

    func testUniqueEligibleFamiliesAndNoUnsupportedBandFallback() throws {
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Etc/UTC"))
        let now = date("2026-12-30T12:00:00Z")
        for band in [Difficulty.beginner, .easy, .medium] {
            let plan = try XCTUnwrap(LocalDailyPlan.make(at: now, calendar: calendar, difficulty: band))
            XCTAssertEqual(plan.slots.count, 5)
            XCTAssertEqual(Set(plan.slots.map(\.family)).count, 5)
            XCTAssertEqual(Set(plan.slots.map(\.requestedSeed)).count, 5)
            XCTAssertTrue(plan.slots.allSatisfy { $0.difficulty == band })
            XCTAssertEqual(plan.slots.map(\.ordinal), Array(0..<5))
        }
        for band in [Difficulty.hard, .expert] {
            XCTAssertNil(LocalDailyPlan.make(at: now, calendar: calendar, difficulty: band))
        }
    }

    func testActualEngineCompletionRoundTripMixedAndStaleRejection() throws {
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let start = date("2026-12-30T00:00:00Z")
        // Choose a calendar day with a real magic-square selection. Not a
        // hardcoded puzzle seed: the daily plan derives every board itself.
        var selected: (Date, LocalDailyPlan)?
        for offset in 0..<30 {
            let candidate = start.addingTimeInterval(Double(offset * 86400))
            let plan = try XCTUnwrap(LocalDailyPlan.make(at: candidate, calendar: calendar, difficulty: .beginner))
            if plan.slots.contains(where: { $0.family == .magic }) {
                selected = (candidate, plan)
                break
            }
        }
        let (now, plan) = try XCTUnwrap(selected)
        let prepared = try XCTUnwrap(LocalDailyPrepared.prepare(plan))
        XCTAssertEqual(prepared.boards.count, 5)
        let board = try XCTUnwrap(prepared.boards.first(where: { $0.slot.family == .magic }))
        guard case .magic(let initial) = board.payload else { return XCTFail("Wrong board family") }
        let restored = try XCTUnwrap(MagicSquareSession.restore(initial))
        let solvedPayload = LocalDailyPayload.magic(.init(
            recipeVersion: initial.recipeVersion, difficulty: initial.difficulty,
            seed: initial.seed, entries: restored.puzzle.solution.map(Optional.some)))
        let solved = LocalDailyBoard(slot: board.slot, payload: solvedPayload)
        let mixed = LocalDailyBoard(slot: try XCTUnwrap(prepared.boards.first(where: { $0.slot != board.slot })).slot,
                                    payload: solvedPayload)
        let wrongSeed = LocalDailyBoard(slot: board.slot, payload: .magic(.init(
            recipeVersion: initial.recipeVersion, difficulty: initial.difficulty,
            seed: initial.seed &+ 1, entries: restored.puzzle.solution.map(Optional.some))))
        let wrongRecipe = LocalDailyBoard(slot: board.slot, payload: .magic(.init(
            recipeVersion: initial.recipeVersion + 1, difficulty: initial.difficulty,
            seed: initial.seed, entries: restored.puzzle.solution.map(Optional.some))))
        let wrongBand = LocalDailyBoard(slot: board.slot, payload: .magic(.init(
            recipeVersion: initial.recipeVersion, difficulty: .easy,
            seed: initial.seed, entries: restored.puzzle.solution.map(Optional.some))))
        var progress = LocalDailyProgress(prepared: prepared)
        XCTAssertEqual(progress.completedCount(at: now, calendar: calendar), 0)
        XCTAssertEqual(progress.record(board, at: now, calendar: calendar), .progress)
        XCTAssertEqual(progress.completedCount(at: now, calendar: calendar), 0)
        XCTAssertEqual(progress.record(mixed, at: now, calendar: calendar), .rejected)
        XCTAssertEqual(progress.record(wrongSeed, at: now, calendar: calendar), .rejected)
        XCTAssertEqual(progress.record(wrongRecipe, at: now, calendar: calendar), .rejected)
        XCTAssertEqual(progress.record(wrongBand, at: now, calendar: calendar), .rejected)
        let tomorrow = now.addingTimeInterval(86400)
        XCTAssertNil(progress.completedCount(at: tomorrow, calendar: calendar))
        XCTAssertEqual(progress.record(solved, at: tomorrow, calendar: calendar), .rejected)
        XCTAssertEqual(progress.record(solved, at: now, calendar: calendar), .completed)
        XCTAssertEqual(progress.record(solved, at: now, calendar: calendar), .unchanged)
        XCTAssertEqual(progress.record(board, at: now, calendar: calendar), .rejected)
        XCTAssertEqual(progress.completedCount(at: now, calendar: calendar), 1)
        let data = try JSONEncoder().encode(progress.snapshot)
        let decoded = try JSONDecoder().decode(LocalDailySnapshot.self, from: data)
        let roundTrip = try XCTUnwrap(LocalDailyProgress.restore(decoded, prepared: prepared, at: now, calendar: calendar))
        XCTAssertEqual(roundTrip.completedCount(at: now, calendar: calendar), 1)
        XCTAssertNil(LocalDailyProgress.restore(decoded, prepared: prepared, at: tomorrow, calendar: calendar))
        let utc = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Etc/UTC"))
        XCTAssertNil(LocalDailyProgress.restore(decoded, prepared: prepared, at: now, calendar: utc))
        let duplicated = LocalDailySnapshot(version: decoded.version, day: decoded.day,
                                           difficulty: decoded.difficulty, boards: [solved, solved])
        XCTAssertNil(LocalDailyProgress.restore(duplicated, prepared: prepared, at: now, calendar: calendar))
        let invalid = LocalDailySnapshot(version: decoded.version, day: decoded.day,
                                        difficulty: decoded.difficulty, boards: [mixed])
        XCTAssertNil(LocalDailyProgress.restore(invalid, prepared: prepared, at: now, calendar: calendar))
        XCTAssertEqual(roundTrip.storageKey, progress.storageKey)
        XCTAssertTrue(progress.storageKey.hasPrefix(LocalDailyProgress.namespace + "|"))
        XCTAssertNotEqual(progress.storageKey, SquareFamily.magic.saveKey)
    }
}
