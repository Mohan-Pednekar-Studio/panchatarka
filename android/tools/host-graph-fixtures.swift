import Foundation
import PuzzleMechanics

// Test-only ground truth from the same reviewed engine; no fixture answers
// are copied into the Android product. Exercise the typed engine and wire.
let encoder = JSONEncoder()
func wire(_ request: PracticeWire.Request) throws -> String {
    PracticeWire.handle(try encoder.encode(request)).base64EncodedString()
}
for level in [Difficulty.beginner, .easy] {
    let loop = (UInt64(1)...256).lazy.compactMap {
        LoopPracticeGenerator.replay(recipeVersion: 1, difficulty: level, seed: $0)
    }.first!
    precondition(loop.fixed.count == 12 && loop.fixed.contains(nil))
    let loopRequest = PracticeWire.Request(family: .loopTree, operation: .generate,
        difficulty: level, seed: String(loop.seed))
    let emptyLoop = PracticeWire.Request(family: .loopTree, operation: .evaluate,
        difficulty: level, seed: String(loop.seed), links: loop.fixed)
    precondition(PracticeWire.execute(loopRequest) == PracticeWire.execute(emptyLoop))
    var invalid = loop.fixed
    let lockedIndex = invalid.firstIndex(where: { $0 != nil })!
    invalid[lockedIndex] = !invalid[lockedIndex]!
    let invalidLoop = PracticeWire.Request(family: .loopTree, operation: .evaluate,
        difficulty: level, seed: String(loop.seed), links: invalid)
    precondition(PracticeWire.execute(invalidLoop).error == .invalidInput)
    // A test-only oracle enumerates finite inputs by asking the actual engine,
    // not a replicated puzzle rule or runtime solver.
    let solved = (0..<(1 << loop.fixed.count)).lazy.map { mask in
        loop.fixed.indices.map { Optional((mask & (1 << $0)) != 0) }
    }.first(where: loop.isSolved)!
    let solvedLoop = PracticeWire.Request(family: .loopTree, operation: .evaluate,
        difficulty: level, seed: String(loop.seed), links: solved)
    precondition(PracticeWire.execute(solvedLoop).loop?.solved == true)
    func links(_ values: [Bool?]) -> String {
        values.map { $0.map { $0 ? "1" : "0" } ?? "-" }.joined(separator: ",")
    }
    print(["loop", level.rawValue, String(loop.seed), links(loop.fixed), links(solved),
           links(invalid), try wire(loopRequest), try wire(solvedLoop)].joined(separator: "\t"))
    let hunt = (UInt64(1)...256).lazy.compactMap {
        HuntPracticeGenerator.replay(recipeVersion: 1, difficulty: level, seed: $0)
    }.first!
    var session = HuntPracticeSession(puzzle: hunt)
    let huntRequest = PracticeWire.Request(family: .huntGraph, operation: .generate,
        difficulty: level, seed: String(hunt.seed))
    let move = session.legalMoves.first { $0.from != nil }!
    let from = move.from!
    precondition(session.play(from: from, to: move.to) != nil)
    let evaluate = PracticeWire.Request(family: .huntGraph, operation: .evaluate,
        difficulty: level, seed: String(hunt.seed), moves: [.init(from: from, to: move.to)])
    let result = PracticeWire.execute(evaluate)
    precondition(result.hunt?.hunters == session.board.hunters)
    precondition(result.hunt?.herd == session.board.herd)
    precondition(result.hunt?.status == session.status.rawValue)
    precondition(result.hunt?.remainingTurns == session.remainingHunterTurns)
    print(["hunt", level.rawValue, String(hunt.seed), String(from), String(move.to),
           try wire(huntRequest), try wire(evaluate)].joined(separator: "\t"))
}
