import Foundation
import PuzzleMechanics

/// Vai Lung Thlan practice: take the target number of seeds in time.
struct SeedCapturePracticeState: PracticeGame {
    static let family = "vaiLungThlan"
    static let saveKey = "panchatarka.practice.vaiLungThlan.v1"

    struct Snapshot: Codable, Equatable, Sendable {
        let family: String
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let inputs: [Int]
    }

    private(set) var session: SeedCaptureSession
    private(set) var inputs: [Int] = []

    init(puzzle: SeedCapturePuzzle) { session = SeedCaptureSession(puzzle: puzzle) }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        SeedCaptureGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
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
    var statusTitle: String {
        solved ? "Solved!" : failed ? "Not enough seeds" : "Take \(session.puzzle.target) seeds"
    }
    var statusDetail: String { "\(session.taken) taken · " + practiceTurnsLeft(session.remaining) }
    var hint: LocalDailyMove? { session.hint.map { .sow(pit: $0) } }

    mutating func apply(_ move: LocalDailyMove) -> Bool {
        guard case .sow(let pit) = move, session.play(pit: pit) != nil else { return false }
        inputs.append(pit)
        return true
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family, snapshot.inputs.count <= 3,
              let puzzle = SeedCaptureGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                       difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var state = Self(puzzle: puzzle)
        for pit in snapshot.inputs {
            guard state.apply(.sow(pit: pit)) else { return nil }
        }
        return state
    }

    mutating func undo() -> Bool {
        guard canUndo else { return false }
        var earlier = Self(puzzle: session.puzzle)
        for pit in inputs.dropLast() {
            guard earlier.apply(.sow(pit: pit)) else { return false }
        }
        self = earlier
        return true
    }
}
