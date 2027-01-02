import Foundation
import PuzzleMechanics

/// Product identity only: all bands and transport semantics come from the
/// shared engine's capability inventory, never a second difficulty table.
extension PracticeFamily {
    var neutralPracticeID: String {
        switch self {
        case .magic: "magicSquare"
        case .pandiagonal: "pandiagonal"
        case .hunt: "huntGraph"
        case .loop: "loopTree"
        case .knight: "knightsTour"
        case .relay: "relaySowing"
        case .mill: "millPlacement"
        case .meru: "numberPyramid"
        case .pretwa: "pretwa"
        case .dashGuti: "dashGuti"
        case .terhuchu: "terhuchu"
        case .baghBandi: "tigerTrap"
        case .vaiLungThlan: "seedCapture"
        case .chakravyuha: "ringMaze"
        }
    }

    private var portableGeometry: (PracticeCapabilities.Renderer, PracticeCapabilities.Input) {
        switch self {
        case .magic, .pandiagonal, .knight: (.numberGrid, .entries)
        case .hunt, .pretwa, .dashGuti, .terhuchu, .baghBandi: (.graphMoves, .moves)
        case .loop: (.graphLinks, .links)
        case .relay, .vaiLungThlan: (.seedSowing, .inputs)
        case .mill: (.pointPlacement, .inputs)
        case .meru: (.numberPyramid, .entries)
        case .chakravyuha: (.ringPath, .inputs)
        }
    }

    /// The generated product manifest is the admission authority. The neutral
    /// descriptor can narrow a selection, never add an undeclared band.
    var declaredPracticeBands: [Difficulty] {
        Self.cataloguePublicBands[self] ?? Self.cataloguePreviewBands[self] ?? []
    }

    private func validatedCapability(in snapshot: PracticeCapabilities.Snapshot?) -> PracticeCapabilities.Family? {
        guard let snapshot, snapshot.schemaVersion == PracticeCapabilities.schemaVersion else { return nil }
        let matches = snapshot.families.filter { $0.id == neutralPracticeID }
        guard matches.count == 1, let capability = matches.first,
              capability.renderer == portableGeometry.0, capability.recipeVersion > 0,
              Set(capability.qualifiedBands).count == capability.qualifiedBands.count,
              !capability.routes.isEmpty,
              Set(capability.routes.map(\.schemaVersion)).count == capability.routes.count,
              capability.routes.allSatisfy({ route in
                  guard route.family == neutralPracticeID, route.input == portableGeometry.1,
                        !route.bands.isEmpty, Set(route.bands).count == route.bands.count else { return false }
                  switch route.schemaVersion {
                  case PracticeWire.schemaVersion:
                      return PracticeWire.Family(rawValue:route.family) != nil && route.recipeVersion == PracticeWire.recipeVersion
                  case PracticeWireV2.schemaVersion:
                      return PracticeWireV2.Family(rawValue:route.family)?.recipeVersion == route.recipeVersion
                  default: return false
                  }
              })
        else { return nil }
        return capability
    }

    func portableBands(in snapshot: PracticeCapabilities.Snapshot?) -> [Difficulty] {
        guard let capability = validatedCapability(in: snapshot) else { return [] }
        return declaredPracticeBands.filter { band in
            capability.qualifiedBands.contains(band) && capability.routes.contains { $0.bands.contains(band) }
        }
    }

    var portableBands: [Difficulty] { portableBands(in: PracticeCapabilities.snapshot()) }

    func phonePreviewBands(nativeBands: [Difficulty], in snapshot: PracticeCapabilities.Snapshot? = PracticeCapabilities.snapshot()) -> [Difficulty] {
        guard Self.internalPreview.contains(self), Self.available.contains(self) else { return [] }
        return portableBands(in: snapshot).filter(nativeBands.contains)
    }

    func portableRoute(_ band: Difficulty, in snapshot: PracticeCapabilities.Snapshot? = PracticeCapabilities.snapshot()) -> PracticeCapabilities.WireRoute? {
        guard declaredPracticeBands.contains(band), let capability = validatedCapability(in: snapshot),
              capability.qualifiedBands.contains(band) else { return nil }
        // Prefer legacy route when present to retain its exact seed recipe.
        return capability.routes.first { $0.bands.contains(band) }
    }
}

/// Only player input is stored. These local practice records intentionally
/// never enter phone saves, daily rewards, rankings or cloud sync.
enum PortableCatalogueInput: Codable, Equatable, Sendable {
    case entries([Int?])
    case links([Bool?])
    case moves([PracticeWireV2.Move])
    case steps([Int])

    var kind: PracticeCapabilities.Input {
        switch self {
        case .entries: .entries
        case .links: .links
        case .moves: .moves
        case .steps: .inputs
        }
    }
}

struct PortableCatalogueRecord: Codable, Equatable, Sendable {
    let version: Int
    let family: PracticeFamily
    let difficulty: Difficulty
    let schema: Int
    let recipe: Int
    let seed: String
    let input: PortableCatalogueInput
}

/// All board geometry and legality are obtained from actual engine replies.
/// The same portable host and native controls serve Mac/TV/Vision/Watch.
enum PortableCatalogueBoard: Equatable, Sendable {
    case numeric(PracticeWireV2.Numeric)
    case square(PracticeWire.Square)
    case pyramid(PracticeWireV2.Pyramid)
    case loop(PracticeWire.Loop)
    case hunt(PracticeWire.Hunt)
    case leap(PracticeWireV2.Leap)
    case tiger(PracticeWireV2.Tiger)
    case relay(PracticeWireV2.Relay)
    case mill(PracticeWireV2.Mill)
    case seed(PracticeWireV2.Seed)
    case maze(PracticeWireV2.Maze)

    var initialInput: PortableCatalogueInput {
        switch self {
        case .numeric(let x): .entries(x.givens)
        case .square(let x): .entries(x.givens)
        case .pyramid(let x): .entries(x.givens)
        case .loop(let x): .links(x.fixed)
        case .hunt,.leap,.tiger: .moves([])
        case .relay,.mill,.seed,.maze: .steps([])
        }
    }

    private var status: String? {
        switch self {
        case .hunt(let x): x.status
        case .leap(let x): x.status
        case .tiger(let x): x.status
        case .relay(let x): x.status
        case .mill(let x): x.status
        case .seed(let x): x.status
        default: nil
        }
    }

    var solved: Bool {
        switch self {
        case .numeric(let x): x.solved
        case .square(let x): x.solved
        case .pyramid(let x): x.solved
        case .loop(let x): x.solved
        case .maze(let x): x.solved
        default: status == "won"
        }
    }

    var failed: Bool { status == "failed" }

    var legalMoves: [PracticeWireV2.Move] {
        switch self {
        case .hunt(let x): x.legalMoves.map { .init(from:$0.from,to:$0.to) }
        case .leap(let x): x.legal
        case .tiger(let x): x.legal
        default: []
        }
    }

    var legalSteps: [Int] {
        switch self {
        case .relay(let x): x.legalPits
        case .mill(let x): x.legal
        case .seed(let x): x.legalPits
        case .maze(let x): x.legal
        default: []
        }
    }

    var entriesGeometry: (givens: [Int?], symbols: [Int])? {
        switch self {
        case .numeric(let x): (x.givens,x.symbols)
        case .square(let x): (x.givens,Array(1...(x.size*x.size)))
        case .pyramid(let x): (x.givens,Array(1...x.maximumValue))
        default: nil
        }
    }
}

/// Public-coordinate presentation shared by the portable target and host tests.
enum PortableGraphPresentation {
    static func scaled(_ raw: [[Int]], scale: Int, side: CGFloat) -> [CGPoint] {
        guard scale > 0, side >= 60, raw.allSatisfy({ $0.count == 2 && $0.allSatisfy { (-scale...scale).contains($0) } })
        else { return [] }
        let center = side / 2, radius = center - 30
        return raw.map { CGPoint(x: center + CGFloat($0[0]) * radius / CGFloat(scale),
                                 y: center + CGFloat($0[1]) * radius / CGFloat(scale)) }
    }

    static func ringFrames(_ rings:[Int],scale:Int,side:CGFloat)->[CGRect] {
        guard scale>0,side>=60,rings.allSatisfy({(1...scale).contains($0)}) else{return []}
        let center=side/2, radius=center-30
        return rings.map { ring in
            let r=CGFloat(ring)*radius/CGFloat(scale)
            return CGRect(x:center-r,y:center-r,width:2*r,height:2*r)
        }
    }

    static func occupiedGoats(_ counts: [Int]) -> [Int:Int] {
        Dictionary(uniqueKeysWithValues: counts.enumerated().compactMap { index, count in
            count > 0 ? (index, count) : nil
        })
    }
}

struct PortableCataloguePractice: Sendable {
    static let recordVersion = 1
    let family: PracticeFamily
    let band: Difficulty
    let route: PracticeCapabilities.WireRoute
    let seed: String
    private(set) var input: PortableCatalogueInput
    private(set) var board: PortableCatalogueBoard
    private var history: [PortableCatalogueInput] = []
    private let start: PortableCatalogueInput

    var record: PortableCatalogueRecord {
        .init(version:Self.recordVersion,family:family,difficulty:band,schema:route.schemaVersion,
              recipe:route.recipeVersion,seed:seed,input:input)
    }
    var hasProgress: Bool { input != start }
    var canUndo: Bool { !board.solved && (!history.isEmpty || replayUndo != nil) }
    var saveKey: String { Self.saveKey(family) }
    static func saveKey(_ family: PracticeFamily) -> String { "panchatarka.portable.full.\(family.rawValue).v1" }

    private init(family:PracticeFamily,band:Difficulty,route:PracticeCapabilities.WireRoute,
                 seed:String,input:PortableCatalogueInput,board:PortableCatalogueBoard,start:PortableCatalogueInput) {
        self.family=family;self.band=band;self.route=route;self.seed=seed
        self.input=input;self.board=board;self.start=start
    }

    private static func response(family:PracticeFamily,route:PracticeCapabilities.WireRoute,
                                 band:Difficulty,seed:String,input:PortableCatalogueInput?) -> (String,PortableCatalogueBoard)? {
        if let input, input.kind != route.input { return nil }
        if route.schemaVersion == 1, let f=PracticeWire.Family(rawValue:route.family) {
            let entries:[Int?]?, links:[Bool?]?, moves:[PracticeWire.Move]?
            if case .entries(let x)=input { entries=x } else { entries=nil }
            if case .links(let x)=input { links=x } else { links=nil }
            if case .moves(let x)=input { moves=x.map{.init(from:$0.from,to:$0.to)} } else { moves=nil }
            let r=PracticeWire.execute(.init(family:f,operation:input == nil ? .generate : .evaluate,
                  recipeVersion:route.recipeVersion,difficulty:band,seed:seed,entries:entries,links:links,moves:moves))
            guard r.error==nil,r.family==f,r.difficulty==band,r.recipeVersion==route.recipeVersion,let accepted=r.seed,
                  input==nil || accepted==seed else { return nil }
            if let x=r.square { return (accepted,.square(x)) }
            if let x=r.loop { return (accepted,.loop(x)) }
            if let x=r.hunt { return (accepted,.hunt(x)) }
            return nil
        }
        guard route.schemaVersion==2, let f=PracticeWireV2.Family(rawValue:route.family) else { return nil }
        let entries:[Int?]?, moves:[PracticeWireV2.Move]?, steps:[Int]?
        if case .entries(let x)=input { entries=x } else { entries=nil }
        if case .moves(let x)=input { moves=x } else { moves=nil }
        if case .steps(let x)=input { steps=x } else { steps=nil }
        let r=PracticeWireV2.execute(.init(family:f,operation:input == nil ? .generate : .evaluate,
              recipeVersion:route.recipeVersion,difficulty:band,seed:seed,entries:entries,inputs:steps,moves:moves))
        guard r.error==nil,r.family==f,r.difficulty==band,r.recipeVersion==route.recipeVersion,let accepted=r.seed,
              input==nil || accepted==seed else { return nil }
        if let x=r.numeric { return (accepted,.numeric(x)) }
        if let x=r.square { return (accepted,.square(x)) }
        if let x=r.pyramid { return (accepted,.pyramid(x)) }
        if let x=r.hunt { return (accepted,.hunt(x)) }
        if let x=r.leap { return (accepted,.leap(x)) }
        if let x=r.tiger { return (accepted,.tiger(x)) }
        if let x=r.relay { return (accepted,.relay(x)) }
        if let x=r.mill { return (accepted,.mill(x)) }
        if let x=r.seedCapture { return (accepted,.seed(x)) }
        if let x=r.maze { return (accepted,.maze(x)) }
        return nil
    }

    static func generate(_ family: PracticeFamily, band:Difficulty, root:UInt64) -> Self? {
        guard PracticeFamily.available.contains(family),let route=family.portableRoute(band) else { return nil }
        // Historical V1 routes require a precise accepted seed, so try a
        // bounded series of roots on the background generation executor.
        for attempt in 0..<16 {
            guard !Task.isCancelled else { return nil }
            guard let (seed,board)=response(family:family,route:route,band:band,seed:String(root &+ UInt64(attempt)),input:nil)
            else { continue }
            let start=board.initialInput
            guard start.kind==route.input,!board.solved else { continue }
            return .init(family:family,band:band,route:route,seed:seed,input:start,board:board,start:start)
        }
        return nil
    }

    static func restore(_ record:PortableCatalogueRecord) -> Self? {
        guard record.version==recordVersion, PracticeFamily.available.contains(record.family),
              let route=record.family.portableRoute(record.difficulty),route.schemaVersion==record.schema,
              route.recipeVersion==record.recipe,record.input.kind==route.input,
              let seed=UInt64(record.seed),String(seed)==record.seed,
              let (accepted,board)=response(family:record.family,route:route,band:record.difficulty,seed:record.seed,input:record.input),
              accepted==record.seed else { return nil }
        let start=board.initialInput
        return .init(family:record.family,band:record.difficulty,route:route,seed:accepted,input:record.input,board:board,start:start)
    }

    private mutating func replace(_ next:PortableCatalogueInput, remember:Bool) -> Bool {
        guard next != input, next.kind==route.input,
              let (_,view)=Self.response(family:family,route:route,band:band,seed:seed,input:next) else { return false }
        if remember {
            history.append(input)
            if history.count>128 { history.removeFirst() }
        }
        input=next;board=view
        return true
    }

    mutating func enter(_ value:Int?, at index:Int) -> Bool {
        guard !board.solved, case .entries(var entries)=input,entries.indices.contains(index),
              let geometry=board.entriesGeometry,geometry.givens[index]==nil,
              value.map(geometry.symbols.contains) ?? true else { return false }
        entries[index]=value
        return replace(.entries(entries),remember:true)
    }
    mutating func cycleLink(_ index:Int) -> Bool {
        guard !board.solved,case .loop(let x)=board,case .links(var links)=input,
              links.indices.contains(index),x.fixed[index]==nil else { return false }
        links[index]=links[index]==nil ? true : links[index]==true ? false : nil
        return replace(.links(links),remember:true)
    }
    mutating func move(from:Int,to:Int) -> Bool {
        let action=PracticeWireV2.Move(from:from,to:to)
        guard !board.solved,!board.failed,case .moves(var previous)=input,
              board.legalMoves.contains(action) else { return false }
        previous.append(action)
        return replace(.moves(previous),remember:true)
    }
    mutating func step(_ value:Int) -> Bool {
        guard !board.solved,!board.failed,case .steps(var previous)=input,board.legalSteps.contains(value)
        else { return false }
        // The Ring Maze wire expects a simple path, not a tap history.
        // Its public path includes the entrance; selecting the preceding
        // cell removes the last player input, even when returning to entrance.
        if case .maze(let maze)=board, maze.path.count>=2, maze.path[maze.path.count-2]==value {
            guard !previous.isEmpty else { return false }
            previous.removeLast()
        } else {
            previous.append(value)
        }
        return replace(.steps(previous),remember:true)
    }
    private var replayUndo: PortableCatalogueInput? {
        switch input {
        case .moves(let x): x.isEmpty ? nil : .moves(Array(x.dropLast()))
        case .steps(let x): x.isEmpty ? nil : .steps(Array(x.dropLast()))
        default: nil
        }
    }
    mutating func undo() -> Bool {
        guard !board.solved,let next=history.last ?? replayUndo,replace(next,remember:false) else { return false }
        if !history.isEmpty { history.removeLast() }
        return true
    }
    mutating func restart() -> Bool {
        // Returning to the original inputs via Erase or backtracking can
        // leave undo history. Restart must still clear it (and be idempotent
        // on a fresh board), without replacing or regenerating the puzzle.
        guard input == start || replace(start,remember:false) else { return false }
        history=[]
        return true
    }
}
