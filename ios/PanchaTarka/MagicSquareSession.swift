import Foundation
import PuzzleMechanics

/// Pure local practice state. The shared engine owns generation and rule proofs.
struct MagicSquareSession: Sendable {
    struct Snapshot: Codable, Equatable, Sendable {
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let entries: [Int?]
    }
    static let supported: [Difficulty] = [.beginner, .easy]
    let puzzle: Puzzle
    private(set) var entries: [Int?]
    private(set) var history: [[Int?]] = []

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        guard supported.contains(difficulty),
              let puzzle = CalibratedPuzzleGenerator.generate(kind: .magicSquare, difficulty: difficulty, seed: seed)
        else { return nil }
        return Self(puzzle: puzzle, entries: puzzle.startEntries)
    }
    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.recipeVersion == 2, supported.contains(snapshot.difficulty),
              let puzzle = CalibratedPuzzleGenerator.replay(kind: .magicSquare, difficulty: snapshot.difficulty, seed: snapshot.seed),
              snapshot.entries.count == puzzle.cellCount,
              zip(puzzle.givens, snapshot.entries).allSatisfy({ given, entered in given == nil || given == entered }),
              snapshot.entries.allSatisfy({ entry in entry.map(puzzle.symbols.contains) ?? true })
        else { return nil }
        return Self(puzzle: puzzle, entries: snapshot.entries)
    }
    var snapshot: Snapshot {
        Snapshot(recipeVersion: 2, difficulty: puzzle.difficulty, seed: puzzle.seed, entries: entries)
    }
    var conflicts: Set<Int> { Rules.conflicts(in: puzzle, entries: entries) }
    var solved: Bool { entries == puzzle.solution.map(Optional.some) }
    var hasProgress: Bool { entries != puzzle.startEntries && !solved }
    var magicTotal: Int { puzzle.size * (puzzle.cellCount + 1) / 2 }
    var filled: Int { entries.compactMap { $0 }.count }
    var canUndo: Bool { !history.isEmpty && !solved }

    func editable(_ index: Int) -> Bool {
        entries.indices.contains(index) && puzzle.givens[index] == nil && !solved
    }
    @discardableResult
    mutating func enter(_ value: Int?, at index: Int) -> Bool {
        guard editable(index), value.map(puzzle.symbols.contains) ?? true, entries[index] != value else { return false }
        history.append(entries)
        entries[index] = value
        return true
    }
    mutating func undo() {
        guard canUndo, let last = history.popLast() else { return }
        entries = last
    }
}
