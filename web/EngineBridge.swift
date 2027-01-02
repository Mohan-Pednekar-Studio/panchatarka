import Foundation
import PuzzleMechanics

// The web shell copies the existing Foundation-only native practice models
// into its generated Swift build directory. No rules, solver or answer is
// implemented in JavaScript. Browser saves contain only these models' snapshots.
enum WebFamily: String, Codable, CaseIterable { case magic, pandiagonal, hunt, loop, knight, relay, mill }

struct WebPracticeRequest: Decodable {
    let action: String
    let family: WebFamily?
    let difficulty: Difficulty?
    let seed: String?
    let snapshot: String?
    let index: Int?
    let value: Int?
    let from: Int?
    let to: Int?
}

struct WebEdge: Codable { let from: Int; let to: Int }
struct WebBoard: Codable {
    let family: WebFamily
    let difficulty: Difficulty
    let snapshot: String
    let status: String
    let canUndo: Bool
    var size: Int? = nil
    var entries: [Int?]? = nil
    var givens: [Int?]? = nil
    var symbols: [Int]? = nil
    var conflicts: [Int]? = nil
    var target: Int? = nil
    var clues: [Int?]? = nil
    var fixed: [Bool?]? = nil
    var links: [Bool?]? = nil
    var edges: [WebEdge]? = nil
    var player: [Int]? = nil
    var opponent: [Int]? = nil
    var legal: [Int]? = nil
    var moves: [WebEdge]? = nil
    var pits: [Int]? = nil
    var held: [Int]? = nil
    var collected: Int? = nil
    var remaining: Int? = nil
}
struct WebPracticeReply: Codable { var board: WebBoard? = nil; var error: String? = nil }

private enum WebPracticeState {
    case square(SquarePractice), hunt(HuntPracticeState), loop(LoopPracticeState)
    case knight(KnightPracticeState), relay(RelayPracticeState), mill(MillPracticeState)

    static func generate(_ family: WebFamily, _ band: Difficulty, _ seed: UInt64) -> Self? {
        switch family {
        case .magic: SquarePractice.generate(family:.magic,difficulty:band,seed:seed).map(Self.square)
        case .pandiagonal: SquarePractice.generate(family:.pandiagonal,difficulty:band,seed:seed).map(Self.square)
        case .hunt: HuntPracticeState.generate(difficulty:band,seed:seed).map(Self.hunt)
        case .loop: LoopPracticeState.generate(difficulty:band,seed:seed).map(Self.loop)
        case .knight: KnightPracticeState.generate(difficulty:band,seed:seed).map(Self.knight)
        case .relay: RelayPracticeState.generate(difficulty:band,seed:seed).map(Self.relay)
        case .mill: MillPracticeState.generate(difficulty:band,seed:seed).map(Self.mill)
        }
    }
    static func restore(_ family: WebFamily, _ data: Data) -> Self? {
        let decode = JSONDecoder()
        switch family {
        case .magic: return SquarePractice.restore(family:.magic,data:data).map(Self.square)
        case .pandiagonal: return SquarePractice.restore(family:.pandiagonal,data:data).map(Self.square)
        case .hunt: return (try? decode.decode(HuntPracticeState.Snapshot.self,from:data)).flatMap(HuntPracticeState.restore).map(Self.hunt)
        case .loop: return (try? decode.decode(LoopPracticeState.Snapshot.self,from:data)).flatMap(LoopPracticeState.restore).map(Self.loop)
        case .knight: return (try? decode.decode(KnightPracticeState.Snapshot.self,from:data)).flatMap(KnightPracticeState.restore).map(Self.knight)
        case .relay: return (try? decode.decode(RelayPracticeState.Snapshot.self,from:data)).flatMap(RelayPracticeState.restore).map(Self.relay)
        case .mill: return (try? decode.decode(MillPracticeState.Snapshot.self,from:data)).flatMap(MillPracticeState.restore).map(Self.mill)
        }
    }
    var family: WebFamily {
        switch self {
        case .square(let s): s.family == .magic ? .magic : .pandiagonal
        case .hunt: .hunt; case .loop: .loop; case .knight: .knight; case .relay: .relay; case .mill: .mill
        }
    }
    var band: Difficulty {
        switch self {
        case .square(let s): s.difficulty; case .hunt(let s): s.session.puzzle.difficulty
        case .loop(let s): s.puzzle.difficulty; case .knight(let s): s.puzzle.difficulty
        case .relay(let s): s.session.puzzle.difficulty; case .mill(let s): s.session.puzzle.difficulty
        }
    }
    var snapshot: Data? {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys]
        switch self {
        case .square(let s): return s.snapshotData()
        case .hunt(let s): return try? e.encode(s.snapshot)
        case .loop(let s): return try? e.encode(s.snapshot)
        case .knight(let s): return try? e.encode(s.snapshot)
        case .relay(let s): return try? e.encode(s.snapshot)
        case .mill(let s): return try? e.encode(s.snapshot)
        }
    }
    func board() -> WebBoard? {
        guard let snapshot else { return nil }
        let encoded = snapshot.base64EncodedString()
        switch self {
        case .square(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:s.solved ? "won":"playing",canUndo:s.canUndo,size:s.size,entries:s.entries,givens:s.givens,symbols:s.symbols,conflicts:s.conflicts.sorted(),target:s.magicTotal)
        case .knight(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:s.solved ? "won":"playing",canUndo:s.canUndo,size:s.puzzle.size,entries:s.entries,givens:s.puzzle.givens,symbols:s.puzzle.symbols,conflicts:s.conflicts.sorted())
        case .loop(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:s.solved ? "won":"playing",canUndo:s.canUndo,size:LoopPracticeGenerator.gridSize,clues:s.puzzle.clues,fixed:s.puzzle.fixed,links:s.links,edges:LoopPracticeGenerator.edges.map{.init(from:$0.from,to:$0.to)})
        case .hunt(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:s.session.status.rawValue,canUndo:s.canUndo,size:HuntPracticeGenerator.nodeCount,edges:HuntPracticeGenerator.links.map{.init(from:$0.from,to:$0.to)},player:s.session.board.hunters,opponent:s.session.board.herd,moves:s.session.legalMoves.compactMap{m in m.from.map{.init(from:$0,to:m.to)}},remaining:s.session.remainingHunterTurns)
        case .relay(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:String(describing:s.session.status),canUndo:s.canUndo,target:s.session.puzzle.target,legal:s.session.legalPits,pits:s.session.pits,held:s.session.held,collected:s.session.collected,remaining:s.session.turnsRemaining)
        case .mill(let s):
            return .init(family:family,difficulty:band,snapshot:encoded,status:String(describing:s.session.status),canUndo:s.canUndo,size:24,edges:MillPlacementGenerator.lines.flatMap{line -> [WebEdge] in guard line.count==3 else{return []};return [.init(from:line[0],to:line[1]),.init(from:line[1],to:line[2]),.init(from:line[0],to:line[2])]},player:s.session.player,opponent:s.session.defender,legal:s.session.legal,remaining:s.session.remaining)
        }
    }
    mutating func apply(_ r: WebPracticeRequest) -> Bool {
        switch (self,r.action) {
        // Reset the exact accepted puzzle, never generate from a fresh seed.
        case (.square(var s),"restart"): s.restart();self = .square(s);return true
        case (.knight(var s),"restart"): s.restart();self = .knight(s);return true
        case (.loop(var s),"restart"): s.restart();self = .loop(s);return true
        case (.hunt(var s),"restart"): s.restart();self = .hunt(s);return true
        case (.relay(var s),"restart"): s.restart();self = .relay(s);return true
        case (.mill(var s),"restart"): s.restart();self = .mill(s);return true
        case (.square(var s),"enter"):
            guard let index=r.index,s.enter(r.value,at:index) else{return false};self = .square(s);return true
        case (.square(var s),"undo"):
            guard s.canUndo else{return false};s.undo();self = .square(s);return true
        case (.knight(var s),"enter"):
            guard let index=r.index,s.enter(r.value,at:index) else{return false};self = .knight(s);return true
        case (.knight(var s),"undo"):
            guard s.undo() else{return false};self = .knight(s);return true
        case (.loop(var s),"cycle"):
            guard let index=r.index,s.cycle(at:index) else{return false};self = .loop(s);return true
        case (.loop(var s),"undo"):
            guard s.undo() else{return false};self = .loop(s);return true
        case (.hunt(var s),"move"):
            guard let from=r.from,let to=r.to,s.play(from:from,to:to) != nil else{return false};self = .hunt(s);return true
        case (.hunt(var s),"undo"):
            guard s.undo() else{return false};self = .hunt(s);return true
        case (.relay(var s),"play"):
            guard let index=r.index,s.play(pit:index) != nil else{return false};self = .relay(s);return true
        case (.relay(var s),"undo"):
            guard s.undo() else{return false};self = .relay(s);return true
        case (.mill(var s),"play"):
            guard let index=r.index,s.play(point:index) != nil else{return false};self = .mill(s);return true
        case (.mill(var s),"undo"):
            guard s.undo() else{return false};self = .mill(s);return true
        default:return false
        }
    }
}

// A single browser worker owns this value. Input-only saves are replayed with
// the exact engine; an invalid or cross-family saved record never becomes a new board.
final class WebPracticeEngine {
    private var state: WebPracticeState?
    func handle(_ text: String) -> String {
        let response = execute(text)
        let e=JSONEncoder(); e.outputFormatting=[.sortedKeys]
        return (try? e.encode(response)).flatMap{String(data:$0,encoding:.utf8)} ?? "{\"error\":\"Unavailable\"}"
    }
    private func execute(_ text: String) -> WebPracticeReply {
        guard text.utf8.count <= 32768, let request=try? JSONDecoder().decode(WebPracticeRequest.self,from:Data(text.utf8)) else{return .init(error:"Invalid request")}
        if request.action == "open" || request.action == "new" {
            guard let family=request.family,let difficulty=request.difficulty,publicPracticeBands[family]?.contains(difficulty)==true else{return .init(error:"Unsupported puzzle or difficulty")}
            let next:WebPracticeState?
            if request.action == "open",let raw=request.snapshot {
                guard raw.utf8.count <= 24000,let data=Data(base64Encoded:raw) else{return .init(error:"Saved practice cannot be opened")}
                next=WebPracticeState.restore(family,data)
            } else {
                guard let raw=request.seed,let seed=UInt64(raw),String(seed)==raw else{return .init(error:"Invalid seed")}
                next=WebPracticeState.generate(family,difficulty,seed)
            }
            guard let next,next.family==family,next.band==difficulty,let board=next.board() else{return .init(error:request.snapshot != nil ? "Saved practice cannot be opened":"Puzzle could not be prepared. Try again.")}
            state=next;return .init(board:board)
        }
        guard var candidate=state,request.family==candidate.family,request.difficulty==candidate.band,candidate.apply(request),let board=candidate.board() else{return .init(error:"Move unavailable")}
        state=candidate;return .init(board:board)
    }
}
