import Foundation
import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class LocalDailyFileStoreTests: XCTestCase {
    private let now = ISO8601DateFormatter().date(from: "2026-12-30T06:00:00Z")!

    private func parent() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("pancha-daily-test-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }
    private func pin() throws -> (LocalDailyPinnedProfile, LocalDailyWrite) {
        guard case .proposed(let profile, let write) = LocalDailyPersistence.resolveProfile(nil, proposedZoneID: "Asia/Kolkata")
        else { throw NSError(domain: "Pin fixture invalid", code: 1) }
        return (profile, write)
    }
    private func prepare(_ profile: LocalDailyPinnedProfile) throws -> LocalDailyPrepared {
        let plan = try XCTUnwrap(LocalDailyPlan.make(at: now, calendar: try XCTUnwrap(profile.calendar), difficulty: .beginner))
        return try XCTUnwrap(LocalDailyPrepared.prepare(plan))
    }
    private func open(_ data: Data?, _ prepared: LocalDailyPrepared, _ profile: LocalDailyPinnedProfile) throws -> LocalDailyOpened {
        guard case .opened(let editor) = LocalDailyPersistence.open(data, prepared: prepared, profile: profile, at: now)
        else { throw NSError(domain: "Daily open fixture failed", code: 2) }
        return editor
    }
    private func command(_ editor: LocalDailyOpened) throws -> LocalDailyWrite {
        guard case .proposed(let write) = editor.proposedWrite(at: now)
        else { throw NSError(domain: "Daily write fixture failed", code: 3) }
        return write
    }
    private func expect(_ failure: LocalDailyFileStore.Failure, _ operation: () async throws -> Void) async {
        do { try await operation(); XCTFail("Expected \(failure)") }
        catch let error as LocalDailyFileStore.Failure { XCTAssertEqual(error, failure) }
        catch { XCTFail("Unexpected error: \(error)") }
    }
    private func actualFile(_ key: String, in directory: URL) throws -> URL {
        for entry in try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            guard let bytes = try? Data(contentsOf: entry),
                  let fields = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any],
                  fields["key"] as? String == key else { continue }
            return entry
        }
        throw NSError(domain: "Record file not found", code: 4)
    }

    func testRestartAndInterruptedStagePreserveAdmittedAndSolvedProgress() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let practice = root.appendingPathComponent(SquareFamily.magic.saveKey)
        let practiceBytes = Data("do not touch practice".utf8)
        try practiceBytes.write(to: practice)
        let store = try LocalDailyFileStore(parentDirectory: root)
        let (profile, profileWrite) = try pin()
        let missing = try await store.read(key: profileWrite.key)
        XCTAssertNil(missing)
        let pinned = try await store.compareAndSwap(profileWrite)
        XCTAssertTrue(pinned)
        let prepared = try prepare(profile)
        let admission = try command(open(nil, prepared, profile))
        let absent = try await store.read(key: admission.key)
        XCTAssertNil(absent)
        let admitted = try await store.compareAndSwap(admission)
        XCTAssertTrue(admitted)

        // Simulated interruption before rename: partial staging bytes exist
        // but the previously atomically committed record is retained.
        let directory = root.appendingPathComponent(LocalDailyFileStore.directoryName)
        let orphan = directory.appendingPathComponent(".pending-interrupted.tmp")
        let partial = Data("{partial".utf8)
        try partial.write(to: orphan)
        let restarted = try LocalDailyFileStore(parentDirectory: root)
        let pinnedBytes = try await restarted.read(key: profileWrite.key)
        XCTAssertEqual(pinnedBytes, profileWrite.replacement)
        guard case .existing(let restoredProfile) = LocalDailyPersistence.resolveProfile(pinnedBytes, proposedZoneID: "Etc/UTC")
        else { return XCTFail("Profile not retained on restart") }
        XCTAssertEqual(restoredProfile, profile)
        let current = try await restarted.read(key: admission.key)
        XCTAssertEqual(current, admission.replacement)
        var editor = try open(current, prepared, restoredProfile)

        let board = try XCTUnwrap(prepared.boards.first(where: { $0.slot.family == .magic }))
        guard case .magic(let initial) = board.payload,
              let actual = MagicSquareSession.restore(initial) else { return XCTFail("Expected real generated board") }
        let solved = LocalDailyBoard(slot: board.slot, payload: .magic(.init(
            recipeVersion: initial.recipeVersion, difficulty: initial.difficulty, seed: initial.seed,
            entries: actual.puzzle.solution.map(Optional.some))))
        XCTAssertEqual(editor.record(solved, at: now), .completed)
        let write = try command(editor)
        let committed = try await restarted.compareAndSwap(write)
        XCTAssertTrue(committed)
        let secondRestart = try LocalDailyFileStore(parentDirectory: root)
        let saved = try await secondRestart.read(key: admission.key)
        XCTAssertEqual(saved, write.replacement)
        let final = try open(saved, prepared, profile)
        XCTAssertEqual(final.revision, 2)
        XCTAssertEqual(final.completedCount(at: now), 1)
        XCTAssertEqual(try Data(contentsOf: practice), practiceBytes)
        XCTAssertEqual(try Data(contentsOf: orphan), partial)
    }

    func testTwoEditorRaceAcrossInstancesRejectsStaleBytes() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let a = try LocalDailyFileStore(parentDirectory: root)
        let b = try LocalDailyFileStore(parentDirectory: root)
        let (profile, pin) = try pin()
        let pinned = try await a.compareAndSwap(pin)
        XCTAssertTrue(pinned)
        let prepared = try prepare(profile)
        let admission = try command(open(nil, prepared, profile))
        let admitted = try await a.compareAndSwap(admission)
        XCTAssertTrue(admitted)
        var editorA = try open(try await a.read(key: admission.key), prepared, profile)
        var editorB = try open(try await b.read(key: admission.key), prepared, profile)
        XCTAssertEqual(editorA.record(prepared.boards[0], at: now), .progress)
        XCTAssertEqual(editorB.record(prepared.boards[1], at: now), .progress)
        let writeA = try command(editorA), writeB = try command(editorB)
        async let resultA = a.compareAndSwap(writeA)
        async let resultB = b.compareAndSwap(writeB)
        let (first, second) = try await (resultA, resultB)
        XCTAssertNotEqual(first, second, "Exactly one process-local CAS may commit")
        let winning = first ? writeA : writeB, stale = first ? writeB : writeA
        let retried = try await b.compareAndSwap(stale)
        XCTAssertFalse(retried)
        let fresh = try await b.read(key: admission.key)
        XCTAssertEqual(fresh, winning.replacement)
        var recovered = try open(fresh, prepared, profile)
        XCTAssertEqual(recovered.revision, 2)
        XCTAssertEqual(recovered.progress.snapshot.boards.count, 1)
        XCTAssertEqual(recovered.record(prepared.boards[first ? 1 : 0], at: now), .progress)
        let merged = try await b.compareAndSwap(command(recovered))
        XCTAssertTrue(merged)
        let final = try open(try await a.read(key: admission.key), prepared, profile)
        XCTAssertEqual(final.revision, 3)
        XCTAssertEqual(final.progress.snapshot.boards.count, 2)
    }

    func testKeyBindingCorruptMissingAndSymlinkProtection() async throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let sentinel = root.appendingPathComponent(HuntPracticeState.saveKey)
        let sentinelBytes = Data("practice sentinel".utf8)
        try sentinelBytes.write(to: sentinel)
        let store = try LocalDailyFileStore(parentDirectory: root)
        for key in [HuntPracticeState.saveKey, "../../" + HuntPracticeState.saveKey,
                    "panchatarka.daily.local.v1|2026-12-30|../../etc|beginner",
                    "panchatarka.daily.local.v1|2026-2-31|Etc/UTC|beginner",
                    "panchatarka.daily.local.v1|2026-12-30|Etc/UTC|expert"] {
            await expect(.invalidKey) { _ = try await store.read(key: key) }
        }
        let (profile, pin) = try pin()
        let pinned = try await store.compareAndSwap(pin)
        XCTAssertTrue(pinned)
        let prepared = try prepare(profile)
        let admission = try command(open(nil, prepared, profile))
        let absent = try await store.read(key: admission.key)
        XCTAssertNil(absent)
        let admitted = try await store.compareAndSwap(admission)
        XCTAssertTrue(admitted)
        let directory = root.appendingPathComponent(LocalDailyFileStore.directoryName)
        let profileURL = try actualFile(pin.key, in: directory)
        let dayURL = try actualFile(admission.key, in: directory)
        let good = try Data(contentsOf: dayURL), wrongKey = try Data(contentsOf: profileURL)
        try wrongKey.write(to: dayURL)
        await expect(.corruptRecord) { _ = try await store.read(key: admission.key) }
        await expect(.corruptRecord) { _ = try await store.compareAndSwap(admission) }
        XCTAssertEqual(try Data(contentsOf: dayURL), wrongKey)
        var wrongChecksum = try XCTUnwrap(JSONSerialization.jsonObject(with: good) as? [String: Any])
        wrongChecksum["checksum"] = "invalid"
        try JSONSerialization.data(withJSONObject: wrongChecksum).write(to: dayURL)
        await expect(.corruptRecord) { _ = try await store.read(key: admission.key) }

        try FileManager.default.removeItem(at: dayURL)
        try FileManager.default.createSymbolicLink(at: dayURL, withDestinationURL: sentinel)
        await expect(.unsafeFile) { _ = try await store.read(key: admission.key) }
        await expect(.unsafeFile) { _ = try await store.compareAndSwap(admission) }
        XCTAssertEqual(try Data(contentsOf: sentinel), sentinelBytes)
        try FileManager.default.removeItem(at: dayURL)
        try FileManager.default.createSymbolicLink(at: dayURL, withDestinationURL: root.appendingPathComponent("missing"))
        await expect(.unsafeFile) { _ = try await store.read(key: admission.key) }
        try FileManager.default.removeItem(at: dayURL)
        let missing = try await store.read(key: admission.key)
        XCTAssertNil(missing)
    }

    func testRejectSymlinkedDedicatedDirectory() throws {
        let root = try parent()
        defer { try? FileManager.default.removeItem(at: root) }
        let destination = root.appendingPathComponent("unrelated")
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: false)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent(LocalDailyFileStore.directoryName),
                                                   withDestinationURL: destination)
        XCTAssertThrowsError(try LocalDailyFileStore(parentDirectory: root)) { error in
            XCTAssertEqual(error as? LocalDailyFileStore.Failure, .unsafeDirectory)
        }
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: destination.path).isEmpty)
    }
}
