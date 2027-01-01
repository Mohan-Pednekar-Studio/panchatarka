import Foundation
import PuzzleMechanics

/// Small-device/large-screen local practice deliberately has its own namespace.
/// No daily, reward, store or cross-platform sync mutations are possible here.
struct PortableSquarePractice: Sendable {
    static let levels: [Difficulty] = [.beginner, .easy]
    enum StorageScope: Sendable { case platform, watch }
    let family: SquareFamily
    let scope: StorageScope
    private(set) var session: SquarePractice?
    private(set) var selected: Int?
    private(set) var unreadableSave = false

    var saveKey: String {
        let prefix = scope == .watch ? "panchatarka.watch-practice.v1." : "panchatarka.platform-practice.v1."
        return prefix + family.rawValue
    }
    var catalogEntry: PracticeFamily { family == .magic ? .magic : .pandiagonal }
    var supportedLevels: [Difficulty] {
        if scope == .watch { return family == .magic ? [.beginner] : [] }
        return Self.levels.filter(family.supported.contains)
    }

    init(family: SquareFamily, saved: Data?, scope: StorageScope = .platform) {
        self.family = family
        self.scope = scope
        if let saved {
            if let restored = SquarePractice.restore(family: family, data: saved),
               supportedLevels.contains(restored.difficulty),
               scope != .watch || restored.size == 3 {
                session = restored
            } else {
                unreadableSave = true
            }
        }
    }

    /// A new board may be prepared off the main actor. A failed generation or
    /// a board from another family must not replace the current saved practice.
    @discardableResult
    mutating func replace(with prepared: SquarePractice) -> Bool {
        guard prepared.family == family, supportedLevels.contains(prepared.difficulty),
              prepared.entries == prepared.givens,
              scope != .watch || prepared.size == 3 else { return false }
        session = prepared
        selected = nil
        unreadableSave = false
        return true
    }

    @discardableResult
    mutating func select(_ cell: Int) -> Bool {
        guard session?.editable(cell) == true else { return false }
        selected = cell
        return true
    }

    @discardableResult
    mutating func enter(_ value: Int?) -> Bool {
        guard let selected, var updated = session,
              updated.enter(value, at: selected) else { return false }
        session = updated
        if updated.solved { self.selected = nil }
        return true
    }

    @discardableResult
    mutating func undo() -> Bool {
        guard var updated = session, updated.canUndo else { return false }
        updated.undo()
        session = updated
        return true
    }

    var snapshot: Data? { session?.snapshotData() }
}
