import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

private final class DailyTestClock: @unchecked Sendable {
    private let lock = NSLock()
    private var instant: Date
    init(_ instant: Date) { self.instant = instant }
    func get() -> Date { lock.lock(); defer { lock.unlock() }; return instant }
    func set(_ instant: Date) { lock.lock(); defer { lock.unlock() }; self.instant = instant }
}

private actor FaultDailyStore: LocalDailyAtomicStore {
    enum Fault: Error, Equatable { case before, after }
    let real: LocalDailyFileStore
    private var nextFault: Fault?
    private var advanceOnDayRead: (DailyTestClock, Date)?
    init(_ real: LocalDailyFileStore) { self.real = real }
    func failNext(_ fault: Fault) { nextFault = fault }
    func advanceOnNextDayRead(clock: DailyTestClock, date: Date) { advanceOnDayRead = (clock, date) }

    func read(key: String) async throws -> Data? {
        if key != LocalDailyPersistence.profileKey, let (clock, date) = advanceOnDayRead {
            advanceOnDayRead = nil
            clock.set(date)
        }
        return try await real.read(key: key)
    }
    func compareAndSwap(_ write: LocalDailyWrite) async throws -> Bool {
        let fault = nextFault
        nextFault = nil
        if fault == .before { throw Fault.before }
        let result = try await real.compareAndSwap(write)
        if fault == .after { throw Fault.after }
        return result
    }
}

final class LocalDailyCoordinatorTests: XCTestCase {
    private let start = ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z")!

    private func parent() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pancha-coordinator-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }
    private func expect(_ failure: LocalDailyCoordinator.Failure, _ operation: () async throws -> Void) async {
        do { try await operation(); XCTFail("Expected \(failure)") }
        catch let error as LocalDailyCoordinator.Failure { XCTAssertEqual(error, failure) }
        catch { XCTFail("Unexpected error: \(error)") }
    }

    /// These are real engine moves, not a hidden completion bit or invented
    /// board. The test chooses a legal move from each typed admitted state.
    private func move(_ board: LocalDailyBoard) throws -> LocalDailyBoard {
        let payload: LocalDailyPayload
        switch board.payload {
        case .magic(let snapshot):
            var game = try XCTUnwrap(MagicSquareSession.restore(snapshot))
            let i = try XCTUnwrap(game.entries.indices.first(where: game.editable))
            XCTAssertTrue(game.enter(game.puzzle.solution[i], at: i))
            payload = .magic(game.snapshot)
        case .pandiagonal(let snapshot):
            var game = try XCTUnwrap(PandiagonalSession.restore(snapshot))
            let i = try XCTUnwrap(game.entries.indices.first(where: game.editable))
            XCTAssertTrue(game.enter(game.puzzle.solution[i], at: i))
            payload = .pandiagonal(game.snapshot)
        case .hunt(let snapshot):
            var game = try XCTUnwrap(HuntPracticeState.restore(snapshot))
            let input = try XCTUnwrap(game.session.legalMoves.first)
            XCTAssertNotNil(game.play(from: try XCTUnwrap(input.from), to: input.to))
            payload = .hunt(game.snapshot)
        case .loop(let snapshot):
            var game = try XCTUnwrap(LoopPracticeState.restore(snapshot))
            let i = try XCTUnwrap(game.links.indices.first(where: game.editable))
            XCTAssertTrue(game.cycle(at: i))
            payload = .loop(game.snapshot)
        case .knight(let snapshot):
            var game = try XCTUnwrap(KnightPracticeState.restore(snapshot))
            let i = try XCTUnwrap(game.entries.indices.first(where: game.editable))
            XCTAssertTrue(game.enter(game.puzzle.solution[i], at: i))
            payload = .knight(game.snapshot)
        case .relay(let snapshot):
            var game = try XCTUnwrap(RelayPracticeState.restore(snapshot))
            XCTAssertNotNil(game.play(pit: try XCTUnwrap(game.session.legalPits.first)))
            payload = .relay(game.snapshot)
        case .mill(let snapshot):
            var game = try XCTUnwrap(MillPracticeState.restore(snapshot))
            XCTAssertNotNil(game.play(point: try XCTUnwrap(game.session.legal.first)))
            payload = .mill(game.snapshot)
        }
        XCTAssertNotEqual(board.payload, payload)
        return .init(slot: board.slot, payload: payload)
    }

    private func solveMagic(_ session: LocalDailyReadySession) throws -> LocalDailyBoard {
        let board = try XCTUnwrap(session.boards.first { $0.slot.family == .magic })
        guard case .magic(let initial) = board.payload,
              let actual = MagicSquareSession.restore(initial) else {
            throw NSError(domain: "Expected generated magic board", code: 1)
        }
        return .init(slot: board.slot, payload: .magic(.init(recipeVersion: initial.recipeVersion,
            difficulty: initial.difficulty, seed: initial.seed, entries: actual.puzzle.solution.map(Optional.some))))
    }

    func testActualSevenFamilyRoutesAndReopenAcrossPinnedCivilDays() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let sentinel = root.appendingPathComponent(SquareFamily.magic.saveKey)
        let contents = Data("practice untouched".utf8)
        try contents.write(to: sentinel)
        let clock = DailyTestClock(start)
        let coordinator = try LocalDailyCoordinator(parentDirectory: root, clock: { clock.get() })
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        var represented: Set<PracticeFamily> = []
        for offset in 0..<14 {
            let date = start.addingTimeInterval(Double(offset * 86400))
            let plan = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: calendar, difficulty: .beginner))
            if Set(plan.slots.map(\.family)).isSubset(of: represented) { continue }
            clock.set(date)
            // First use pins India; subsequent proposed device timezone is
            // deliberately ignored (simulated travel).
            var session = try await coordinator.openDay(proposedZoneID: offset == 0 ? "Asia/Kolkata" : "Etc/UTC",
                                                        difficulty: .beginner)
            XCTAssertEqual(session.boards.count, 5)
            XCTAssertEqual(session.token.admission.day.timeZoneID, "Asia/Kolkata")
            XCTAssertEqual(session.completedCount, 0)
            for board in session.boards {
                if represented.contains(board.slot.family) { continue }
                let changed = try move(board)
                let before = session.token.revision
                guard case .saved(let next) = try await coordinator.record(changed, from: session.token) else {
                    return XCTFail("Actual typed board move was not saved")
                }
                XCTAssertEqual(next.token.revision, before + 1)
                XCTAssertTrue(next.boards.contains(changed))
                session = next
                represented.insert(board.slot.family)
            }
            let restarted = try LocalDailyCoordinator(parentDirectory: root, clock: { clock.get() })
            let restored = try await restarted.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
            XCTAssertEqual(restored, session)
            if represented == Set(LocalDailyPlan.familiesV1) { break }
        }
        XCTAssertEqual(represented, Set(LocalDailyPlan.familiesV1))
        XCTAssertEqual(try Data(contentsOf: sentinel), contents)
    }

    func testDuplicateStaleEditorAndDayRollover() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = DailyTestClock(start)
        let coordinator = try LocalDailyCoordinator(parentDirectory: root, clock: { clock.get() })
        let initial = try await coordinator.openDay(proposedZoneID: "Asia/Kolkata", difficulty: .beginner)
        let solved = try solveMagic(initial)
        guard case .saved(let saved) = try await coordinator.record(solved, from: initial.token)
        else { return XCTFail("Solved board not durably saved") }
        XCTAssertEqual(saved.completedCount, 1)
        guard case .unchanged(let duplicate) = try await coordinator.record(solved, from: initial.token)
        else { return XCTFail("Duplicate stale-token completion not idempotent") }
        XCTAssertEqual(duplicate, saved)
        let other = try XCTUnwrap(initial.boards.first(where: { $0.slot != solved.slot }))
        let changed = try move(other)
        let mixed = LocalDailyBoard(slot: solved.slot, payload: changed.payload)
        await expect(.invalidBoard) { _ = try await coordinator.record(mixed, from: saved.token) }
        guard case .conflict(let concurrent) = try await coordinator.record(changed, from: initial.token)
        else { return XCTFail("Stale editor should conflict") }
        XCTAssertEqual(concurrent, saved)
        clock.set(start.addingTimeInterval(86400))
        await expect(.dayRolledOver) { _ = try await coordinator.record(changed, from: saved.token) }
        let next = try await coordinator.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
        XCTAssertNotEqual(next.token.admission.day, saved.token.admission.day)
        XCTAssertEqual(next.completedCount, 0)
        XCTAssertEqual(next.token.admission.day.timeZoneID, "Asia/Kolkata")
        // Old durable record remains exactly as before, read through the
        // explicit historical instant for test inspection only.
        let real = try LocalDailyFileStore(parentDirectory: root)
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: start, calendar: try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata")), difficulty: .beginner))
        let bytes = try await real.read(key: plan.storageKey)
        let record = try JSONDecoder().decode(LocalDailyStoredRecord.self, from: try XCTUnwrap(bytes))
        XCTAssertEqual(record.revision, saved.token.revision)
    }

    func testFailedBeforeWriteAndUncertainAfterWriteReconcileActualBytes() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = DailyTestClock(start)
        let real = try LocalDailyFileStore(parentDirectory: root)
        let fault = FaultDailyStore(real)
        let coordinator = LocalDailyCoordinator(storage: fault, clock: { clock.get() })
        guard case .proposed(_, let pin) = LocalDailyPersistence.resolveProfile(nil, proposedZoneID: "Asia/Kolkata")
        else { return XCTFail("Expected first use profile proposal") }
        let pinned = try await real.compareAndSwap(pin)
        XCTAssertTrue(pinned)
        await fault.failNext(.before)
        await expect(.storageFailure) {
            _ = try await coordinator.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
        }
        let initial = try await coordinator.openDay(proposedZoneID: "Asia/Kolkata", difficulty: .beginner)
        XCTAssertEqual(initial.token.revision, 1)
        let solved = try solveMagic(initial)
        await fault.failNext(.before)
        await expect(.storageFailure) { _ = try await coordinator.record(solved, from: initial.token) }
        let unchanged = try await coordinator.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
        XCTAssertEqual(unchanged, initial)
        await fault.failNext(.after)
        guard case .unchanged(let recovered) = try await coordinator.record(solved, from: initial.token)
        else { return XCTFail("Uncertain commit should reconcile actual persisted bytes") }
        XCTAssertEqual(recovered.completedCount, 1)
        XCTAssertEqual(recovered.token.revision, initial.token.revision + 1)
        guard case .unchanged(let duplicate) = try await coordinator.record(solved, from: initial.token)
        else { return XCTFail("Duplicate should not earn a second completion") }
        XCTAssertEqual(recovered, duplicate)
    }

    func testConcurrentFirstProfileCASUsesAuthoritativeWinner() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = DailyTestClock(start)
        let a = try LocalDailyCoordinator(parentDirectory: root, clock: { clock.get() })
        let b = try LocalDailyCoordinator(parentDirectory: root, clock: { clock.get() })
        async let first = a.openDay(proposedZoneID: "Asia/Kolkata", difficulty: .beginner)
        async let second = b.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
        let (one, two) = try await (first, second)
        XCTAssertEqual(one, two)
        XCTAssertTrue(["Asia/Kolkata", "Etc/UTC"].contains(one.token.admission.day.timeZoneID))
        XCTAssertEqual(one.token.revision, 1)
    }

    func testRolloverDuringOpenDoesNotAdmitOldDayAndFirstZoneCAS() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let clock = DailyTestClock(start)
        let real = try LocalDailyFileStore(parentDirectory: root)
        let fault = FaultDailyStore(real)
        let coordinator = LocalDailyCoordinator(storage: fault, clock: { clock.get() })
        await fault.advanceOnNextDayRead(clock: clock, date: start.addingTimeInterval(86400))
        await expect(.dayRolledOver) {
            _ = try await coordinator.openDay(proposedZoneID: "Asia/Kolkata", difficulty: .beginner)
        }
        let calendar = try XCTUnwrap(LocalDailyCalendar(timeZoneID: "Asia/Kolkata"))
        let oldPlan = try XCTUnwrap(LocalDailyPlan.make(at: start, calendar: calendar, difficulty: .beginner))
        let absent = try await real.read(key: oldPlan.storageKey)
        XCTAssertNil(absent)
        async let first = coordinator.openDay(proposedZoneID: "Etc/UTC", difficulty: .beginner)
        async let second = coordinator.openDay(proposedZoneID: "America/New_York", difficulty: .beginner)
        let (a, b) = try await (first, second)
        XCTAssertEqual(a, b)
        XCTAssertEqual(a.token.admission.day.timeZoneID, "Asia/Kolkata")
        XCTAssertEqual(a.token.revision, 1)
        await expect(.unsupportedBand) {
            _ = try await coordinator.openDay(proposedZoneID: "Etc/UTC", difficulty: .hard)
        }
    }
}
