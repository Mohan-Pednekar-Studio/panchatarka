import Foundation
import PuzzleMechanics

/// Local numeric knight's-tour adaptation. The neutral engine owns all
/// generation, uniqueness and cross-family difficulty qualification.
struct KnightPracticeState:Sendable {
    static let saveKey="panchatarka.practice.knights-tour.v1"
    static let family="knights-tour"
    // Expert proof exists but on-demand generation took around 30 seconds and
    // one sampled seed exhausted qualification; reserve it for prewarming.
    static let supported:[Difficulty] = [.beginner,.easy,.medium,.hard].filter{
        CalibratedPuzzleGenerator.supports($0,for:.knightsTour)
    }
    struct Snapshot:Codable,Equatable,Sendable{
        let family:String
        let recipeVersion:Int
        let difficulty:Difficulty
        let seed:UInt64
        let entries:[Int?]
    }
    let puzzle:Puzzle
    private(set) var entries:[Int?]
    private var history:[[Int?]]=[]
    static func generate(difficulty:Difficulty,seed:UInt64)->Self?{
        guard supported.contains(difficulty),
              let puzzle=CalibratedPuzzleGenerator.generate(kind:.knightsTour,difficulty:difficulty,seed:seed)
        else{return nil}
        return Self(puzzle:puzzle,entries:puzzle.startEntries)
    }
    static func restore(_ snapshot:Snapshot)->Self? {
        guard snapshot.family==family,snapshot.recipeVersion==2,supported.contains(snapshot.difficulty),
              let puzzle=CalibratedPuzzleGenerator.replay(kind:.knightsTour,difficulty:snapshot.difficulty,seed:snapshot.seed),
              snapshot.entries.count==puzzle.cellCount,
              zip(puzzle.givens,snapshot.entries).allSatisfy({$0==nil || $0==$1}),
              snapshot.entries.allSatisfy({$0.map(puzzle.symbols.contains) ?? true})
        else{return nil}
        return Self(puzzle:puzzle,entries:snapshot.entries)
    }
    var snapshot:Snapshot{.init(family:Self.family,recipeVersion:2,difficulty:puzzle.difficulty,seed:puzzle.seed,entries:entries)}
    var conflicts:Set<Int>{Rules.conflicts(in:puzzle,entries:entries)}
    var solved:Bool{entries==puzzle.solution.map(Optional.some)}
    var hasProgress:Bool{entries != puzzle.startEntries && !solved}
    var canUndo:Bool{!history.isEmpty && !solved}
    var filled:Int{entries.compactMap{$0}.count}
    var unused:[Int]{let used=Set(entries.compactMap{$0});return puzzle.symbols.filter{!used.contains($0)}}
    func editable(_ index:Int)->Bool {entries.indices.contains(index) && puzzle.givens[index]==nil && !solved}
    @discardableResult
    mutating func enter(_ value:Int?,at index:Int)->Bool{
        guard editable(index),value.map(puzzle.symbols.contains) ?? true,entries[index] != value else{return false}
        history.append(entries)
        if history.count>128{history.removeFirst()}
        entries[index]=value
        return true
    }
    mutating func restart(){entries=puzzle.startEntries;history=[]}
    @discardableResult
    mutating func undo()->Bool{
        guard canUndo,let last=history.popLast() else{return false}
        entries=last;return true
    }
}
