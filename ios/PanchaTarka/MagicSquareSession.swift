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
    static let supported: [Difficulty] = [.beginner, .easy, .medium, .hard, .expert]
    let puzzle: Puzzle
    private(set) var entries: [Int?]
    private(set) var history: [[Int?]] = []

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        guard supported.contains(difficulty) else { return nil }
        // Some seeds yield no Medium or Expert proof; move on to the next
        // derived seed. Replay uses the accepted seed kept in the puzzle.
        for attempt in 0..<12 {
            let next = seed &+ UInt64(attempt) &* 0x9E3779B97F4A7C15
            if let puzzle = CalibratedPuzzleGenerator.generate(kind: .magicSquare, difficulty: difficulty, seed: next) {
                return Self(puzzle: puzzle, entries: puzzle.startEntries)
            }
        }
        return nil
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
    /// One confirmed Check removal is one undoable edit, not multiple
    /// independent history events. Given numbers are never mutable.
    mutating func clearEntries(at indices: Set<Int>) -> Bool {
        guard !indices.isEmpty, indices.allSatisfy({ editable($0) && entries[$0] != nil }) else { return false }
        history.append(entries)
        for index in indices { entries[index] = nil }
        return true
    }
    mutating func restart() {
        entries = puzzle.startEntries
        history = []
    }
    mutating func undo() {
        guard canUndo, let last = history.popLast() else { return }
        entries = last
    }
}
