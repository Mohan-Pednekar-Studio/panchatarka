import Foundation

/// A durable backend must compare and replace within one atomic transaction,
/// never a split read and unconditional write. No backend is connected here.
protocol LocalDailyAtomicStore: Sendable {
    func read(key: String) async throws -> Data?
    func compareAndSwap(_ write: LocalDailyWrite) async throws -> Bool
}

/// Byte comparison and monotonically increasing revision prevent stale
/// editors and legitimate ABA. Only this adapter can issue a command.
struct LocalDailyWrite: Equatable, Sendable {
    let key: String
    let expected: Data?
    let expectedRevision: UInt64
    let replacement: Data
    let replacementRevision: UInt64

    fileprivate init(key: String, expected: Data?, expectedRevision: UInt64,
                     replacement: Data, replacementRevision: UInt64) {
        self.key = key
        self.expected = expected
        self.expectedRevision = expectedRevision
        self.replacement = replacement
        self.replacementRevision = replacementRevision
    }
}

struct LocalDailyPinnedProfile: Codable, Equatable, Sendable {
    let version: Int
    let revision: UInt64
    let timeZoneID: String

    fileprivate init(timeZoneID: String) {
        version = 1
        revision = 1
        self.timeZoneID = timeZoneID
    }

    var calendar: LocalDailyCalendar? {
        guard version == 1, revision == 1 else { return nil }
        return LocalDailyCalendar(timeZoneID: timeZoneID)
    }
}

struct LocalDailyStoredRecord: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let revision: UInt64
    let admission: LocalDailyAdmission
    let snapshot: LocalDailySnapshot
}

enum LocalDailyPersistence {
    static let profileKey = "panchatarka.daily.profile.v1"

    enum PinResult: Sendable {
        case existing(LocalDailyPinnedProfile)
        case proposed(LocalDailyPinnedProfile, LocalDailyWrite)
        case corrupt
        case invalidZone
    }
    enum OpenResult: Sendable {
        case opened(LocalDailyOpened)
        case corrupt
        case rejected
    }

    /// Existing valid profile is authoritative; device-zone changes are
    /// ignored. Corrupt data is never interpreted as absence.
    static func resolveProfile(_ existing: Data?, proposedZoneID: String) -> PinResult {
        if let existing {
            guard let profile = try? JSONDecoder().decode(LocalDailyPinnedProfile.self, from: existing),
                  profile.calendar != nil else { return .corrupt }
            return .existing(profile)
        }
        guard LocalDailyCalendar(timeZoneID: proposedZoneID) != nil else { return .invalidZone }
        let profile = LocalDailyPinnedProfile(timeZoneID: proposedZoneID)
        guard let bytes = encode(profile) else { return .corrupt }
        return .proposed(profile, .init(key: profileKey, expected: nil, expectedRevision: 0,
                                       replacement: bytes, replacementRevision: 1))
    }

    /// Caller supplies bytes read from prepared.plan.storageKey and the
    /// authoritative profile after first-use CAS or validated profile restore.
    static func open(_ existing: Data?, prepared: LocalDailyPrepared,
                     profile: LocalDailyPinnedProfile, at date: Date) -> OpenResult {
        guard let calendar = profile.calendar,
              calendar.day(at: date) == prepared.plan.day else { return .rejected }
        if let existing {
            guard let stored = try? JSONDecoder().decode(LocalDailyStoredRecord.self, from: existing),
                  stored.schemaVersion == 1, stored.revision > 0,
                  stored.admission.matches(prepared.admission),
                  let progress = LocalDailyProgress.restore(stored.snapshot, prepared: prepared,
                                                           at: date, calendar: calendar) else { return .corrupt }
            return .opened(.init(prepared: prepared, profile: profile, progress: progress,
                                 original: stored, originalBytes: existing))
        }
        return .opened(.init(prepared: prepared, profile: profile,
                             progress: LocalDailyProgress(prepared: prepared),
                             original: nil, originalBytes: nil))
    }

    fileprivate static func encode<T: Encodable>(_ value: T) -> Data? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(value)
    }
}

/// One editor opened from an exact revision. Reopen from durable bytes after
/// success or conflict; never overwrite another editor's committed record.
struct LocalDailyOpened: Sendable {
    enum WriteResult: Sendable {
        case proposed(LocalDailyWrite)
        case unchanged
        case rejected
    }
    private let prepared: LocalDailyPrepared
    private let profile: LocalDailyPinnedProfile
    private(set) var progress: LocalDailyProgress
    private let original: LocalDailyStoredRecord?
    private let originalBytes: Data?

    fileprivate init(prepared: LocalDailyPrepared, profile: LocalDailyPinnedProfile,
                     progress: LocalDailyProgress, original: LocalDailyStoredRecord?, originalBytes: Data?) {
        self.prepared = prepared
        self.profile = profile
        self.progress = progress
        self.original = original
        self.originalBytes = originalBytes
    }

    var storageKey: String { prepared.plan.storageKey }
    var revision: UInt64 { original?.revision ?? 0 }

    @discardableResult
    mutating func record(_ board: LocalDailyBoard, at date: Date) -> LocalDailyProgress.Update {
        guard let calendar = profile.calendar else { return .rejected }
        return progress.record(board, at: date, calendar: calendar)
    }

    func completedCount(at date: Date) -> Int? {
        guard let calendar = profile.calendar else { return nil }
        return progress.completedCount(at: date, calendar: calendar)
    }

    /// An absent record first persists its immutable admission. No command
    /// on stale day or revision overflow; unchanged data is a no-op.
    func proposedWrite(at date: Date) -> WriteResult {
        guard completedCount(at: date) != nil else { return .rejected }
        if let original, original.snapshot == progress.snapshot { return .unchanged }
        let (next, overflow) = revision.addingReportingOverflow(1)
        guard !overflow else { return .rejected }
        let stored = LocalDailyStoredRecord(schemaVersion: 1, revision: next,
                                           admission: prepared.admission, snapshot: progress.snapshot)
        guard let bytes = LocalDailyPersistence.encode(stored) else { return .rejected }
        return .proposed(.init(key: storageKey, expected: originalBytes,
                              expectedRevision: revision, replacement: bytes, replacementRevision: next))
    }
}
