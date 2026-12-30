import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

private actor TestDailyStore: LocalDailyAtomicStore {
    private var values: [String: Data] = [:]
    func read(key: String) async throws -> Data? { values[key] }
    func compareAndSwap(_ write: LocalDailyWrite) async throws -> Bool {
        // One non-suspending actor transaction. Actual durable storage must
        // implement this same atomic contract.
        guard values[write.key] == write.expected else { return false }
        values[write.key] = write.replacement
        return true
    }
    func keys() -> Set<String> { Set(values.keys) }
}

final class LocalDailyPersistenceTests: XCTestCase {
    private let date = ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z")!

    private func makeProfile(_ zone: String = "Asia/Kolkata") throws -> (LocalDailyPinnedProfile, LocalDailyWrite) {
        guard case .proposed(let profile, let write) = LocalDailyPersistence.resolveProfile(nil, proposedZoneID: zone)
        else { throw NSError(domain: "Could not construct valid timezone", code: 1) }
        return (profile, write)
    }
    private func prepare(_ profile: LocalDailyPinnedProfile) throws -> LocalDailyPrepared {
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: try XCTUnwrap(profile.calendar), difficulty: .beginner))
        return try XCTUnwrap(LocalDailyPrepared.prepare(plan))
    }
    private func open(_ bytes: Data?, _ prepared: LocalDailyPrepared, _ profile: LocalDailyPinnedProfile) throws -> LocalDailyOpened {
        guard case .opened(let opened) = LocalDailyPersistence.open(bytes, prepared: prepared, profile: profile, at: date)
        else { throw NSError(domain: "Daily open failed", code: 2) }
        return opened
    }
    private func write(_ opened: LocalDailyOpened) throws -> LocalDailyWrite {
        guard case .proposed(let write) = opened.proposedWrite(at: date)
        else { throw NSError(domain: "Expected daily write", code: 3) }
        return write
    }

    func testImmutableProfileAndAtomicFirstUse() async throws {
        let store = TestDailyStore()
        let (initial, write) = try makeProfile()
        let (_, competing) = try makeProfile("Etc/UTC")
        XCTAssertEqual(write.key, LocalDailyPersistence.profileKey)
        XCTAssertEqual(write.replacementRevision, 1)
        XCTAssertNil(write.expected)
        let first = try await store.compareAndSwap(write)
        let rejected = try await store.compareAndSwap(competing)
        XCTAssertTrue(first)
        XCTAssertFalse(rejected)
        let data = try await store.read(key: write.key)
        guard case .existing(let restored) = LocalDailyPersistence.resolveProfile(data, proposedZoneID: "Etc/UTC")
        else { return XCTFail("Persisted profile not retained across travel") }
        XCTAssertEqual(restored, initial)
        XCTAssertEqual(restored.timeZoneID, "Asia/Kolkata")
        guard case .corrupt = LocalDailyPersistence.resolveProfile(Data([0xff]), proposedZoneID: "Etc/UTC")
        else { return XCTFail("Corrupt profile must not be replaced") }
        guard case .invalidZone = LocalDailyPersistence.resolveProfile(nil, proposedZoneID: "not-a-timezone")
        else { return XCTFail("Invalid zone must not be pinned") }
    }

    func testActualAdmissionAndRevisionCASRejectStaleEditor() async throws {
        let store = TestDailyStore()
        let (profile, pin) = try makeProfile()
        let didPin = try await store.compareAndSwap(pin)
        XCTAssertTrue(didPin)
        let prepared = try prepare(profile)
        let absent = try open(nil, prepared, profile)
        let initial = try write(absent)
        let decoded = try JSONDecoder().decode(LocalDailyStoredRecord.self, from: initial.replacement)
        XCTAssertEqual(decoded.admission, prepared.admission)
        XCTAssertEqual(decoded.admission.receipts.count, 5)
        XCTAssertEqual(decoded.admission.engineRevision, LocalDailyPlan.engineRevision)
        XCTAssertTrue(decoded.snapshot.boards.isEmpty)
        XCTAssertEqual(initial.expectedRevision, 0)
        XCTAssertEqual(initial.replacementRevision, 1)
        XCTAssertTrue(initial.key.hasPrefix(LocalDailyProgress.namespace + "|"))
        let didAdmit = try await store.compareAndSwap(initial)
        XCTAssertTrue(didAdmit)

        let current = try await store.read(key: initial.key)
        var editorA = try open(current, prepared, profile)
        var editorB = try open(current, prepared, profile)
        XCTAssertEqual(editorA.revision, 1)
        XCTAssertEqual(editorA.completedCount(at: date), 0)
        guard case .unchanged = editorA.proposedWrite(at: date) else { return XCTFail("No-op should not write") }
        // Use the actual selected engine board, not a fabricated solved flag
        // or hard-coded puzzle seed. Its solution is only used in this test.
        let magic = try XCTUnwrap(prepared.boards.first(where: { $0.slot.family == .magic }))
        guard case .magic(let original) = magic.payload,
              let actual = MagicSquareSession.restore(original) else { return XCTFail("Expected calibrated magic board") }
        let solved = LocalDailyBoard(slot: magic.slot, payload: .magic(.init(
            recipeVersion: original.recipeVersion, difficulty: original.difficulty,
            seed: original.seed, entries: actual.puzzle.solution.map(Optional.some))))
        let otherBoard = try XCTUnwrap(prepared.boards.first(where: { $0.slot != magic.slot }))
        XCTAssertEqual(editorA.record(solved, at: date), .completed)
        XCTAssertEqual(editorB.record(otherBoard, at: date), .progress)
        let a = try write(editorA), b = try write(editorB)
        XCTAssertEqual(a.expectedRevision, 1)
        XCTAssertEqual(a.replacementRevision, 2)
        XCTAssertEqual(a.expected, b.expected)
        let commitA = try await store.compareAndSwap(a)
        let staleB = try await store.compareAndSwap(b)
        XCTAssertTrue(commitA)
        XCTAssertFalse(staleB)

        let updated = try await store.read(key: initial.key)
        var refreshed = try open(updated, prepared, profile)
        XCTAssertEqual(refreshed.revision, 2)
        XCTAssertEqual(refreshed.progress.snapshot.boards.count, 1)
        XCTAssertEqual(refreshed.completedCount(at: date), 1)
        XCTAssertEqual(refreshed.record(solved, at: date), .unchanged)
        XCTAssertEqual(refreshed.record(otherBoard, at: date), .progress)
        let c = try write(refreshed)
        XCTAssertEqual(c.replacementRevision, 3)
        let committed = try await store.compareAndSwap(c)
        XCTAssertTrue(committed)
        let final = try open(try await store.read(key: initial.key), prepared, profile)
        XCTAssertEqual(final.revision, 3)
        XCTAssertEqual(final.progress.snapshot.boards.count, 2)
        XCTAssertEqual(final.completedCount(at: date), 1)
        let keys = await store.keys()
        XCTAssertEqual(keys, Set([LocalDailyPersistence.profileKey, initial.key]))
    }

    func testCorruptAdmissionStaleDateZoneBandAndRevisionOverflow() throws {
        let (profile, _) = try makeProfile()
        let prepared = try prepare(profile)
        let current = try open(nil, prepared, profile)
        let initial = try write(current)
        let decoded = try JSONDecoder().decode(LocalDailyStoredRecord.self, from: initial.replacement)
        let admission = decoded.admission
        let receipt = try XCTUnwrap(admission.receipts.first)
        let wrongSeed = LocalDailyPayload.Identity(family: receipt.accepted.family,
            recipe: receipt.accepted.recipe, difficulty: receipt.accepted.difficulty,
            seed: receipt.accepted.seed &+ 1)
        let tampered = LocalDailyAdmission.Receipt(slot: receipt.slot, accepted: wrongSeed)
        let badReceiptSets = [Array(admission.receipts.dropLast()), [tampered] + admission.receipts.dropFirst()]
        for receipts in badReceiptSets {
            let invalid = LocalDailyAdmission(version: admission.version, engineRevision: admission.engineRevision,
                day: admission.day, difficulty: admission.difficulty, receipts: receipts)
            let corrupted = LocalDailyStoredRecord(schemaVersion: 1, revision: 1, admission: invalid, snapshot: decoded.snapshot)
            let data = try JSONEncoder().encode(corrupted)
            guard case .corrupt = LocalDailyPersistence.open(data, prepared: prepared, profile: profile, at: date)
            else { return XCTFail("Tampered admission must reject atomically") }
        }
        guard case .corrupt = LocalDailyPersistence.open(Data([0xff]), prepared: prepared, profile: profile, at: date)
        else { return XCTFail("Unreadable record must not be treated as absent") }

        let tomorrow = date.addingTimeInterval(86400)
        guard case .rejected = current.proposedWrite(at: tomorrow),
              case .rejected = LocalDailyPersistence.open(initial.replacement, prepared: prepared, profile: profile, at: tomorrow)
        else { return XCTFail("Stale day write/open accepted") }
        let (otherZone, _) = try makeProfile("Etc/UTC")
        guard case .rejected = LocalDailyPersistence.open(initial.replacement, prepared: prepared, profile: otherZone, at: date)
        else { return XCTFail("Mismatched pinned zone accepted") }

        let calendar = try XCTUnwrap(profile.calendar)
        let next = try XCTUnwrap(LocalDailyPlan.make(at: tomorrow, calendar: calendar, difficulty: .beginner))
        let easy = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: calendar, difficulty: .easy))
        let other = try XCTUnwrap(LocalDailyPlan.make(at: date, calendar: try XCTUnwrap(otherZone.calendar), difficulty: .beginner))
        XCTAssertEqual(Set([prepared.plan.storageKey, next.storageKey, easy.storageKey, other.storageKey]).count, 4)
        XCTAssertNotEqual(initial.key, SquareFamily.magic.saveKey)
        XCTAssertNotEqual(initial.key, HuntPracticeState.saveKey)

        let overflow = LocalDailyStoredRecord(schemaVersion: 1, revision: .max, admission: admission, snapshot: decoded.snapshot)
        var atLimit = try open(try JSONEncoder().encode(overflow), prepared, profile)
        XCTAssertEqual(atLimit.record(prepared.boards[0], at: date), .progress)
        guard case .rejected = atLimit.proposedWrite(at: date)
        else { return XCTFail("Revision overflow must not wrap") }
    }
}
