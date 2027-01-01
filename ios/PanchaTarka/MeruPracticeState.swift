import Foundation
import PuzzleMechanics

/// Local practice only. The puzzle derives from seed and reviewed recipe;
/// snapshots contain player entries, never answers or earned authority.
struct MeruPracticeState: Sendable {
    static let saveKey = "panchatarka.practice.meru.v1"
    static let family = "meru"
    static let supported = NumberPyramidGenerator.supportedDifficulties
    struct Snapshot: Codable, Equatable, Sendable {
        let family: String
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let entries: [Int?]
    }
    let puzzle: NumberPyramidPuzzle
    private(set) var entries: [Int?]
    private var history: [[Int?]] = []

    init(puzzle: NumberPyramidPuzzle) {
        self.puzzle = puzzle
        entries = puzzle.givens
    }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        NumberPyramidGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var solved: Bool { puzzle.isSolved(entries) }
    var conflicts: Set<Int> { puzzle.conflicts(entries) }
    var hasProgress: Bool { entries != puzzle.givens }
    var canUndo: Bool { !history.isEmpty && !solved }
    var filled: Int { entries.filter { $0 != nil }.count }

    func editable(_ stone: Int) -> Bool {
        entries.indices.contains(stone) && puzzle.givens[stone] == nil && !solved
    }

    private static func allowed(_ value: Int?) -> Bool {
        value.map { $0 > 0 && $0 <= NumberPyramidGenerator.maximumValue } ?? true
    }

    @discardableResult
    mutating func enter(_ value: Int?, at stone: Int) -> Bool {
        guard editable(stone), Self.allowed(value), entries[stone] != value else { return false }
        history.append(entries)
        // Bound purely local undo storage; current state is never limited.
        if history.count > 128 { history.removeFirst() }
        entries[stone] = value
        return true
    }

    /// A keypad digit extends the number in the stone; once that would pass
    /// the largest possible stone, the digit starts a new number.
    @discardableResult
    mutating func type(_ digit: Int, at stone: Int) -> Bool {
        guard editable(stone), (0...9).contains(digit) else { return false }
        let extended = (entries[stone] ?? 0) * 10 + digit
        return enter(extended <= NumberPyramidGenerator.maximumValue ? extended : digit, at: stone)
    }

    /// One correct entry, preferring the selected stone. The move reuses the
    /// number boards' "enter a value" case.
    func hint(selected: Int?) -> LocalDailyMove? {
        guard !solved else { return nil }
        return PracticeHint.cell(entries: entries, solution: puzzle.solution, selected: selected, editable: editable)
            .map { .squareEnter(index: $0.index, value: $0.value) }
    }

    mutating func restart() {
        entries = puzzle.givens
        history = []
    }

    @discardableResult
    mutating func undo() -> Bool {
        guard canUndo, let last = history.popLast() else { return false }
        entries = last
        return true
    }

    var snapshot: Snapshot {
        .init(family: Self.family, recipeVersion: puzzle.recipeVersion, difficulty: puzzle.difficulty,
              seed: puzzle.seed, entries: entries)
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family,
              let puzzle = NumberPyramidGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                         difficulty: snapshot.difficulty, seed: snapshot.seed),
              snapshot.entries.count == puzzle.givens.count,
              snapshot.entries.allSatisfy(allowed),
              zip(puzzle.givens, snapshot.entries).allSatisfy({ $0 == nil || $0 == $1 })
        else { return nil }
        var state = Self(puzzle: puzzle)
        state.entries = snapshot.entries
        return state
    }
}
