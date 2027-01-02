import Foundation
import PuzzleMechanics

// Internal browser practice uses the exact portable model used by native
// windowed targets. No puzzle-specific generator, solver or legality exists
// in this bridge; it projects public board geometry and routes player input.
private struct InternalRequest: Decodable {
    let action: String
    let family: PracticeFamily?
    let difficulty: Difficulty?
    let seed: String?
    let snapshot: String?
    let index: Int?
    let value: Int?
    let from: Int?
    let to: Int?
}

private struct InternalFamily: Encodable {
    let id: PracticeFamily
    let name: String
    let regional: String
    let description: String
    let searchAliases: [String]
    let categories: [String]
    let bands: [Difficulty]
}

private struct InternalBoard: Encodable {
    let family: PracticeFamily
    let difficulty: Difficulty
    let snapshot: String
    let status: String
    let canUndo: Bool
    let type: String
    var entries: [Int?]?
    var links: [Bool?]?
    var numeric: PracticeWireV2.Numeric?
    var square: PracticeWire.Square?
    var pyramid: PracticeWireV2.Pyramid?
    var loop: PracticeWire.Loop?
    var hunt: PracticeWire.Hunt?
    var leap: PracticeWireV2.Leap?
    var tiger: PracticeWireV2.Tiger?
    var relay: PracticeWireV2.Relay?
    var mill: PracticeWireV2.Mill?
    var seedCapture: PracticeWireV2.Seed?
    var maze: PracticeWireV2.Maze?
    var moves: [PracticeWireV2.Move]
    var legal: [Int]

    init?(_ model: PortableCataloguePractice) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let bytes = try? encoder.encode(model.record) else { return nil }
        family = model.family
        difficulty = model.band
        snapshot = bytes.base64EncodedString()
        status = model.board.solved ? "won" : model.board.failed ? "failed" : "playing"
        canUndo = model.canUndo
        moves = model.board.legalMoves
        legal = model.board.legalSteps
        if case .entries(let x) = model.input { entries = x }
        if case .links(let x) = model.input { links = x }
        switch model.board {
        case .numeric(let x): type = "numeric"; numeric = x
        case .square(let x): type = "square"; square = x
        case .pyramid(let x): type = "pyramid"; pyramid = x
        case .loop(let x): type = "loop"; loop = x
        case .hunt(let x): type = "hunt"; hunt = x
        case .leap(let x): type = "leap"; leap = x
        case .tiger(let x): type = "tiger"; tiger = x
        case .relay(let x): type = "relay"; relay = x
        case .mill(let x): type = "mill"; mill = x
        case .seed(let x): type = "seed"; seedCapture = x
        case .maze(let x): type = "maze"; maze = x
        }
    }
}

private struct InternalReply: Encodable {
    var board: InternalBoard?
    var catalogue: [InternalFamily]?
    var error: String?
}

/// Included only in isolated internal host/WASM products. Public web builds
/// compile the existing released bridge and never include this endpoint.
final class InternalCatalogueEngine {
    private var state: PortableCataloguePractice?

    func handle(_ text: String) -> String {
        let reply = execute(text)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return (try? encoder.encode(reply)).flatMap { String(data: $0, encoding: .utf8) }
            ?? "{\"error\":\"Unavailable\"}"
    }

    private func execute(_ text: String) -> InternalReply {
        guard text.utf8.count <= 32768,
              let request = try? JSONDecoder().decode(InternalRequest.self, from: Data(text.utf8))
        else { return .init(error: "Invalid request") }
        if request.action == "catalogue" {
            return .init(catalogue: PracticeFamily.available.compactMap { family in
                let bands = family.portableBands
                guard !bands.isEmpty else { return nil }
                return .init(id: family, name: family.name, regional: family.regionalName,
                             description: family.description, searchAliases: family.searchAliases,
                             categories: PracticeTrail.allCases.filter { $0.families.contains(family) }.map(\.name), bands: bands)
            })
        }
        guard let family = request.family, let band = request.difficulty,
              PracticeFamily.available.contains(family), family.portableBands.contains(band)
        else { return .init(error: "Unsupported puzzle or difficulty") }
        if request.action == "open" || request.action == "new" {
            let candidate: PortableCataloguePractice?
            if request.action == "open", let snapshot = request.snapshot {
                guard snapshot.utf8.count <= 24000, let data = Data(base64Encoded: snapshot),
                      let record = try? JSONDecoder().decode(PortableCatalogueRecord.self, from: data),
                      record.family == family, record.difficulty == band
                else { return .init(error: "Saved practice cannot be opened") }
                candidate = PortableCataloguePractice.restore(record)
            } else {
                guard let raw = request.seed, let root = UInt64(raw), String(root) == raw
                else { return .init(error: "Invalid seed") }
                candidate = PortableCataloguePractice.generate(family, band: band, root: root)
            }
            guard let candidate, let board = InternalBoard(candidate)
            else { return .init(error: request.snapshot == nil ? "Puzzle could not be prepared. Try again." : "Saved practice cannot be opened") }
            state = candidate
            return .init(board: board)
        }
        guard var candidate = state, candidate.family == family, candidate.band == band
        else { return .init(error: "Move unavailable") }
        let changed: Bool
        switch request.action {
        case "enter": changed = request.index.map { candidate.enter(request.value, at: $0) } ?? false
        case "cycle": changed = request.index.map { candidate.cycleLink($0) } ?? false
        case "move":
            if let from = request.from, let to = request.to { changed = candidate.move(from: from, to: to) }
            else { changed = false }
        case "play": changed = request.index.map { candidate.step($0) } ?? false
        case "undo": changed = candidate.undo()
        case "restart": changed = candidate.restart()
        default: changed = false
        }
        guard changed, let board = InternalBoard(candidate) else { return .init(error: "Move unavailable") }
        state = candidate
        return .init(board: board)
    }
}
