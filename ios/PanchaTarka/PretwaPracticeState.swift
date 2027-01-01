import Foundation
import PuzzleMechanics

/// Product-specific input-only local save; rules reside in shared neutral engine.
struct PretwaPracticeState: Sendable {
    static let family = "pretwa"
    static let saveKey = "panchatarka.practice.pretwa.v1"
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

    private(set) var session: PretwaSession
    private(set) var inputs: [Input] = []

    init(puzzle: PretwaPuzzle) { session = PretwaSession(puzzle: puzzle) }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        PretwaGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var snapshot: Snapshot {
        .init(family: Self.family, recipeVersion: session.puzzle.recipeVersion,
              difficulty: session.puzzle.difficulty, seed: session.puzzle.seed, inputs: inputs)
    }
    var hasProgress: Bool { !inputs.isEmpty && session.status != .won }
    var canUndo: Bool { hasProgress }

    /// One correct hop. Nil means nothing from here can still win.
    var hint: LocalDailyMove? {
        guard session.status == .playing else { return nil }
        for hop in session.legal {
            var next = self
            guard next.play(from: hop.from, to: hop.to) != nil else { continue }
            if next.session.status == .won || next.hint != nil { return .pretwa(from: hop.from, to: hop.to) }
        }
        return nil
    }

    @discardableResult
    mutating func play(from: Int, to: Int) -> PretwaSession.Transition? {
        guard let transition = session.play(from: from, to: to) else { return nil }
        inputs.append(.init(from: from, to: to))
        return transition
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family, snapshot.inputs.count <= maximumInputs,
              let puzzle = PretwaGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                  difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var state = Self(puzzle: puzzle)
        for input in snapshot.inputs {
            guard state.play(from: input.from, to: input.to) != nil else { return nil }
        }
        return state
    }

    mutating func restart() { self = Self(puzzle: session.puzzle) }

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
