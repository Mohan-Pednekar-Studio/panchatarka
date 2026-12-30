import Foundation
import PuzzleMechanics

/// A view token names one exact admitted day and committed revision. It is not
/// an authority to overwrite a more recent editor or another day.
struct LocalDailySessionToken: Equatable, Sendable {
    let admission: LocalDailyAdmission
    let revision: UInt64
}

/// All five actual typed boards, combining persisted player input with the
/// already admitted initial payload for unplayed slots. No solution, timer,
/// score, streak, paid state, or practice save is exposed.
struct LocalDailyReadySession: Equatable, Sendable {
    let token: LocalDailySessionToken
    let boards: [LocalDailyBoard]
    let completedCount: Int
}

/// App-side orchestration, not yet connected to UI. Own a caller-provided
/// app-private file backend and explicit clock. Generation is detached from
/// the UI, with at most today's two supported band preparations cached.
/// Every mutation reopens/replays durable data and uses atomic CAS.
actor LocalDailyCoordinator {
    enum Failure: Error, Equatable {
        case invalidZone
        case missingProfile
        case corruptProfile
        case unsupportedBand
        case generationUnavailable
        case dayRolledOver
        case notAdmitted
        case corruptRecord
        case invalidBoard
        case storageFailure
    }
    enum RecordResult: Equatable, Sendable {
        case saved(LocalDailyReadySession)
        case unchanged(LocalDailyReadySession)
        case conflict(LocalDailyReadySession)
    }

    private struct Preparation {
        let day: LocalDailyDay
        let work: Task<LocalDailyPrepared?, Never>
    }

    private let storage: any LocalDailyAtomicStore
    private let clock: @Sendable () -> Date
    private var preparations: [String: Preparation] = [:]

    init(parentDirectory: URL, clock: @escaping @Sendable () -> Date) throws {
        storage = try LocalDailyFileStore(parentDirectory: parentDirectory)
        self.clock = clock
    }

    /// Dependency injection for isolated failure/recovery tests; app callers
    /// should construct the store from their private sandbox parent above.
    init(storage: any LocalDailyAtomicStore, clock: @escaping @Sendable () -> Date) {
        self.storage = storage
        self.clock = clock
    }

    /// Resolve/pin once, prepare every slot, and commit the admission record
    /// before returning a ready session. A competing first-use editor is
    /// resolved by reading the authoritative winner, never repinning.
    func openDay(proposedZoneID: String, difficulty: Difficulty) async throws -> LocalDailyReadySession {
        let profile = try await authoritativeProfile(proposedZoneID: proposedZoneID)
        let prepared = try await prepare(profile: profile, difficulty: difficulty)
        let key = prepared.plan.storageKey
        let current = try await read(key: key, corrupt: .corruptRecord)
        let opened = try open(current, prepared: prepared, profile: profile)

        if current != nil {
            return try ready(opened, prepared: prepared, profile: profile)
        }

        try Task.checkCancellation()
        guard case .proposed(let write) = opened.proposedWrite(at: try currentDate(prepared, profile: profile)) else {
            throw Failure.storageFailure
        }
        // Reconcile even after an uncertain I/O outcome; nothing is ready
        // until the exact admitted bytes are read back and replayed.
        do { _ = try await storage.compareAndSwap(write) } catch { /* read back */ }
        guard let committed = try await read(key: key, corrupt: .corruptRecord) else {
            throw Failure.storageFailure
        }
        let reopened = try open(committed, prepared: prepared, profile: profile)
        return try ready(reopened, prepared: prepared, profile: profile)
    }

    /// A daily candidate comes from an actual typed board/session adapter.
    /// Stale-editor input never merges arbitrary moves. An exact already-saved
    /// payload is idempotent, including a duplicate solved completion.
    func record(_ board: LocalDailyBoard, from token: LocalDailySessionToken) async throws -> RecordResult {
        // A record operation cannot create/repin a profile or admit a day.
        let profile = try await authoritativeProfile(proposedZoneID: nil)
        guard profile.calendar?.day(at: clock()) == token.admission.day else { throw Failure.dayRolledOver }
        let prepared = try await prepare(profile: profile, difficulty: token.admission.difficulty)
        guard prepared.admission == token.admission,
              prepared.boards.contains(where: { $0.slot == board.slot }) else { throw Failure.invalidBoard }

        let key = prepared.plan.storageKey
        guard let bytes = try await read(key: key, corrupt: .corruptRecord) else { throw Failure.notAdmitted }
        var opened = try open(bytes, prepared: prepared, profile: profile)

        if opened.revision != token.revision {
            let current = try ready(opened, prepared: prepared, profile: profile)
            return contains(board, in: opened) ? .unchanged(current) : .conflict(current)
        }

        switch opened.record(board, at: try currentDate(prepared, profile: profile)) {
        case .rejected: throw Failure.invalidBoard
        case .unchanged: return .unchanged(try ready(opened, prepared: prepared, profile: profile))
        case .progress, .completed: break
        }

        try Task.checkCancellation()
        guard case .proposed(let write) = opened.proposedWrite(at: try currentDate(prepared, profile: profile)) else { throw Failure.storageFailure }

        var commitError = false
        var committed = false
        do { committed = try await storage.compareAndSwap(write) }
        catch { commitError = true }

        // Reopen authoritative state on every outcome. If the store threw
        // after actually committing, an exact persisted payload is the proof;
        // a failure before commit never fabricates completion. A new day
        // cannot receive an old day's write or success response.
        guard let fresh = try await read(key: key, corrupt: .corruptRecord) else { throw Failure.storageFailure }
        let reopened = try open(fresh, prepared: prepared, profile: profile)
        let current = try ready(reopened, prepared: prepared, profile: profile)
        if contains(board, in: reopened) {
            return committed ? .saved(current) : .unchanged(current)
        }
        if commitError { throw Failure.storageFailure }
        return .conflict(current)
    }

    private func contains(_ board: LocalDailyBoard, in opened: LocalDailyOpened) -> Bool {
        opened.progress.snapshot.boards.contains(board)
    }

    private func authoritativeProfile(proposedZoneID: String?) async throws -> LocalDailyPinnedProfile {
        let key = LocalDailyPersistence.profileKey
        let existing = try await read(key: key, corrupt: .corruptProfile)
        if existing == nil && proposedZoneID == nil { throw Failure.missingProfile }
        switch LocalDailyPersistence.resolveProfile(existing, proposedZoneID: proposedZoneID ?? "") {
        case .existing(let profile): return profile
        case .corrupt: throw Failure.corruptProfile
        case .invalidZone: throw Failure.invalidZone
        case .proposed(_, let write):
            try Task.checkCancellation()
            do { _ = try await storage.compareAndSwap(write) } catch { /* read back */ }
            guard let saved = try await read(key: key, corrupt: .corruptProfile) else { throw Failure.storageFailure }
            guard case .existing(let authoritative) =
                    LocalDailyPersistence.resolveProfile(saved, proposedZoneID: "") else { throw Failure.corruptProfile }
            return authoritative
        }
    }

    private func prepare(profile: LocalDailyPinnedProfile, difficulty: Difficulty) async throws -> LocalDailyPrepared {
        guard let calendar = profile.calendar else { throw Failure.corruptProfile }
        guard let plan = LocalDailyPlan.make(at: clock(), calendar: calendar, difficulty: difficulty) else {
            throw Failure.unsupportedBand
        }
        // Drop other civil days without canceling any caller currently awaiting
        // its immutable task. The returning caller independently checks day.
        preparations = preparations.filter { $0.value.day == plan.day }
        let task: Task<LocalDailyPrepared?, Never>
        if let cached = preparations[plan.storageKey] {
            task = cached.work
        } else {
            task = Task.detached(priority: .userInitiated) { LocalDailyPrepared.prepare(plan) }
            preparations[plan.storageKey] = .init(day: plan.day, work: task)
        }
        guard let prepared = await task.value else {
            // A real generation miss leaves the slate unavailable. No easier
            // board, different seed, smaller slate, or practice-mode fallback.
            if preparations[plan.storageKey]?.day == plan.day {
                preparations.removeValue(forKey: plan.storageKey)
            }
            throw Failure.generationUnavailable
        }
        try checkDay(prepared, profile: profile)
        return prepared
    }

    private func read(key: String, corrupt: Failure) async throws -> Data? {
        do { return try await storage.read(key: key) }
        catch let error as LocalDailyFileStore.Failure {
            switch error {
            case .corruptRecord, .unsafeFile, .recordTooLarge: throw corrupt
            default: throw Failure.storageFailure
            }
        } catch { throw Failure.storageFailure }
    }

    private func open(_ bytes: Data?, prepared: LocalDailyPrepared, profile: LocalDailyPinnedProfile) throws -> LocalDailyOpened {
        switch LocalDailyPersistence.open(bytes, prepared: prepared, profile: profile,
                                          at: try currentDate(prepared, profile: profile)) {
        case .opened(let opened): return opened
        case .corrupt: throw Failure.corruptRecord
        case .rejected: throw Failure.dayRolledOver
        }
    }

    private func ready(_ opened: LocalDailyOpened, prepared: LocalDailyPrepared,
                       profile: LocalDailyPinnedProfile) throws -> LocalDailyReadySession {
        let date = try currentDate(prepared, profile: profile)
        guard opened.revision > 0, let count = opened.completedCount(at: date) else { throw Failure.dayRolledOver }
        let stored = opened.progress.snapshot.boards
        let boards = prepared.boards.map { initial in stored.first(where: { $0.slot == initial.slot }) ?? initial }
        return .init(token: .init(admission: prepared.admission, revision: opened.revision),
                     boards: boards, completedCount: count)
    }

    private func checkDay(_ prepared: LocalDailyPrepared, profile: LocalDailyPinnedProfile) throws {
        _ = try currentDate(prepared, profile: profile)
    }

    private func currentDate(_ prepared: LocalDailyPrepared, profile: LocalDailyPinnedProfile) throws -> Date {
        let instant = clock()
        guard profile.calendar?.day(at: instant) == prepared.plan.day else { throw Failure.dayRolledOver }
        return instant
    }
}
