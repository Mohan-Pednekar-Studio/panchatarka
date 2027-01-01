import Foundation
import PuzzleMechanics

/// Product-local input-only replay. The neutral engine retains rules, the
/// exact generated seed and deterministic opponent.
struct RelayPracticeState:Sendable {
    static let family="relay-sowing"
    static let saveKey="panchatarka.practice.relay-sowing.v1"
    struct Snapshot:Codable,Equatable,Sendable{
        let family:String
        let recipeVersion:Int
        let difficulty:Difficulty
        let seed:UInt64
        let inputs:[Int]
    }
    private(set) var session:RelaySowingPracticeSession
    private(set) var inputs:[Int]=[]
    init(puzzle:RelaySowingPracticePuzzle){session=RelaySowingPracticeSession(puzzle:puzzle)}
    static func generate(difficulty:Difficulty,seed:UInt64)->Self?{
        RelaySowingPracticeGenerator.generate(difficulty:difficulty,seed:seed).map(Self.init(puzzle:))
    }
    var snapshot:Snapshot{
        .init(family:Self.family,recipeVersion:session.puzzle.recipeVersion,difficulty:session.puzzle.difficulty,
              seed:session.puzzle.seed,inputs:inputs)
    }
    var hasProgress:Bool{!inputs.isEmpty && session.status != .won}
    var canUndo:Bool{!inputs.isEmpty && session.status != .won}
    @discardableResult
    mutating func play(pit:Int)->RelaySowingPracticeSession.Transition?{
        guard let outcome=session.play(pit:pit) else{return nil}
        inputs.append(pit);return outcome
    }
    static func restore(_ snapshot:Snapshot)->Self? {
        guard snapshot.family==family,snapshot.inputs.count<=3,
              RelaySowingPracticeGenerator.supportedDifficulties.contains(snapshot.difficulty),
              let p=RelaySowingPracticeGenerator.replay(recipeVersion:snapshot.recipeVersion,difficulty:snapshot.difficulty,seed:snapshot.seed)
        else{return nil}
        var result=Self(puzzle:p)
        for pit in snapshot.inputs {
            guard result.play(pit:pit) != nil else{return nil}
        }
        return result
    }
    mutating func restart(){self=Self(puzzle:session.puzzle)}
    @discardableResult
    mutating func undo()->Bool{
        guard canUndo else{return false}
        let s=snapshot
        guard let restored=Self.restore(.init(family:s.family,recipeVersion:s.recipeVersion,difficulty:s.difficulty,
                                               seed:s.seed,inputs:Array(s.inputs.dropLast()))) else{return false}
        self=restored;return true
    }
}
