import Foundation
import PuzzleMechanics

/// Local-only daily policy. The caller supplies its persisted, pinned civil
/// timezone (not the current device timezone) and an explicit date. No clock,
/// account, server, leaderboard, rewards, or existing practice saves are read.
struct LocalDailyCalendar: Sendable {
    let timeZoneID: String
    init?(timeZoneID: String) {
        guard TimeZone(identifier: timeZoneID) != nil else { return nil }
        self.timeZoneID = timeZoneID
    }

    func day(at date: Date) -> LocalDailyDay? {
        guard date.timeIntervalSinceReferenceDate.isFinite,
              let zone = TimeZone(identifier: timeZoneID) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let parts = calendar.dateComponents([.era, .year, .month, .day], from: date)
        guard parts.era == 1, let year = parts.year, (1...9999).contains(year),
              let month = parts.month, let day = parts.day else { return nil }
        return LocalDailyDay(year: year, month: month, day: day, timeZoneID: timeZoneID)
    }
}

struct LocalDailyDay: Codable, Hashable, Sendable {
    let year: Int
    let month: Int
    let day: Int
    let timeZoneID: String

    // Same civil date in any pinned timezone yields the same puzzle slate.
    // Zone remains in the identity used to accept progress and reject swaps.
    fileprivate var civilKey: String { "\(year)-\(month)-\(day)" }
}

struct LocalDailySlot: Codable, Hashable, Sendable {
    let version: Int
    let day: LocalDailyDay
    let difficulty: Difficulty
    let family: PracticeFamily
    let ordinal: Int
    let requestedSeed: UInt64
}

extension PracticeFamily {
    /// Uses each actual consumer's supported bands. No new labels, no
    /// reinterpretation of puzzle size, duration, or an engine proof's ceiling.
    var dailySupported: [Difficulty] {
        switch self {
        case .magic: MagicSquareSession.supported
        case .pandiagonal: PandiagonalSession.supported
        case .hunt: HuntPracticeGenerator.supportedDifficulties
        case .loop: LoopPracticeGenerator.supportedDifficulties
        case .knight: KnightPracticeState.supported
        case .relay: RelaySowingPracticeGenerator.supportedDifficulties
        case .mill: MillPlacementGenerator.supportedDifficulties
        case .meru, .pretwa, .dashGuti, .terhuchu, .baghBandi, .vaiLungThlan, .chakravyuha: []  // Not in the frozen v1 daily list.
        }
    }
}

struct LocalDailyPlan: Sendable {
    static let version = 1
    static let puzzleCount = 5
    // The engine revision saved days are admitted with. It stays put while a
    // newer package pin leaves every daily v1 generator unchanged; change it
    // only with an explicit daily version migration.
    static let engineRevision = "66ffb9317d118028d5984c42f2714383a89c3950"
    // Version 1 intentionally freezes the admitted family list: adding a
    // family, changing calibration or modifying generation requires a reviewed
    // version migration rather than silently replacing previously offered days.
    static let familiesV1: [PracticeFamily] = [.magic, .pandiagonal, .hunt, .loop, .knight, .relay, .mill]
    let day: LocalDailyDay
    let difficulty: Difficulty
    let slots: [LocalDailySlot]

    var storageKey: String {
        "\(LocalDailyProgress.namespace)|\(day.civilKey)|\(day.timeZoneID)|\(difficulty.rawValue)"
    }

    private init(day: LocalDailyDay, difficulty: Difficulty, slots: [LocalDailySlot]) {
        self.day = day
        self.difficulty = difficulty
        self.slots = slots
    }

    // FNV-1a over exact UTF-8 domain-separated strings. Swift Hasher is
    // randomized between processes and must never be used for daily boards.
    private static func stableHash(_ key: String) -> UInt64 {
        var value = key.utf8.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 }
        // Mix high bits too; similar family names should not keep a similar
        // rank just because the civil-day prefix is shared.
        value = (value ^ (value >> 30)) &* 0xbf58476d1ce4e5b9
        value = (value ^ (value >> 27)) &* 0x94d049bb133111eb
        return value ^ (value >> 31)
    }

    /// A band must have five distinct eligible families. Hard and Expert have
    /// fewer; return unavailable, not easier substitute puzzles.
    static func make(at date: Date, calendar: LocalDailyCalendar, difficulty: Difficulty) -> Self? {
        guard let day = calendar.day(at: date) else { return nil }
        let eligible = familiesV1.filter { $0.dailySupported.contains(difficulty) }
        guard eligible.count >= puzzleCount else { return nil }
        let prefix = "panchatarka.local-daily.v\(version)|\(day.civilKey)|\(difficulty.rawValue)"
        let ordered = eligible.sorted { a, b in
            let left = stableHash(prefix + "|rank|" + a.rawValue)
            let right = stableHash(prefix + "|rank|" + b.rawValue)
            return left == right ? a.rawValue < b.rawValue : left < right
        }
        let slots = ordered.prefix(puzzleCount).enumerated().map { ordinal, family in
            let seed = stableHash(prefix + "|board|" + family.rawValue + "|" + String(ordinal))
            return LocalDailySlot(version: version, day: day, difficulty: difficulty,
                                  family: family, ordinal: ordinal, requestedSeed: seed)
        }
        return Self(day: day, difficulty: difficulty, slots: slots)
    }
}

/// Typed player data for each family. No completion flags are serialized.
/// A recipe can advance beyond the requested seed, so only the actual
/// engine-accepted seed/recipe can be recorded for the selected daily slot.
enum LocalDailyPayload: Codable, Equatable, Sendable {
    case magic(MagicSquareSession.Snapshot)
    case pandiagonal(PandiagonalSession.Snapshot)
    case hunt(HuntPracticeState.Snapshot)
    case loop(LoopPracticeState.Snapshot)
    case knight(KnightPracticeState.Snapshot)
    case relay(RelayPracticeState.Snapshot)
    case mill(MillPracticeState.Snapshot)

    struct Identity: Codable, Equatable, Sendable {
        let family: PracticeFamily
        let recipe: Int
        let difficulty: Difficulty
        let seed: UInt64
    }

    var identity: Identity {
        switch self {
        case .magic(let x): .init(family: .magic, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .pandiagonal(let x): .init(family: .pandiagonal, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .hunt(let x): .init(family: .hunt, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .loop(let x): .init(family: .loop, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .knight(let x): .init(family: .knight, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .relay(let x): .init(family: .relay, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        case .mill(let x): .init(family: .mill, recipe: x.recipeVersion, difficulty: x.difficulty, seed: x.seed)
        }
    }

    static func generate(family: PracticeFamily, difficulty d: Difficulty, seed s: UInt64) -> Self? {
        switch family {
        case .magic: MagicSquareSession.generate(difficulty: d, seed: s).map { .magic($0.snapshot) }
        case .pandiagonal: PandiagonalSession.generate(difficulty: d, seed: s).map { .pandiagonal($0.snapshot) }
        case .hunt: HuntPracticeState.generate(difficulty: d, seed: s).map { .hunt($0.snapshot) }
        case .loop: LoopPracticeState.generate(difficulty: d, seed: s).map { .loop($0.snapshot) }
        case .knight: KnightPracticeState.generate(difficulty: d, seed: s).map { .knight($0.snapshot) }
        case .relay: RelayPracticeState.generate(difficulty: d, seed: s).map { .relay($0.snapshot) }
        case .mill: MillPracticeState.generate(difficulty: d, seed: s).map { .mill($0.snapshot) }
        case .meru, .pretwa, .dashGuti, .terhuchu, .baghBandi, .vaiLungThlan, .chakravyuha: nil
        }
    }

    /// nil means invalid (not merely unfinished). All completion comes from
    /// the existing engine-backed replay and solved/won state.
    fileprivate func replayedCompletion() -> Bool? {
        switch self {
        case .magic(let x): MagicSquareSession.restore(x)?.solved
        case .pandiagonal(let x): PandiagonalSession.restore(x)?.solved
        case .hunt(let x): HuntPracticeState.restore(x).map { $0.session.status == .won }
        case .loop(let x): LoopPracticeState.restore(x)?.solved
        case .knight(let x): KnightPracticeState.restore(x)?.solved
        case .relay(let x): RelayPracticeState.restore(x).map { $0.session.status == .won }
        case .mill(let x): MillPracticeState.restore(x).map { $0.session.status == .won }
        }
    }
}

struct LocalDailyBoard: Codable, Equatable, Sendable {
    let slot: LocalDailySlot
    let payload: LocalDailyPayload
}

/// Preparation is atomic, off the future UI thread: a generation miss leaves
/// the day unavailable. No partial slate, silent fallback, or unqualified board.
struct LocalDailyAdmission: Codable, Equatable, Sendable {
    struct Receipt: Codable, Equatable, Sendable {
        let slot: LocalDailySlot
        let accepted: LocalDailyPayload.Identity
    }
    let version: Int
    let engineRevision: String
    let day: LocalDailyDay
    let difficulty: Difficulty
    let receipts: [Receipt]

    /// Engine revisions whose Beginner and Easy boards are identical to the
    /// current pin, so a day saved before an app update still opens.
    static let carriedEngineRevisions: Set<String> = ["f8bcdc6a8be4d811017706b774f4b05a1a41607a"]

    func matches(_ current: Self) -> Bool {
        self == current || (Self.carriedEngineRevisions.contains(engineRevision)
            && version == current.version && day == current.day
            && difficulty == current.difficulty && receipts == current.receipts)
    }
}

/// Atomic preparation of all five validated unsolved boards.
struct LocalDailyPrepared: Sendable {
    let plan: LocalDailyPlan
    let boards: [LocalDailyBoard]
    var admission: LocalDailyAdmission {
        .init(version: LocalDailyPlan.version, engineRevision: LocalDailyPlan.engineRevision,
              day: plan.day, difficulty: plan.difficulty,
              receipts: boards.map { .init(slot: $0.slot, accepted: $0.payload.identity) })
    }

    private init(plan: LocalDailyPlan, boards: [LocalDailyBoard]) {
        self.plan = plan
        self.boards = boards
    }

    static func prepare(_ plan: LocalDailyPlan) -> Self? {
        var boards: [LocalDailyBoard] = []
        for slot in plan.slots {
            guard let payload = LocalDailyPayload.generate(family: slot.family, difficulty: slot.difficulty,
                                                           seed: slot.requestedSeed),
                  payload.identity.family == slot.family,
                  payload.identity.difficulty == slot.difficulty,
                  payload.replayedCompletion() == false else { return nil }
            boards.append(.init(slot: slot, payload: payload))
        }
        return Self(plan: plan, boards: boards)
    }
}

struct LocalDailySnapshot: Codable, Equatable, Sendable {
    let version: Int
    let day: LocalDailyDay
    let difficulty: Difficulty
    let boards: [LocalDailyBoard]
}

/// Pure local bookkeeping, not an anti-cheat authority. A future storage
/// adapter uses this dedicated namespace and never imports practice keys.
/// Timezone and date must be supplied on every read/write authorization.
struct LocalDailyProgress: Sendable {
    static let namespace = "panchatarka.daily.local.v1"

    enum Update: Equatable { case progress, completed, unchanged, rejected }

    private let prepared: LocalDailyPrepared
    private var entries: [LocalDailySlot: LocalDailyBoard] = [:]
    private var solved: Set<LocalDailySlot> = []

    init(prepared: LocalDailyPrepared) { self.prepared = prepared }

    func completedCount(at date: Date, calendar: LocalDailyCalendar) -> Int? {
        guard calendar.day(at: date) == prepared.plan.day else { return nil }
        return solved.count
    }
    /// Intended per-day/per-band local key; no storage write occurs here.
    var storageKey: String {
        prepared.plan.storageKey
    }

    var snapshot: LocalDailySnapshot {
        .init(version: LocalDailyPlan.version, day: prepared.plan.day,
              difficulty: prepared.plan.difficulty,
              boards: prepared.plan.slots.compactMap { entries[$0] })
    }

    /// Each call checks the exact pinned civil day, exact manifest slot and
    /// engine-accepted recipe/seed. Already solved slots cannot be overwritten
    /// or counted again. Old-day snapshots cannot credit a new day.
    @discardableResult
    mutating func record(_ board: LocalDailyBoard, at date: Date, calendar: LocalDailyCalendar) -> Update {
        guard calendar.day(at: date) == prepared.plan.day,
              let expected = prepared.boards.first(where: { $0.slot == board.slot }),
              expected.payload.identity == board.payload.identity,
              let complete = board.payload.replayedCompletion() else { return .rejected }
        if solved.contains(board.slot) {
            return complete ? .unchanged : .rejected
        }
        if entries[board.slot] == board { return .unchanged }
        entries[board.slot] = board
        if complete { solved.insert(board.slot); return .completed }
        return .progress
    }

    /// Restoration recomputes the actual solved flags; invalid, duplicate,
    /// stale, cross-family or mixed-band snapshots fail as a whole.
    static func restore(_ snapshot: LocalDailySnapshot, prepared: LocalDailyPrepared,
                        at date: Date, calendar: LocalDailyCalendar) -> Self? {
        guard snapshot.version == LocalDailyPlan.version,
              snapshot.day == prepared.plan.day,
              snapshot.difficulty == prepared.plan.difficulty,
              calendar.day(at: date) == snapshot.day,
              snapshot.boards.count <= LocalDailyPlan.puzzleCount,
              Set(snapshot.boards.map(\.slot)).count == snapshot.boards.count else { return nil }
        var result = Self(prepared: prepared)
        for board in snapshot.boards {
            guard result.record(board, at: date, calendar: calendar) != .rejected else { return nil }
        }
        return result
    }
}
