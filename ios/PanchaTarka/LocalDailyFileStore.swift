import Foundation
import PuzzleMechanics
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// App-local durable daily storage. This backend is not yet connected to the
/// app. The parent must be an existing app-private directory, not an App Group.
/// All instances share one process lock. No cross-process coordination,
/// network authority or power-loss durability is claimed.
actor LocalDailyFileStore: LocalDailyAtomicStore {
    enum Failure: Error, Equatable {
        case invalidKey
        case unsafeDirectory
        case unsafeFile
        case corruptRecord
        case invalidWrite
        case recordTooLarge
        case atomicReplaceFailed(Int32)
    }

    static let directoryName = "PanchaTarkaLocalDaily-v1"
    private static let processLock = NSLock()
    private static let maximumPayloadBytes = 1_048_576
    private static let maximumFileBytes = 2_097_152
    private let directory: URL

    /// Folder derived here, not from any daily key or caller-provided name.
    init(parentDirectory: URL) throws {
        guard parentDirectory.isFileURL else { throw Failure.unsafeDirectory }
        let parent = parentDirectory.standardizedFileURL
        let child = parent.appendingPathComponent(Self.directoryName, isDirectory: true)
        try Self.synchronized {
            try Self.requireDirectory(parent)
            if try Self.attributes(child) == nil {
                try FileManager.default.createDirectory(at: child, withIntermediateDirectories: false,
                                                       attributes: [.posixPermissions: 0o700])
            }
            try Self.requireDirectory(child)
        }
        directory = child
    }

    func read(key: String) async throws -> Data? {
        try Self.synchronized {
            try Self.requireDirectory(directory)
            return try readRecord(key: key)?.bytes
        }
    }

    /// No suspension between reading old bytes and replacing the record. A
    /// stale write is false; malformed, unsafe or corrupt data throws, never
    /// silently becomes a new record.
    func compareAndSwap(_ write: LocalDailyWrite) async throws -> Bool {
        try Self.synchronized {
            try Self.requireDirectory(directory)
            let target = try fileURL(for: write.key)
            let (next, overflow) = write.expectedRevision.addingReportingOverflow(1)
            guard !overflow, write.replacementRevision == next,
                  (write.expected == nil) == (write.expectedRevision == 0),
                  write.replacement.count <= Self.maximumPayloadBytes,
                  try Self.payloadRevision(write.replacement, key: write.key) == next else {
                throw Failure.invalidWrite
            }
            // The profile is immutable: only initial nil-expected pin.
            if write.key == LocalDailyPersistence.profileKey, write.expectedRevision != 0 {
                throw Failure.invalidWrite
            }
            let current = try readRecord(key: write.key)
            guard current?.bytes == write.expected,
                  (current?.revision ?? 0) == write.expectedRevision else { return false }

            let envelope = Envelope(version: 1, key: write.key, payload: write.replacement,
                                    checksum: Self.checksum(write.replacement))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            let bytes = try encoder.encode(envelope)
            guard bytes.count <= Self.maximumFileBytes else { throw Failure.recordTooLarge }
            try atomicReplace(bytes, at: target)
            return true
        }
    }

    private struct Envelope: Codable {
        let version: Int
        let key: String
        let payload: Data
        let checksum: String
    }
    private struct Record {
        let bytes: Data
        let revision: UInt64
    }

    private static func synchronized<T>(_ operation: () throws -> T) rethrows -> T {
        processLock.lock()
        defer { processLock.unlock() }
        return try operation()
    }

    /// FileManager examines the item itself, including a symlink. Only actual
    /// file-not-found is nil; permission errors or I/O failures propagate.
    private static func attributes(_ url: URL) throws -> [FileAttributeKey: Any]? {
        do {
            return try FileManager.default.attributesOfItem(atPath: url.path)
        } catch let error as NSError {
            if error.domain == NSCocoaErrorDomain &&
                (error.code == NSFileNoSuchFileError || error.code == NSFileReadNoSuchFileError) {
                return nil
            }
            throw error
        }
    }

    private static func requireDirectory(_ url: URL) throws {
        guard let a = try attributes(url), a[.type] as? FileAttributeType == .typeDirectory
        else { throw Failure.unsafeDirectory }
    }

    private func fileURL(for key: String) throws -> URL {
        try Self.validateKey(key)
        // Reversible, collision-free UTF-8 hex. Canonical input is bounded so
        // the resulting single path component fits ordinary filesystem limits.
        let name = key.utf8.map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent("record-" + name + ".json", isDirectory: false)
    }

    private static func validateKey(_ key: String) throws {
        if key == LocalDailyPersistence.profileKey { return }
        guard key.utf8.count <= 110 else { throw Failure.invalidKey }
        let parts = key.split(separator: "|", omittingEmptySubsequences: false)
        guard parts.count == 4, parts[0] == LocalDailyProgress.namespace,
              let zone = TimeZone(identifier: String(parts[2])),
              let band = Difficulty(rawValue: String(parts[3])),
              [.beginner, .easy, .medium].contains(band) else { throw Failure.invalidKey }

        let fields = parts[1].split(separator: "-", omittingEmptySubsequences: false)
        guard fields.count == 3, let year = Int(fields[0]), let month = Int(fields[1]),
              let day = Int(fields[2]), (1...9999).contains(year), (1...12).contains(month),
              (1...31).contains(day), parts[1] == "\(year)-\(month)-\(day)"
        else { throw Failure.invalidKey }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        // Use civil noon so common DST midnight boundaries do not normalize
        // an otherwise valid date. A skipped civil day is rejected.
        guard let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
        else { throw Failure.invalidKey }
        let actual = calendar.dateComponents([.year, .month, .day], from: date)
        guard actual.year == year, actual.month == month, actual.day == day else { throw Failure.invalidKey }
    }

    /// Explicitly check the payload's intrinsic identity before returning
    /// raw bytes to the pure adapter, which additionally verifies the actual
    /// prepared admission and engine replay. No practice snapshot is admitted.
    private static func payloadRevision(_ bytes: Data, key: String) throws -> UInt64 {
        if key == LocalDailyPersistence.profileKey {
            guard let profile = try? JSONDecoder().decode(LocalDailyPinnedProfile.self, from: bytes),
                  profile.calendar != nil else { throw Failure.corruptRecord }
            return profile.revision
        }
        guard let record = try? JSONDecoder().decode(LocalDailyStoredRecord.self, from: bytes),
              record.schemaVersion == 1, record.revision > 0,
              record.admission.day == record.snapshot.day,
              record.admission.difficulty == record.snapshot.difficulty,
              record.admission.version == record.snapshot.version else { throw Failure.corruptRecord }
        let day = record.snapshot.day
        let expected = "\(LocalDailyProgress.namespace)|\(day.year)-\(day.month)-\(day.day)|\(day.timeZoneID)|\(record.snapshot.difficulty.rawValue)"
        guard key == expected else { throw Failure.corruptRecord }
        return record.revision
    }

    private func readRecord(key: String) throws -> Record? {
        let target = try fileURL(for: key)
        guard let a = try Self.attributes(target) else { return nil }
        guard a[.type] as? FileAttributeType == .typeRegular else { throw Failure.unsafeFile }
        guard let size = a[.size] as? NSNumber, size.uint64Value <= UInt64(Self.maximumFileBytes)
        else { throw Failure.recordTooLarge }
        let bytes = try Data(contentsOf: target)
        guard bytes.count <= Self.maximumFileBytes else { throw Failure.recordTooLarge }
        guard let e = try? JSONDecoder().decode(Envelope.self, from: bytes),
              e.version == 1, e.key == key, e.payload.count <= Self.maximumPayloadBytes,
              e.checksum == Self.checksum(e.payload) else { throw Failure.corruptRecord }
        return .init(bytes: e.payload, revision: try Self.payloadRevision(e.payload, key: key))
    }

    /// Accidental-corruption check only, not authentication or anti-cheat.
    private static func checksum(_ bytes: Data) -> String {
        let value = bytes.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        return String(value, radix: 16)
    }

    /// Complete bytes are staged in the same private directory, synchronized,
    /// then atomically renamed over the target. An interrupted pre-rename
    /// staging file is ignored on restart. No sweeping or unrelated deletion.
    /// This is process-crash atomicity, not a claim about power-loss fsync of
    /// filesystem directory metadata or adversarial concurrent processes.
    private func atomicReplace(_ bytes: Data, at target: URL) throws {
        let temp = directory.appendingPathComponent(".pending-" + UUID().uuidString + ".tmp")
        try bytes.write(to: temp, options: .withoutOverwriting)
        // Cleanup only after exclusive creation has succeeded.
        var ownsTemp = true
        defer { if ownsTemp { try? FileManager.default.removeItem(at: temp) } }
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: temp.path)
        let handle = try FileHandle(forWritingTo: temp)
        do {
            try handle.synchronize()
            try handle.close()
        } catch {
            try? handle.close()
            throw error
        }
        let status = temp.path.withCString { source in
            target.path.withCString { destination in rename(source, destination) }
        }
        guard status == 0 else { throw Failure.atomicReplaceFailed(errno) }
        ownsTemp = false
    }
}
