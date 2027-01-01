import Foundation
import PuzzleMechanics

/// A window below 700 points, or portrait or square, always stacks board and controls. Landscape
/// is only permission to try a side-by-side layout; ViewThatFits still checks
/// whether the actual content fits the available width.
enum PortablePracticeLayout {
    static func allowsSideBySide(in viewport: CGSize, accessibilityText: Bool = false) -> Bool {
        !accessibilityText && viewport.width >= 700 && viewport.width > viewport.height && viewport.width.isFinite &&
            viewport.height.isFinite && viewport.height > 0
    }
    static func homeColumns(width: CGFloat, accessibilityText: Bool) -> Int {
        !accessibilityText && width.isFinite && width >= 700 ? 2 : 1
    }
}

/// An informational check report binds the exact input state and identity.
/// Only the count is exposed to the views; a stale report cannot clear edits.
struct PortablePracticeCheck: Sendable, Equatable {
    fileprivate let saveKey: String
    fileprivate let puzzleID: String
    fileprivate let entries: [Int?]
    let wrongCount: Int
    var summary: String {
        let count = wrongCount == 1 ? "1 incorrect entry." : "\(wrongCount) incorrect entries."
        return count + " Untimed practice: removing them adds 0 seconds."
    }
}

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
    // Rules acknowledgement is separate from the input-only session snapshot
    // and scoped by family and platform, just like the practice itself.
    var rulesSeenKey: String { saveKey + ".rules-seen.v1" }
    var rules: [String] {
        let goal: String
        if family == .pandiagonal {
            goal = "Use 1 to 16 exactly once. Every row, column and diagonal in both directions, including diagonals that wrap around the edges, must total 34."
        } else if scope == .watch {
            goal = "Use 1 to 9 exactly once. Every row, column and both corner-to-corner diagonals must total 15."
        } else {
            goal = "Use each number exactly once: 1 to 9 on a 3×3 board or 1 to 16 on a 4×4 board. Every row, column and both corner-to-corner diagonals must total the target shown (15 or 34)."
        }
        let controls = scope == .watch
            ? "Select an editable square, choose a number with the Digital Crown or the plus/minus buttons, then tap Enter."
            : "Select an editable square, then choose a number."
        return [goal, controls,
                "Given numbers cannot be changed. Clear removes your selected entry, Undo takes back your last change, and Check reports incorrect entries and offers to remove them.",
                "Restart clears your entries on this same puzzle. New puzzle prepares a different board.",
                "Untimed local practice. Undo, Clear and Check removal add no seconds."]
    }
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

    var checkReport: PortablePracticeCheck? {
        guard let game = session else { return nil }
        return PortablePracticeCheck(saveKey: saveKey, puzzleID: game.id, entries: game.entries, wrongCount: game.wrongEnteredCells.count)
    }

    /// A removed batch is one undoable edit. Keep entries is simply dismissal
    /// (no mutation or save). The original report must still match exactly.
    mutating func removeWrongEntries(_ report: PortablePracticeCheck) -> Bool {
        guard report == checkReport, report.wrongCount > 0, var updated = session,
              updated.clearWrongEntries() else { return false }
        session = updated
        return true
    }

    /// Same-board retry uses the existing engine session restart; never
    /// generates a different seed or changes the local save namespace.
    @discardableResult
    mutating func restart() -> Bool {
        guard var updated = session else { return false }
        updated.restart()
        session = updated
        selected = nil
        return true
    }

    var snapshot: Data? { session?.snapshotData() }
}

/// Lifecycle fence for both platform views. Cancelling a pending operation
/// allows a retained view to reopen the existing record; an older task can
/// never complete the new ticket or overwrite the newer view's practice.
struct PortablePracticeLoading: Sendable {
    private(set) var opened = false
    private var ticket: UUID?
    var pending: Bool { ticket != nil }

    mutating func beginOpen() -> Bool {
        guard !opened else { return false }
        opened = true
        return true
    }

    mutating func beginWork() -> UUID? {
        guard !pending else { return nil }
        opened = true
        let next = UUID()
        ticket = next
        return next
    }

    mutating func finish(_ expected: UUID) -> Bool {
        guard ticket == expected else { return false }
        ticket = nil
        return true
    }

    mutating func cancel(_ expected: UUID) {
        guard ticket == expected else { return }
        abandonPending()
    }

    mutating func abandonPending() {
        guard pending else { return }
        ticket = nil
        opened = false
    }
}
