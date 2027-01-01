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
