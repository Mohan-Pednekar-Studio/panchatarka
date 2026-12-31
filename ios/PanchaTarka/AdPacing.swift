import Foundation

/// When a full-screen ad may follow a finished puzzle. Never during solving:
/// the only caller is the button on the solved card.
struct AdPacing {
    static let solvesBetweenAds = 3
    static let minimumGap: TimeInterval = 180

    private var solves = 0
    private var lastShown: Date?

    /// Counts a finished puzzle and says whether an ad is due.
    mutating func recordSolve(now: Date) -> Bool {
        solves += 1
        guard solves >= Self.solvesBetweenAds else { return false }
        guard let lastShown else { return true }
        return now.timeIntervalSince(lastShown) >= Self.minimumGap
    }

    /// Restarts the count. Call only when an ad was actually presented.
    mutating func shown(now: Date) {
        solves = 0
        lastShown = now
    }
}
