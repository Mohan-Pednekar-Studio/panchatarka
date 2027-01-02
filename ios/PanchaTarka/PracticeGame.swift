import Foundation
import PuzzleMechanics

/// What the shared practice screen needs from a puzzle: saves hold inputs only.
protocol PracticeGame: Sendable {
    associatedtype Snapshot: Codable, Equatable, Sendable
    var snapshot: Snapshot { get }
    var level: Difficulty { get }
    var seed: UInt64 { get }
    /// Moves made so far, each of which Undo can take back.
    var moveCount: Int { get }
    var solved: Bool { get }
    var failed: Bool { get }
    var hasProgress: Bool { get }
    var canUndo: Bool { get }
    var statusTitle: String { get }
    var statusDetail: String { get }
    /// One correct ordinary move. Nil means nothing from here can still win.
    var hint: LocalDailyMove? { get }
    static func restore(_ snapshot: Snapshot) -> Self?
    /// False, with nothing changed, if the move is not legal here.
    mutating func apply(_ move: LocalDailyMove) -> Bool
    mutating func undo() -> Bool
    /// The same puzzle from its start.
    mutating func restart()
}

/// A move from one point to another.
struct PracticeStep: Codable, Equatable, Sendable {
    let from: Int
    let to: Int
}

func practiceTurnsLeft(_ turns: Int) -> String { "\(turns) turn\(turns == 1 ? "" : "s") left" }
