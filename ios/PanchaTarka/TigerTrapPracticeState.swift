import Foundation
import PuzzleMechanics

/// Bagh Bandi practice: the player moves the goats and traps both tigers.
struct TigerTrapPracticeState: PracticeGame {
    static let family = "baghBandi"
    static let saveKey = "panchatarka.practice.baghBandi.v1"

    struct Snapshot: Codable, Equatable, Sendable {
        let family: String
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let inputs: [PracticeStep]
    }

    private(set) var session: TigerTrapSession
    private(set) var inputs: [PracticeStep] = []

    init(puzzle: TigerTrapPuzzle) { session = TigerTrapSession(puzzle: puzzle) }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        TigerTrapGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var snapshot: Snapshot {
        .init(family: Self.family, recipeVersion: session.puzzle.recipeVersion,
              difficulty: session.puzzle.difficulty, seed: session.puzzle.seed, inputs: inputs)
    }
    var level: Difficulty { session.puzzle.difficulty }
    var seed: UInt64 { session.puzzle.seed }
    var moveCount: Int { inputs.count }
    mutating func restart() { self = Self(puzzle: session.puzzle) }
    var solved: Bool { session.status == .won }
    var failed: Bool { session.status == .failed }
    var hasProgress: Bool { !inputs.isEmpty && !solved }
    var canUndo: Bool { hasProgress }
    var statusTitle: String { solved ? "Both tigers are trapped" : failed ? "The tigers got away" : "Trap both tigers" }
    var statusDetail: String { practiceTurnsLeft(session.remaining) }
    var hint: LocalDailyMove? { session.hint.map { .bagh(from: $0.from, to: $0.to) } }

    mutating func apply(_ move: LocalDailyMove) -> Bool {
        guard case .bagh(let from, let to) = move, session.play(from: from, to: to) != nil else { return false }
        inputs.append(.init(from: from, to: to))
        return true
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family, snapshot.inputs.count <= 2,
              let puzzle = TigerTrapGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                     difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var state = Self(puzzle: puzzle)
        for input in snapshot.inputs {
            guard state.apply(.bagh(from: input.from, to: input.to)) else { return nil }
        }
        return state
    }

    mutating func undo() -> Bool {
        guard canUndo else { return false }
        var earlier = Self(puzzle: session.puzzle)
        for input in inputs.dropLast() {
            guard earlier.apply(.bagh(from: input.from, to: input.to)) else { return false }
        }
        self = earlier
        return true
    }
}
