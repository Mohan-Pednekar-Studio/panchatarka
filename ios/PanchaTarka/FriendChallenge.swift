import Foundation
import PuzzleMechanics

/// One puzzle two Game Center friends both solve, carried as turn-based match
/// data. It holds the recipe, never a board or a solution, and everything in it
/// comes from another device, so it is checked before it is used. Friendly play
/// only: no score is ranked, published or rewarded.
///
/// The match is the record of both attempts: each start is written before the
/// board is shown, so another device or a reinstall cannot restart a clock.
struct FriendChallenge: Codable, Equatable, Sendable, Identifiable {
    struct Result: Codable, Equatable, Sendable {
        let seconds: Int
        let solved: Bool
    }

    enum Problem: Error, Equatable {
        case tooLarge, unreadable, otherVersion, notAllowed
    }

    static let formatVersion = 1
    static let maxBytes = 4096
    /// Times from another device outside a week are refused.
    static let secondsRange = 0...604_800

    private(set) var version = FriendChallenge.formatVersion
    /// Boards are only comparable when both devices generate with one engine.
    private(set) var engineRevision = LocalDailyPlan.engineRevision
    let id: UUID
    let puzzle: LocalDailyPayload.Identity
    let creator: String
    /// The friend the creator picked.
    let invitee: String
    let creatorStarted: Date
    private(set) var creatorResult: Result?
    private(set) var responder: String?
    private(set) var responderStarted: Date?
    private(set) var responderResult: Result?

    init(puzzle: LocalDailyPayload.Identity, creator: String, invitee: String, started: Date, id: UUID = UUID()) {
        self.id = id
        self.puzzle = puzzle
        self.creator = creator
        self.invitee = invitee
        self.creatorStarted = started
    }

    var isFinished: Bool { responderResult != nil }

    func started(by player: String) -> Date? {
        player == creator ? creatorStarted : player == responder ? responderStarted : nil
    }

    func result(of player: String) -> Result? {
        player == creator ? creatorResult : player == responder ? responderResult : nil
    }

    /// Solved beats unsolved, then the faster time. Nil while open or tied.
    var winner: String? {
        guard let responder, let first = creatorResult, let other = responderResult else { return nil }
        if first.solved != other.solved { return first.solved ? creator : responder }
        if !other.solved || first.seconds == other.seconds { return nil }
        return first.seconds < other.seconds ? creator : responder
    }

    /// The other player the challenge names.
    func counterpart(of player: String) -> String { player == creator ? invitee : creator }

    /// Whether the match is between exactly the two players named here, with me
    /// as one of them. `participants` are the match's player IDs; a slot Game
    /// Center has not resolved is nil, accepted only for my own challenge while
    /// the friend has not started it.
    func admits(local: String, participants: [String?]) -> Bool {
        guard participants.count == 2, local == creator || local == invitee,
              let mine = participants.firstIndex(of: local) else { return false }
        let other = participants[1 - mine]
        return other == counterpart(of: local) || (other == nil && local == creator && responder == nil)
    }

    /// Stamps the friend's one attempt. The first start stands.
    mutating func begin(by player: String, at date: Date) throws {
        guard creatorResult != nil, player == invitee else { throw Problem.notAllowed }
        guard responder == nil else { return }
        responder = player
        responderStarted = date
    }

    /// Each player's first result stands.
    mutating func record(_ result: Result, by player: String) throws {
        guard Self.secondsRange.contains(result.seconds) else { throw Problem.notAllowed }
        if player == creator, creatorResult == nil {
            creatorResult = result
        } else if player == responder, responderResult == nil {
            responderResult = result
        } else {
            throw Problem.notAllowed
        }
    }

    func encoded() throws -> Data {
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.maxBytes else { throw Problem.tooLarge }
        return data
    }

    static func decode(_ data: Data) throws -> FriendChallenge {
        guard data.count <= maxBytes else { throw Problem.tooLarge }
        guard let value = try? JSONDecoder().decode(FriendChallenge.self, from: data) else { throw Problem.unreadable }
        guard value.version == formatVersion,
              value.engineRevision == LocalDailyPlan.engineRevision else { throw Problem.otherVersion }
        guard !value.creator.isEmpty, !value.invitee.isEmpty, value.invitee != value.creator,
              value.puzzle.family.dailySupported.contains(value.puzzle.difficulty),
              (value.responder == nil) == (value.responderStarted == nil),
              value.responder == nil || value.responder == value.invitee,
              value.responder == nil || value.creatorResult != nil,
              value.responderResult == nil || value.responder != nil,
              [value.creatorResult, value.responderResult].allSatisfy({ $0.map { secondsRange.contains($0.seconds) } ?? true })
        else { throw Problem.unreadable }
        return value
    }
}

extension LocalDailyPayload.Identity {
    /// The unsolved board for this recipe, or nil if this app builds another
    /// one. Slow for some families: call off the main actor.
    func board() -> LocalDailyPayload? {
        guard family.dailySupported.contains(difficulty),
              let payload = LocalDailyPayload.generate(family: family, difficulty: difficulty, seed: seed),
              payload.identity == self else { return nil }
        return payload
    }
}

/// One timed, unaided attempt. The clock runs from the start recorded in the
/// match, even while the screen is closed. There are no hints, because Leaves
/// and purchases must not decide a comparison.
struct FriendRun: Sendable {
    struct Saved: Codable, Equatable, Sendable {
        let started: Date
        let payload: LocalDailyPayload
        let result: FriendChallenge.Result?
    }

    let started: Date
    private(set) var state: LocalDailyFamilyState
    private(set) var result: FriendChallenge.Result?
    /// Bumps on every accepted move, for the shared board views.
    private(set) var revision: UInt64 = 1

    init?(board: LocalDailyPayload, started: Date) {
        guard let state = LocalDailyFamilyState.restore(board), !state.isComplete else { return nil }
        self.started = started
        self.state = state
    }

    var identity: LocalDailyPayload.Identity { state.payload.identity }
    var saved: Saved { .init(started: started, payload: state.payload, result: result) }

    static func restore(_ saved: Saved) -> Self? {
        guard let state = LocalDailyFamilyState.restore(saved.payload),
              saved.result.map({ FriendChallenge.secondsRange.contains($0.seconds) }) ?? true,
              saved.result?.solved != true || state.isComplete else { return nil }
        var run = Self(started: saved.started, state: state)
        run.result = saved.result
        // Solved but the app stopped before the time was written.
        if run.result == nil, state.isComplete { run.finish(solved: true, at: Date()) }
        return run
    }

    /// This device's moves, if they belong to the match's recipe and start;
    /// otherwise the untouched board on the same clock.
    static func resume(_ saved: Saved?, board: LocalDailyPayload, started: Date) -> Self? {
        if let saved, saved.payload.identity == board.identity,
           abs(saved.started.timeIntervalSince(started)) < 1, let run = restore(saved) {
            return run
        }
        return Self(board: board, started: started)
    }

    private init(started: Date, state: LocalDailyFamilyState) {
        self.started = started
        self.state = state
    }

    func elapsed(at now: Date) -> Int {
        let seconds = now.timeIntervalSince(started).rounded()
        guard seconds.isFinite else { return 0 }
        return Int(min(Double(FriendChallenge.secondsRange.upperBound), max(0, seconds)))
    }

    @discardableResult
    mutating func play(_ move: LocalDailyMove, at now: Date) -> Bool {
        guard result == nil, let (next, _) = state.applying(move) else { return false }
        state = next
        revision &+= 1
        if next.isComplete { finish(solved: true, at: now) }
        return true
    }

    mutating func giveUp(at now: Date) {
        guard result == nil else { return }
        finish(solved: false, at: now)
    }

    private mutating func finish(solved: Bool, at now: Date) {
        result = .init(seconds: elapsed(at: now), solved: solved)
    }
}
