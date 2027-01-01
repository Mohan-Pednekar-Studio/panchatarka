import Foundation
import PuzzleMechanics

/// Product-specific input-only local save; rules reside in shared neutral engine.
struct LeapPracticeState: Sendable {
    /// Three turns of at most nine hops each.
    private static let maximumInputs = 27

    struct Input: Codable, Equatable, Sendable {
        let from: Int
        let to: Int
    }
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
    var hasProgress: Bool { !inputs.isEmpty && session.status != .won }
    var canUndo: Bool { hasProgress }

    /// One correct hop. Nil means nothing from here can still win.
    var hint: LocalDailyMove? {
        session.hint.map { .leap(from: $0.from, to: $0.to) }
    }

    @discardableResult
    mutating func play(from: Int, to: Int) -> LeapSession.Transition? {
        guard let transition = session.play(from: from, to: to) else { return nil }
        inputs.append(.init(from: from, to: to))
        return transition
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

    @discardableResult
    mutating func undo() -> Bool {
        guard canUndo else { return false }
        let now = snapshot
        guard let earlier = Self.restore(.init(family: now.family, recipeVersion: now.recipeVersion,
                                               difficulty: now.difficulty, seed: now.seed,
                                               inputs: Array(now.inputs.dropLast())))
        else { return false }
        self = earlier
        return true
    }
}
