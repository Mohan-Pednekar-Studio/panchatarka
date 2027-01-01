import PuzzleMechanics

/// Player actions remain family-specific. Daily slots have fixed difficulty,
/// accepted seed and identity; there is intentionally no new-game action.
enum LocalDailyMove: Equatable, Sendable {
    case squareEnter(index: Int, value: Int?)
    case knightEnter(index: Int, value: Int?)
    case loopSet(edge: Int, value: Bool?)
    case loopCycle(edge: Int)
    case hunt(from: Int, to: Int)
    case relay(pit: Int)
    case mill(point: Int)
    case leap(from: Int, to: Int)
    case bagh(from: Int, to: Int)
    case sow(pit: Int)
    case step(cell: Int)
    case undo
}

/// These are the existing real tactical engine transitions, not simulated UI
/// effects. Present them only after an exact candidate has been committed.
enum LocalDailyTransition: Equatable, Sendable {
    case hunt(HuntPracticeTransition)
    case relay(RelaySowingPracticeSession.Transition)
    case mill(MillPlacementSession.Transition)
}

enum LocalDailyFamilyState: Sendable {
    case magic(MagicSquareSession)
    case pandiagonal(PandiagonalSession)
    case hunt(HuntPracticeState)
    case loop(LoopPracticeState)
    case knight(KnightPracticeState)
    case relay(RelayPracticeState)
    case mill(MillPracticeState)

    static func restore(_ payload: LocalDailyPayload) -> Self? {
        switch payload {
        case .magic(let x): MagicSquareSession.restore(x).map(Self.magic)
        case .pandiagonal(let x): PandiagonalSession.restore(x).map(Self.pandiagonal)
        case .hunt(let x): HuntPracticeState.restore(x).map(Self.hunt)
        case .loop(let x): LoopPracticeState.restore(x).map(Self.loop)
        case .knight(let x): KnightPracticeState.restore(x).map(Self.knight)
        case .relay(let x): RelayPracticeState.restore(x).map(Self.relay)
        case .mill(let x): MillPracticeState.restore(x).map(Self.mill)
        }
    }

    var payload: LocalDailyPayload {
        switch self {
        case .magic(let x): .magic(x.snapshot)
        case .pandiagonal(let x): .pandiagonal(x.snapshot)
        case .hunt(let x): .hunt(x.snapshot)
        case .loop(let x): .loop(x.snapshot)
        case .knight(let x): .knight(x.snapshot)
        case .relay(let x): .relay(x.snapshot)
        case .mill(let x): .mill(x.snapshot)
        }
    }

    var canUndo: Bool {
        switch self {
        case .magic(let x): x.canUndo
        case .pandiagonal(let x): x.canUndo
        case .hunt(let x): x.canUndo
        case .loop(let x): x.canUndo
        case .knight(let x): x.canUndo
        case .relay(let x): x.canUndo
        case .mill(let x): x.canUndo
        }
    }

    var isComplete: Bool {
        switch self {
        case .magic(let x): x.solved
        case .pandiagonal(let x): x.solved
        case .hunt(let x): x.session.status == .won
        case .loop(let x): x.solved
        case .knight(let x): x.solved
        case .relay(let x): x.session.status == .won
        case .mill(let x): x.session.status == .won
        }
    }

    /// Use the existing pure state methods. A rejected move leaves the
    /// original committed value unchanged; no generation or saving here.
    func applying(_ move: LocalDailyMove) -> (Self, LocalDailyTransition?)? {
        if move == .undo { return undoing().map { ($0, nil) } }
        switch (self, move) {
        case (.magic(var x), .squareEnter(let i, let value)):
            guard x.enter(value, at: i) else { return nil }
            return (.magic(x), nil)
        case (.pandiagonal(var x), .squareEnter(let i, let value)):
            guard x.enter(value, at: i) else { return nil }
            return (.pandiagonal(x), nil)
        case (.knight(var x), .knightEnter(let i, let value)):
            guard x.enter(value, at: i) else { return nil }
            return (.knight(x), nil)
        case (.loop(var x), .loopSet(let edge, let value)):
            guard x.set(value, at: edge) else { return nil }
            return (.loop(x), nil)
        case (.loop(var x), .loopCycle(let edge)):
            guard x.cycle(at: edge) else { return nil }
            return (.loop(x), nil)
        case (.hunt(var x), .hunt(let from, let to)):
            guard let transition = x.play(from: from, to: to) else { return nil }
            return (.hunt(x), .hunt(transition))
        case (.relay(var x), .relay(let pit)):
            guard let transition = x.play(pit: pit) else { return nil }
            return (.relay(x), .relay(transition))
        case (.mill(var x), .mill(let point)):
            guard let transition = x.play(point: point) else { return nil }
            return (.mill(x), .mill(transition))
        default: return nil
        }
    }

    private func undoing() -> Self? {
        guard canUndo else { return nil }
        switch self {
        case .magic(var x): x.undo(); return .magic(x)
        case .pandiagonal(var x): x.undo(); return .pandiagonal(x)
        case .knight(var x): return x.undo() ? .knight(x) : nil
        case .loop(var x): return x.undo() ? .loop(x) : nil
        case .hunt(var x): return x.undo() ? .hunt(x) : nil
        case .relay(var x): return x.undo() ? .relay(x) : nil
        case .mill(var x): return x.undo() ? .mill(x) : nil
        }
    }
}

/// An uncommitted candidate. The renderable updated session and actual
/// transition are private until reconciled against an authoritative ready
/// state, so UI can keep displaying the previous committed board.
struct LocalDailyCandidate: Sendable {
    let baseToken: LocalDailySessionToken
    let board: LocalDailyBoard
    fileprivate let state: LocalDailyFamilyState
    fileprivate let transition: LocalDailyTransition?

    fileprivate init(baseToken: LocalDailySessionToken, board: LocalDailyBoard,
                     state: LocalDailyFamilyState, transition: LocalDailyTransition?) {
        self.baseToken = baseToken
        self.board = board
        self.state = state
        self.transition = transition
    }
}

/// Immutable committed presentation state. It accepts a coordinator's ready
/// session, checks the exact admission receipt and performs typed replay.
/// A move returns a candidate; it never persists or changes this value.
struct LocalDailyBoardAdapter: Sendable {
    enum Adoption: Sendable {
        /// Exact candidate is verifiably durable. Keep its transient undo
        /// history and optionally animate the actual returned transition.
        case kept(LocalDailyBoardAdapter, transition: LocalDailyTransition?)
        /// Conflict, another payload, or a non-advancing revision. Render the
        /// authoritative replay without attributing candidate animation.
        case reloaded(LocalDailyBoardAdapter)
        case unavailable
    }

    let token: LocalDailySessionToken
    let slot: LocalDailySlot
    let state: LocalDailyFamilyState

    private init(token: LocalDailySessionToken, slot: LocalDailySlot, state: LocalDailyFamilyState) {
        self.token = token
        self.slot = slot
        self.state = state
    }

    var board: LocalDailyBoard { .init(slot: slot, payload: state.payload) }
    var canUndo: Bool { state.canUndo }
    var isComplete: Bool { state.isComplete }

    static func restore(_ ready: LocalDailyReadySession, slot: LocalDailySlot) -> Self? {
        let admission = ready.token.admission
        guard ready.token.revision > 0,
              admission.version == LocalDailyPlan.version,
              admission.engineRevision == LocalDailyPlan.engineRevision,
              admission.receipts.count == LocalDailyPlan.puzzleCount,
              Set(admission.receipts.map(\.slot)).count == LocalDailyPlan.puzzleCount,
              Set(admission.receipts.map { $0.slot.family }).count == LocalDailyPlan.puzzleCount,
              ready.boards.count == LocalDailyPlan.puzzleCount,
              Set(ready.boards.map(\.slot)) == Set(admission.receipts.map(\.slot)),
              slot.version == admission.version, slot.day == admission.day,
              slot.difficulty == admission.difficulty,
              let receipt = admission.receipts.first(where: { $0.slot == slot }),
              receipt.accepted.family == slot.family, receipt.accepted.difficulty == slot.difficulty,
              let board = ready.boards.first(where: { $0.slot == slot }),
              board.payload.identity == receipt.accepted,
              let state = LocalDailyFamilyState.restore(board.payload),
              state.payload == board.payload else { return nil }
        return .init(token: ready.token, slot: slot, state: state)
    }

    func candidate(_ move: LocalDailyMove) -> LocalDailyCandidate? {
        guard !isComplete,
              let (next, transition) = state.applying(move),
              next.payload.identity == board.payload.identity,
              next.payload != board.payload else { return nil }
        return .init(baseToken: token, board: .init(slot: slot, payload: next.payload),
                     state: next, transition: transition)
    }

    /// Always validate the coordinator's current ready payload. Preserve
    /// candidate history only for an exact same-admission, higher committed
    /// revision and exact matching payload. Conflicts always reload.
    func reconcile(_ candidate: LocalDailyCandidate,
                   with result: LocalDailyCoordinator.RecordResult) -> Adoption {
        let current: LocalDailyReadySession
        let allowed: Bool
        switch result {
        case .saved(let ready), .unchanged(let ready): current = ready; allowed = true
        case .conflict(let ready): current = ready; allowed = false
        }
        guard candidate.baseToken == token, candidate.board.slot == slot,
              current.token.admission == token.admission,
              current.token.revision >= token.revision,
              let authoritative = Self.restore(current, slot: slot) else { return .unavailable }
        if allowed, current.token.revision > token.revision, authoritative.board == candidate.board {
            return .kept(.init(token: current.token, slot: slot, state: candidate.state),
                         transition: candidate.transition)
        }
        return .reloaded(authoritative)
    }
}
