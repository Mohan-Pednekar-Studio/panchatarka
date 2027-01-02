import Foundation

/// A solo practice clock, following the shared puzzle game rules: it never
/// starts by itself, starts with the first move, and once paused waits for the
/// player. Pure, so it can move to the shared engine unchanged.
struct PracticeClock: Codable, Equatable, Sendable {
    /// Which board this time belongs to.
    private(set) var puzzle: String
    private(set) var started = false
    private(set) var finished = false
    private var banked: TimeInterval = 0
    private var runningSince: Date?
    // Optional so that a clock saved before these existed still loads.
    /// The cell of the latest entry, which may be taken back for free.
    private var latest: Int?
    /// Take-backs that have cost time: the next costs one second more.
    private var charged: Int?

    init(puzzle: String) { self.puzzle = puzzle }

    var paused: Bool { started && !finished && runningSince == nil }

    func elapsed(at now: Date) -> TimeInterval {
        banked + max(0, runningSince.map { now.timeIntervalSince($0) } ?? 0)
    }

    /// Start on the first move, or resume after a pause. A move made while
    /// running banks the time so far, which changes the clock and so saves it.
    mutating func play(at now: Date) {
        guard !finished else { return }
        banked = elapsed(at: now)
        started = true
        runningSince = now
    }

    /// A move: starts or resumes the clock, and adds time for taking back
    /// anything but the latest entry, by Undo, Erase or overwriting (1 second,
    /// then 2, and so on for the whole game). `old` and `new` hold what the
    /// player has entered, so notes and crosses cost nothing. A hint's own
    /// change is `free`.
    mutating func move(from old: [Int?], to new: [Int?], free: Bool = false, at now: Date) {
        guard !finished else { return }
        play(at: now)
        var removed: [Int] = []
        var added: Int?
        for cell in 0..<max(old.count, new.count) {
            let before = cell < old.count ? old[cell] : nil
            let after = cell < new.count ? new[cell] : nil
            guard before != after else { continue }
            if before != nil { removed.append(cell) }
            if after != nil { added = cell }
        }
        if !free, !removed.isEmpty, removed != latest.map({ [$0] }) {
            let count = (charged ?? 0) + 1
            charged = count
            banked += TimeInterval(count)
        }
        if let added { latest = added } else if !removed.isEmpty { latest = nil }
    }

    /// After a restart there is no latest entry; the time and count carry on.
    mutating func forgetLatest() { latest = nil }

    /// A puzzle played as a sequence of moves: each move is an entry.
    static func entries(moves count: Int) -> [Int?] { Array(repeating: 0, count: count) }

    mutating func pause(at now: Date) {
        guard runningSince != nil else { return }
        banked = elapsed(at: now)
        runningSince = nil
    }

    mutating func finish(at now: Date) {
        pause(at: now)
        finished = true
    }

    /// The saved time for this board, paused. Time while the app was gone is
    /// not counted; another board's time is not carried over.
    static func load(key: String, puzzle: String, from defaults: UserDefaults = .standard) -> Self {
        guard let data = defaults.data(forKey: key),
              var saved = try? JSONDecoder().decode(Self.self, from: data),
              saved.puzzle == puzzle else { return Self(puzzle: puzzle) }
        saved.runningSince = nil
        return saved
    }

    func save(key: String, to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: key) }
    }

    static func text(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds))
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        let tail = (rest < 10 ? "0" : "") + String(rest)
        guard hours > 0 else { return "\(minutes):\(tail)" }
        return "\(hours):" + (minutes < 10 ? "0" : "") + "\(minutes):\(tail)"
    }
}
