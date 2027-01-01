import Foundation
import PuzzleMechanics

/// Product-specific input-only local save; rules reside in shared neutral engine.
struct MillPracticeState:Sendable {
    static let family="mill-placement"
    static let saveKey="panchatarka.practice.mill-placement.v1"
    struct Snapshot:Codable,Equatable,Sendable {
        let family:String
        let recipeVersion:Int
        let difficulty:Difficulty
        let seed:UInt64
        let inputs:[Int]
    }
    private(set)var session:MillPlacementSession
    private(set)var inputs:[Int]=[]
    init(puzzle:MillPlacementPuzzle){session=MillPlacementSession(puzzle:puzzle)}
    static func generate(difficulty:Difficulty,seed:UInt64)->Self?{
        MillPlacementGenerator.generate(difficulty:difficulty,seed:seed).map(Self.init(puzzle:))
    }
    var snapshot:Snapshot{
        .init(family:Self.family,recipeVersion:session.puzzle.recipeVersion,difficulty:session.puzzle.difficulty,seed:session.puzzle.seed,inputs:inputs)
    }
    var hasProgress:Bool{!inputs.isEmpty && session.status != .won}
    var canUndo:Bool{hasProgress}
    @discardableResult
    mutating func play(point:Int)->MillPlacementSession.Transition?{
        guard let t=session.play(point:point) else{return nil};inputs.append(point);return t
    }
    static func restore(_ snapshot:Snapshot)->Self?{
        guard snapshot.family==family,snapshot.inputs.count<=3,
              let p=MillPlacementGenerator.replay(recipeVersion:snapshot.recipeVersion,difficulty:snapshot.difficulty,seed:snapshot.seed)
        else{return nil}
        var result=Self(puzzle:p)
        for point in snapshot.inputs{
            guard result.play(point:point) != nil else{return nil}
        }
        return result
    }
    mutating func restart(){self=Self(puzzle:session.puzzle)}
    @discardableResult
    mutating func undo()->Bool{
        guard canUndo else{return false}
        let s=snapshot
        guard let result=Self.restore(.init(family:s.family,recipeVersion:s.recipeVersion,difficulty:s.difficulty,seed:s.seed,inputs:Array(s.inputs.dropLast()))) else{return false}
        self=result;return true
    }
}
