import Foundation
import PuzzleMechanics

/// One puzzle two Game Center friends both solve, carried as turn-based match
/// data. It holds the recipe, never a board or a solution, and everything in it
/// comes from another device, so it is checked before it is used. Friendly play
/// only: no score is ranked, published or rewarded.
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
    let creatorResult: Result
    private(set) var responder: String?
    private(set) var responderResult: Result?

    init(puzzle: LocalDailyPayload.Identity, creator: String, result: Result, id: UUID = UUID()) {
        self.id = id
        self.puzzle = puzzle
        self.creator = creator
        self.creatorResult = result
    }

    var isFinished: Bool { responderResult != nil }

    /// Solved beats unsolved, then the faster time. Nil while open or tied.
    var winner: String? {
        guard let responder, let other = responderResult else { return nil }
        if creatorResult.solved != other.solved { return creatorResult.solved ? creator : responder }
        if !other.solved || creatorResult.seconds == other.seconds { return nil }
        return creatorResult.seconds < other.seconds ? creator : responder
    }

    /// The friend's first answer stands.
    mutating func answer(_ result: Result, by player: String) throws {
        guard responderResult == nil, !player.isEmpty, player != creator,
              Self.secondsRange.contains(result.seconds) else { throw Problem.notAllowed }
        responder = player
        responderResult = result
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
        guard !value.creator.isEmpty, value.puzzle.family.dailySupported.contains(value.puzzle.difficulty),
              (value.responder == nil) == (value.responderResult == nil), value.responder != value.creator,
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

/// One timed, unaided attempt. The clock starts with the board and keeps
/// running while the screen is closed, so leaving never buys time. There are
/// no hints, because Leaves and purchases must not decide a comparison.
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
