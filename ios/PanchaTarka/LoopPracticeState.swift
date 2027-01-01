import Foundation
import PuzzleMechanics

/// Local practice only. The puzzle derives from seed and reviewed recipe;
/// snapshots contain player decisions, never answers or earned authority.
struct LoopPracticeState:Sendable {
    static let saveKey="panchatarka.practice.single-loop.v1"
    static let family="single-loop"
    struct Snapshot:Codable,Equatable,Sendable {
        let family:String
        let recipeVersion:Int
        let difficulty:Difficulty
        let seed:UInt64
        let links:[Bool?]
    }
    let puzzle:LoopPracticePuzzle
    private(set) var links:[Bool?]
    private var history:[[Bool?]]=[]
    init(puzzle:LoopPracticePuzzle) {
        self.puzzle=puzzle;links=puzzle.fixed
    }
    static func generate(difficulty:Difficulty,seed:UInt64)->Self? {
        LoopPracticeGenerator.generate(difficulty:difficulty,seed:seed).map(Self.init(puzzle:))
    }
    var solved:Bool {puzzle.isSolved(links)}
    var hasProgress:Bool {links != puzzle.fixed}
    var canUndo:Bool {!history.isEmpty && !solved}
    var decided:Int {links.filter{$0 != nil}.count}
    var boundary:[LoopPracticeVertex]? {puzzle.boundary(links)}
    func editable(_ edge:Int)->Bool {
        links.indices.contains(edge) && puzzle.fixed[edge]==nil && !solved
    }
    @discardableResult
    mutating func set(_ value:Bool?,at edge:Int)->Bool {
        guard editable(edge),links[edge] != value else{return false}
        history.append(links)
        // Bound purely local undo storage; current state is never limited.
        if history.count>128 {history.removeFirst()}
        links[edge]=value
        return true
    }
    @discardableResult
    mutating func cycle(at edge:Int)->Bool {
        guard editable(edge) else{return false}
        return set(links[edge]==nil ? true:links[edge]==true ? false:nil,at:edge)
    }
    mutating func restart() {links=puzzle.fixed;history=[]}
    @discardableResult
    mutating func undo()->Bool {
        guard canUndo,let last=history.popLast() else{return false}
        links=last;return true
    }
    var snapshot:Snapshot {
        .init(family:Self.family,recipeVersion:puzzle.recipeVersion,difficulty:puzzle.difficulty,seed:puzzle.seed,links:links)
    }
    static func restore(_ snapshot:Snapshot)->Self? {
        guard snapshot.family==family,
              let puzzle=LoopPracticeGenerator.replay(recipeVersion:snapshot.recipeVersion,difficulty:snapshot.difficulty,seed:snapshot.seed),
              snapshot.links.count==puzzle.fixed.count,
              zip(puzzle.fixed,snapshot.links).allSatisfy({$0==nil || $0==$1})
        else{return nil}
        var state=Self(puzzle:puzzle)
        state.links=snapshot.links
        return state
    }
}
