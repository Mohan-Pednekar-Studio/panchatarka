import Foundation
import PuzzleMechanics

/// The Chakravyuha ring maze: trace the one way to the centre.
struct RingMazePracticeState: PracticeGame {
    static let family = "chakravyuha"
    static let saveKey = "panchatarka.practice.chakravyuha.v1"
    /// Wandering far longer than any real trace; only a damaged save exceeds it.
    private static let maximumInputs = 2_000

    struct Snapshot: Codable, Equatable, Sendable {
        let family: String
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let inputs: [Int]
    }

    private(set) var session: RingMazeSession
    private(set) var inputs: [Int] = []

    init(puzzle: RingMazePuzzle) { session = RingMazeSession(puzzle: puzzle) }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        RingMazeGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var snapshot: Snapshot {
        .init(family: Self.family, recipeVersion: session.puzzle.recipeVersion,
              difficulty: session.puzzle.difficulty, seed: session.puzzle.seed, inputs: inputs)
    }
    var level: Difficulty { session.puzzle.difficulty }
    var seed: UInt64 { session.puzzle.seed }
    var moveCount: Int { inputs.count }
    mutating func restart() { self = Self(puzzle: session.puzzle) }
    var solved: Bool { session.solved }
    var failed: Bool { false }
    var hasProgress: Bool { !inputs.isEmpty && !solved }
    var canUndo: Bool { hasProgress }
    var statusTitle: String { solved ? "You reached the centre" : "Find the way to the centre" }
    var statusDetail: String { "\(session.path.count - 1) steps in" }
    var hint: LocalDailyMove? { session.hint.map { .step(cell: $0) } }

    mutating func apply(_ move: LocalDailyMove) -> Bool {
        guard case .step(let cell) = move, inputs.count < Self.maximumInputs, session.move(to: cell) else { return false }
        inputs.append(cell)
        return true
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family, snapshot.inputs.count <= maximumInputs,
              let puzzle = RingMazeGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                    difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var state = Self(puzzle: puzzle)
        for cell in snapshot.inputs {
            guard state.apply(.step(cell: cell)) else { return nil }
        }
        return state
    }

    mutating func undo() -> Bool {
        guard canUndo else { return false }
        var earlier = Self(puzzle: session.puzzle)
        for cell in inputs.dropLast() {
            guard earlier.apply(.step(cell: cell)) else { return false }
        }
        self = earlier
        return true
    }
}
