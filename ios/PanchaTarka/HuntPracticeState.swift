import Foundation
import PuzzleMechanics

/// Local-only, versioned replay. Persist player inputs, not mutable engine state,
/// opponent responses, achievement claims, or a copy of the solution.
struct HuntPracticeState: Sendable {
    static let saveKey = "panchatarka.practice.hunt.v1"
    static let family = "hunt"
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

    private(set) var session: HuntPracticeSession
    private(set) var inputs: [Input] = []

    init(puzzle: HuntPracticePuzzle) {
        session = HuntPracticeSession(puzzle: puzzle)
    }

    static func generate(difficulty: Difficulty, seed: UInt64) -> Self? {
        HuntPracticeGenerator.generate(difficulty: difficulty, seed: seed).map(Self.init(puzzle:))
    }

    var snapshot: Snapshot {
        .init(family: Self.family, recipeVersion: session.puzzle.recipeVersion,
              difficulty: session.puzzle.difficulty, seed: session.puzzle.seed, inputs: inputs)
    }
    var hasProgress: Bool { !inputs.isEmpty }
    var canUndo: Bool { !inputs.isEmpty && session.status != .won }

    @discardableResult
    mutating func play(from: Int, to: Int) -> HuntPracticeTransition? {
        guard let transition = session.play(from: from, to: to) else { return nil }
        inputs.append(.init(from: from, to: to))
        return transition
    }

    static func restore(_ snapshot: Snapshot) -> Self? {
        guard snapshot.family == family, snapshot.inputs.count <= 3,
              HuntPracticeGenerator.supportedDifficulties.contains(snapshot.difficulty),
              let puzzle = HuntPracticeGenerator.replay(recipeVersion: snapshot.recipeVersion,
                                                        difficulty: snapshot.difficulty, seed: snapshot.seed)
        else { return nil }
        var result = Self(puzzle: puzzle)
        for input in snapshot.inputs {
            guard result.play(from: input.from, to: input.to) != nil else { return nil }
        }
        return result
    }

    mutating func restart() { self = Self(puzzle: session.puzzle) }

    @discardableResult
    mutating func undo() -> Bool {
        guard canUndo else { return false }
        let saved = snapshot
        let shortened = Snapshot(family: saved.family, recipeVersion: saved.recipeVersion,
                                 difficulty: saved.difficulty, seed: saved.seed, inputs: Array(saved.inputs.dropLast()))
        guard let previous = Self.restore(shortened) else { return false }
        self = previous
        return true
    }
}
