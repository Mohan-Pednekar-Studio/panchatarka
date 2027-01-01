import Foundation
import PuzzleMechanics

/// Separate local practice progress for Sarvatobhadra. Existing Magic Square
/// persisted schema and key are unchanged; no cross-family replacement.
struct PandiagonalSession: Sendable {
    struct Snapshot: Codable, Equatable, Sendable {
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let entries: [Int?]
        let family: String
        init(recipeVersion: Int,difficulty: Difficulty,seed: UInt64,entries: [Int?],family: String = "pandiagonal") {
            self.recipeVersion=recipeVersion;self.difficulty=difficulty;self.seed=seed;self.entries=entries;self.family=family
        }
    }
    static let supported = PandiagonalPracticeGenerator.supportedDifficulties
    static let saveKey = "panchatarka.practice.pandiagonal.v1"
    let puzzle: PandiagonalPracticePuzzle
    private(set) var entries: [Int?]
    private(set) var history: [[Int?]] = []

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        guard let p = PandiagonalPracticeGenerator.generate(difficulty: difficulty, seed: seed) else { return nil }
        return Self(puzzle:p,entries:p.givens)
    }
    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == "pandiagonal",
              let p = PandiagonalPracticeGenerator.replay(recipeVersion:snapshot.recipeVersion,
                    difficulty:snapshot.difficulty,seed:snapshot.seed),
              snapshot.entries.count == p.givens.count,
              zip(p.givens,snapshot.entries).allSatisfy({ $0 == nil || $0 == $1 }),
              snapshot.entries.allSatisfy({ value in value.map(PandiagonalPracticePuzzle.symbols.contains) ?? true })
        else { return nil }
        return Self(puzzle:p,entries:snapshot.entries)
    }
    var snapshot: Snapshot { .init(recipeVersion:puzzle.recipeVersion,difficulty:puzzle.difficulty,seed:puzzle.seed,entries:entries) }
    var conflicts: Set<Int> { puzzle.conflicts(in:entries) }
    var solved: Bool { puzzle.isSolved(entries) }
    var hasProgress: Bool { entries != puzzle.givens && !solved }
    var filled: Int { entries.compactMap { $0 }.count }
    var canUndo: Bool { !history.isEmpty && !solved }
    func editable(_ index: Int) -> Bool { entries.indices.contains(index) && puzzle.givens[index] == nil && !solved }
    @discardableResult
    mutating func enter(_ value: Int?,at index:Int) -> Bool {
        guard editable(index), value.map(PandiagonalPracticePuzzle.symbols.contains) ?? true, entries[index] != value else { return false }
        history.append(entries)
        entries[index]=value
        return true
    }
    /// One confirmed Check removal is one undoable edit, not multiple
    /// independent history events. Given numbers are never mutable.
    mutating func clearEntries(at indices: Set<Int>) -> Bool {
        guard !indices.isEmpty, indices.allSatisfy({ editable($0) && entries[$0] != nil }) else { return false }
        history.append(entries)
        for index in indices { entries[index] = nil }
        return true
    }
    mutating func restart() {
        entries = puzzle.givens
        history = []
    }
    mutating func undo() {
        guard canUndo,let previous=history.popLast() else { return }
        entries=previous
    }
}
