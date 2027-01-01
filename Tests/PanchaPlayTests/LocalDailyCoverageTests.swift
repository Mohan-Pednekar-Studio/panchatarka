import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class LocalDailyCoverageTests: XCTestCase {
    private struct Accepted: Equatable {
        let seed: UInt64
        let recipe: Int
        let difficulty: Difficulty
    }

    private func accepted(_ payload: LocalDailyPayload) -> Accepted {
        switch payload {
        case .magic(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .pandiagonal(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .hunt(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .loop(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .knight(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .relay(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        case .mill(let s): .init(seed: s.seed, recipe: s.recipeVersion, difficulty: s.difficulty)
        }
    }

    // Only used for diagnosis if an actual atomic slate fails. It follows the
    // exact source generation entry points, with no alternative seed or band.
    private func diagnose(_ slot: LocalDailySlot) -> String {
        let d = slot.difficulty, s = slot.requestedSeed
        let state: LocalDailyPayload? = switch slot.family {
        case .magic: MagicSquareSession.generate(difficulty: d, seed: s).map { .magic($0.snapshot) }
        case .pandiagonal: PandiagonalSession.generate(difficulty: d, seed: s).map { .pandiagonal($0.snapshot) }
        case .hunt: HuntPracticeState.generate(difficulty: d, seed: s).map { .hunt($0.snapshot) }
        case .loop: LoopPracticeState.generate(difficulty: d, seed: s).map { .loop($0.snapshot) }
        case .knight: KnightPracticeState.generate(difficulty: d, seed: s).map { .knight($0.snapshot) }
        case .relay: RelayPracticeState.generate(difficulty: d, seed: s).map { .relay($0.snapshot) }
        case .mill: MillPracticeState.generate(difficulty: d, seed: s).map { .mill($0.snapshot) }
        case .meru, .pretwa, .dashGuti, .terhuchu, .baghBandi, .vaiLungThlan, .chakravyuha: nil
        }
        guard let state else { return "\(slot.family.rawValue) requested=\(s) generation-miss" }
        let a = accepted(state)
        return "\(slot.family.rawValue) requested=\(s) generated=\(a.seed)/r\(a.recipe)/\(a.difficulty.rawValue)"
    }

    func testFourteenConsecutiveCivilDaysAllEligibleBands() throws {
        guard ProcessInfo.processInfo.environment["PANCHATARKA_FULL_DAILY_COVERAGE"] == "1" else {
            throw XCTSkip("Opt in with PANCHATARKA_FULL_DAILY_COVERAGE=1")
        }
        let timezone = "Asia/Kolkata"
        let pinned = try XCTUnwrap(LocalDailyCalendar(timeZoneID: timezone))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: timezone))
        let anchor = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z"))
        let eligibleBands: [Difficulty] = [.beginner, .easy, .medium]
        for band in eligibleBands {
            var families: Set<PracticeFamily> = []
            var acceptedDays = 0
            var acceptedBoards = 0
            var adjustedSeeds = 0
            for index in 0..<14 {
                let now = try XCTUnwrap(calendar.date(byAdding: .day, value: index, to: anchor))
                let first = try XCTUnwrap(LocalDailyPlan.make(at: now, calendar: pinned, difficulty: band))
                let day = first.day
                let label = "\(day.year)-\(day.month)-\(day.day) \(band.rawValue)"
                guard let prepared = LocalDailyPrepared.prepare(first) else {
                    let details = first.slots.map(diagnose).joined(separator: "; ")
                    XCTFail("Slated day failed atomically: \(label) — \(details)")
                    print("DAILY-MISS \(label) \(details)")
                    continue
                }
                let second = try XCTUnwrap(LocalDailyPlan.make(at: now, calendar: pinned, difficulty: band))
                let repeated = try XCTUnwrap(LocalDailyPrepared.prepare(second), "Regeneration unavailable: \(label)")
                XCTAssertEqual(prepared.boards, repeated.boards, "Non-deterministic accepted payload \(label)")
                XCTAssertEqual(prepared.boards.count, LocalDailyPlan.puzzleCount)
                XCTAssertEqual(Set(prepared.boards.map { $0.slot.family }).count, LocalDailyPlan.puzzleCount)
                var ledger = LocalDailyProgress(prepared: prepared)
                for board in prepared.boards {
                    let a = accepted(board.payload)
                    XCTAssertEqual(a.difficulty, band, "Actual band mismatch \(label)")
                    XCTAssertGreaterThan(a.recipe, 0)
                    XCTAssertEqual(ledger.record(board, at: now, calendar: pinned), .progress)
                    XCTAssertEqual(ledger.completedCount(at: now, calendar: pinned), 0)
                    families.insert(board.slot.family)
                    acceptedBoards += 1
                    if a.seed != board.slot.requestedSeed { adjustedSeeds += 1 }
                    print("DAILY-BOARD \(label) \(board.slot.family.rawValue) requested=\(board.slot.requestedSeed) accepted=\(a.seed) recipe=\(a.recipe) replay=ok")
                }
                let persisted = try JSONEncoder().encode(ledger.snapshot)
                let snapshot = try JSONDecoder().decode(LocalDailySnapshot.self, from: persisted)
                let restored = try XCTUnwrap(LocalDailyProgress.restore(snapshot, prepared: repeated, at: now, calendar: pinned))
                XCTAssertEqual(restored.snapshot, ledger.snapshot, "Replayed payload mismatch \(label)")
                XCTAssertEqual(restored.completedCount(at: now, calendar: pinned), 0)
                acceptedDays += 1
            }
            print("DAILY-SUMMARY \(band.rawValue) days=\(acceptedDays)/14 boards=\(acceptedBoards)/70 adjusted=\(adjustedSeeds) families=\(families.map(\.rawValue).sorted().joined(separator: ","))")
            XCTAssertEqual(acceptedDays, 14)
            XCTAssertEqual(acceptedBoards, 70)
            XCTAssertEqual(families, Set(LocalDailyPlan.familiesV1.filter { band != .medium || $0 != .loop }))
        }
    }
}
