import Foundation
import PuzzleMechanics

/// Product-specific input-only local save; rules reside in shared neutral engine.
struct LeapPracticeState: PracticeGame {
    /// Three turns of at most nine hops each.
    private static let maximumInputs = 27

    typealias Input = PracticeStep
    struct Snapshot: Codable, Equatable, Sendable {
        let family: String
        let recipeVersion: Int
        let difficulty: Difficulty
        let seed: UInt64
        let inputs: [Input]
    }

    static func saveKey(_ game: LeapGame) -> String { "panchatarka.practice.\(PracticeFamily(game).rawValue).v1" }

    private(set) var session: LeapSession
    private(set) var inputs: [Input] = []

    init(puzzle: LeapPuzzle) { session = LeapSession(puzzle: puzzle) }

    static func generate(game: LeapGame, difficulty: Difficulty, seed: UInt64) -> Self? {
        LeapGenerator.generate(game: game, difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var snapshot: Snapshot {
        .init(family: PracticeFamily(session.puzzle.game).rawValue, recipeVersion: session.puzzle.recipeVersion,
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
        solved ? "Solved!" : failed ? "Not this time" : session.active != nil ? "Keep capturing" : "Win from here"
    }
    var statusDetail: String { practiceTurnsLeft(session.remaining) }
    var hint: LocalDailyMove? { session.hint.map { .leap(from: $0.from, to: $0.to) } }

    @discardableResult
    mutating func play(from: Int, to: Int) -> LeapSession.Transition? {
        guard let transition = session.play(from: from, to: to) else { return nil }
        inputs.append(.init(from: from, to: to))
        return transition
    }

    mutating func apply(_ move: LocalDailyMove) -> Bool {
        guard case .leap(let from, let to) = move else { return false }
        return play(from: from, to: to) != nil
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard let game = PracticeFamily(rawValue: snapshot.family)?.leapGame,
              snapshot.inputs.count <= maximumInputs,
              let puzzle = LeapGenerator.replay(game: game, recipeVersion: snapshot.recipeVersion,
                                                difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var state = Self(puzzle: puzzle)
        for input in snapshot.inputs {
            guard state.play(from: input.from, to: input.to) != nil else { return nil }
        }
        return state
    }

    /// Replays on the puzzle already in memory: generating one again can take
    /// long enough to freeze the board.
    @discardableResult
    mutating func undo() -> Bool {
        guard canUndo else { return false }
        var earlier = Self(puzzle: session.puzzle)
        for input in inputs.dropLast() {
            guard earlier.play(from: input.from, to: input.to) != nil else { return false }
        }
        self = earlier
        return true
    }
}
