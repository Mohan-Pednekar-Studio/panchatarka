import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class LocalDailyBoardAdapterTests: XCTestCase {
    private let start = ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z")!

    /// Actual replay-validated local ledger, without native UI or file writes.
    private func ready(_ prepared: LocalDailyPrepared, _ progress: LocalDailyProgress,
                       _ revision: UInt64, at date: Date, calendar: LocalDailyCalendar) throws -> LocalDailyReadySession {
        let count = try XCTUnwrap(progress.completedCount(at: date, calendar: calendar))
        let saved = progress.snapshot.boards
        let boards = prepared.boards.map { initial in saved.first(where: { $0.slot == initial.slot }) ?? initial }
        return .init(token: .init(admission: prepared.admission, revision: revision),
                     boards: boards, completedCount: count)
    }

    private func move(_ state: LocalDailyFamilyState) throws -> LocalDailyMove {
        switch state {
        case .magic(let x):
            let i = try XCTUnwrap(x.entries.indices.first(where: x.editable))
            return .squareEnter(index: i, value: x.puzzle.solution[i])
        case .pandiagonal(let x):
            let i = try XCTUnwrap(x.entries.indices.first(where: x.editable))
            return .squareEnter(index: i, value: x.puzzle.solution[i])
        case .hunt(let x):
            let m = try XCTUnwrap(x.session.legalMoves.first)
            return .hunt(from: try XCTUnwrap(m.from), to: m.to)
        case .loop(let x): return .loopCycle(edge: try XCTUnwrap(x.links.indices.first(where: x.editable)))
        case .knight(let x):
            let i = try XCTUnwrap(x.entries.indices.first(where: x.editable))
            return .knightEnter(index: i, value: x.puzzle.solution[i])
        case .relay(let x): return .relay(pit: try XCTUnwrap(x.session.legalPits.first))
        case .mill(let x): return .mill(point: try XCTUnwrap(x.session.legal.first))
        }
    }

    func testAllSevenActualCandidateMoveUndoRestoreAndTransitionRoutes() throws {
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        var seen: Set<PracticeFamily> = []
        for offset in 0..<14 {
            let date = start.addingTimeInterval(Double(offset * 86400))
            // Same-band Easy tactical boards require a setup move, so undo
            // really can be exercised before completion for all seven types.
            let plan = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: calendar, difficulty: .easy))
            if Set(plan.slots.map(\.family)).isSubset(of: seen) { continue }
            let prepared = try XCTUnwrap(LocalDailyPrepared.prepare(plan))
            var progress = LocalDailyProgress(prepared: prepared)
            var revision: UInt64 = 1
            var current = try ready(prepared, progress, revision, at: date, calendar: calendar)
            for slot in plan.slots where !seen.contains(slot.family) {
                let adapter = try XCTUnwrap(LocalDailyBoardAdapter.restore(current, slot: slot))
                XCTAssertFalse(adapter.isComplete)
                XCTAssertFalse(adapter.canUndo)
                XCTAssertNil(adapter.candidate(.undo))
                XCTAssertNil(adapter.candidate(.squareEnter(index: -1, value: 0)))
                if slot.family != .mill { XCTAssertNil(adapter.candidate(.mill(point: 0))) }
                let candidate = try XCTUnwrap(adapter.candidate(move(adapter.state)))
                XCTAssertEqual(candidate.baseToken, adapter.token)
                XCTAssertNotEqual(candidate.board, adapter.board)
                XCTAssertEqual(candidate.board.payload.identity, adapter.board.payload.identity)
                XCTAssertEqual(adapter.board, current.boards.first(where: { $0.slot == slot }))
                XCTAssertFalse(adapter.canUndo, "Candidate copy must not mutate committed undo history")

                XCTAssertEqual(progress.record(candidate.board, at: date, calendar: calendar), .progress)
                revision += 1
                current = try ready(prepared, progress, revision, at: date, calendar: calendar)
                guard case .kept(let committed, let transition) = adapter.reconcile(candidate, with: .saved(current))
                else { return XCTFail("Expected exact durable candidate adoption for \(slot.family)") }
                XCTAssertEqual(committed.board, candidate.board)
                XCTAssertEqual(committed.token.revision, revision)
                XCTAssertTrue(committed.canUndo)
                switch slot.family {
                case .hunt:
                    guard case .hunt? = transition else { return XCTFail("Actual hunt transition missing") }
                case .relay:
                    guard case .relay? = transition else { return XCTFail("Actual relay transition missing") }
                case .mill:
                    guard case .mill? = transition else { return XCTFail("Actual mill transition missing") }
                default: XCTAssertNil(transition)
                }

                let reopened = try XCTUnwrap(LocalDailyBoardAdapter.restore(current, slot: slot))
                XCTAssertEqual(reopened.board, committed.board)
                switch slot.family {
                case .hunt, .relay, .mill: XCTAssertTrue(reopened.canUndo, "Input history is replayable")
                default: XCTAssertFalse(reopened.canUndo, "Numeric/loop undo history is transient as in practice")
                }
                let undo = try XCTUnwrap(committed.candidate(.undo))
                XCTAssertEqual(undo.board, adapter.board, "Undo must use the actual engine's prior state")
                XCTAssertEqual(progress.record(undo.board, at: date, calendar: calendar), .progress)
                revision += 1
                current = try ready(prepared, progress, revision, at: date, calendar: calendar)
                guard case .kept(let restored, let undoTransition) = committed.reconcile(undo, with: .saved(current))
                else { return XCTFail("Expected committed undo adoption") }
                XCTAssertEqual(restored.board, adapter.board)
                XCTAssertFalse(restored.canUndo)
                XCTAssertNil(undoTransition)
                seen.insert(slot.family)
            }
            if seen == Set(LocalDailyPlan.familiesV1) { break }
        }
        XCTAssertEqual(seen, Set(LocalDailyPlan.familiesV1))
    }

    func testConflictAndMismatchedAdmissionCannotAdoptHistory() throws {
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: start, calendar: calendar, difficulty: .easy))
        let prepared = try XCTUnwrap(LocalDailyPrepared.prepare(plan))
        var progress = LocalDailyProgress(prepared: prepared)
        let initial = try ready(prepared, progress, 1, at: start, calendar: calendar)
        let slot = try XCTUnwrap(plan.slots.first(where: { $0.family == .magic }))
        let adapter = try XCTUnwrap(LocalDailyBoardAdapter.restore(initial, slot: slot))
        let candidate = try XCTUnwrap(adapter.candidate(move(adapter.state)))
        let different = try XCTUnwrap(plan.slots.first(where: { $0 != slot }))
        let other = try XCTUnwrap(LocalDailyBoardAdapter.restore(initial, slot: different))
        let otherMove = try XCTUnwrap(other.candidate(move(other.state)))
        XCTAssertEqual(progress.record(otherMove.board, at: start, calendar: calendar), .progress)
        let fresh = try ready(prepared, progress, 2, at: start, calendar: calendar)
        guard case .reloaded(let reloaded) = adapter.reconcile(candidate, with: .conflict(fresh))
        else { return XCTFail("Conflict must reload authoritative board") }
        XCTAssertEqual(reloaded.board, adapter.board)
        XCTAssertFalse(reloaded.canUndo)
        XCTAssertEqual(reloaded.token.revision, 2)

        let wrongRevisionCandidate = try XCTUnwrap(reloaded.candidate(move(reloaded.state)))
        guard case .unavailable = adapter.reconcile(wrongRevisionCandidate, with: .saved(fresh))
        else { return XCTFail("A candidate with a different base revision must not be adopted") }

        let receipt = try XCTUnwrap(initial.token.admission.receipts.first(where: { $0.slot == slot }))
        let wrongSeed = LocalDailyPayload.Identity(family: receipt.accepted.family, recipe: receipt.accepted.recipe,
            difficulty: receipt.accepted.difficulty, seed: receipt.accepted.seed &+ 1)
        let tampered = LocalDailyAdmission.Receipt(slot: slot, accepted: wrongSeed)
        let admission = initial.token.admission
        let invalid = LocalDailyAdmission(version: admission.version, engineRevision: admission.engineRevision,
            day: admission.day, difficulty: admission.difficulty,
            receipts: admission.receipts.map { $0.slot == slot ? tampered : $0 })
        let wrong = LocalDailyReadySession(token: .init(admission: invalid, revision: 1),
                                          boards: initial.boards, completedCount: 0)
        XCTAssertNil(LocalDailyBoardAdapter.restore(wrong, slot: slot))
        let mixed = LocalDailyReadySession(token: initial.token, boards: initial.boards.map {
            $0.slot == slot ? .init(slot: slot, payload: other.board.payload) : $0
        }, completedCount: 0)
        XCTAssertNil(LocalDailyBoardAdapter.restore(mixed, slot: slot))
    }

    func testActualCoordinatorCandidateCommitAndUndoSurviveReopen() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("pancha-board-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let date = start
        let coordinator = try LocalDailyCoordinator(parentDirectory: root, clock: { date })
        let initial = try await coordinator.openDay(proposedZoneID: "Asia/Kolkata", difficulty: .easy)
        let slot = try XCTUnwrap(initial.boards.first(where: { $0.slot.family == .magic })?.slot)
        let original = try XCTUnwrap(LocalDailyBoardAdapter.restore(initial, slot: slot))
        let move = try XCTUnwrap(original.candidate(move(original.state)))
        let result = try await coordinator.record(move.board, from: move.baseToken)
        guard case .kept(let committed, _) = original.reconcile(move, with: result)
        else { return XCTFail("Real durable candidate commit was not adopted") }
        XCTAssertTrue(committed.canUndo)
        let undo = try XCTUnwrap(committed.candidate(.undo))
        let undoResult = try await coordinator.record(undo.board, from: undo.baseToken)
        guard case .kept(let undone, _) = committed.reconcile(undo, with: undoResult)
        else { return XCTFail("Real durable undo not adopted") }
        XCTAssertEqual(undone.board, original.board)
        let restarted = try LocalDailyCoordinator(parentDirectory: root, clock: { date })
        let restored = try await restarted.openDay(proposedZoneID: "Etc/UTC", difficulty: .easy)
        let reopened = try XCTUnwrap(LocalDailyBoardAdapter.restore(restored, slot: slot))
        XCTAssertEqual(reopened.board, undone.board)
        XCTAssertEqual(reopened.token, undone.token)
        XCTAssertEqual(restored.completedCount, 0)
    }
}
