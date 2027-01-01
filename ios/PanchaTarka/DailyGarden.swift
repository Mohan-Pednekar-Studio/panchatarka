import Foundation
import PuzzleMechanics

/// What finishing the daily five earns: a day on the streak, Leaves, and a banyan
/// that keeps what grew. Streak and rest days follow Puzzall's rules; the record
/// is PanchaTarka's own, on this device. Nothing here is bought or compared.
struct DailyGarden: Codable, Equatable, Sendable {
    /// Leaves for each level's five finished in a day.
    static let setLeaves = 2
    /// Beginner, Easy and Medium: all three in one day grow a fruit.
    static let fruitLevels = 3
    /// Every run of this many finished days grows a root and saves a rest day.
    static let rootDays = 7
    /// Each milestone streak adds one more rest day that can be held.
    static let milestones = [7, 30, 100, 365]

    struct Summary: Equatable, Sendable {
        /// Finished days in the current run. Rest days hold it without adding.
        var streak = 0
        var restDays = 0
        var roots = 0
        var fruits = 0
        var todayLevels = 0

        var todayDone: Bool { todayLevels > 0 }
        var daysToRoot: Int { DailyGarden.rootDays - streak % DailyGarden.rootDays }
    }

    /// Civil day number to the levels whose five were all solved.
    private(set) var finished: [Int: Set<String>] = [:]

    static func number(_ day: LocalDailyDay) -> Int {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: 12))!
        return Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    func isFinished(_ level: Difficulty, on day: Int) -> Bool {
        finished[day]?.contains(level.rawValue) == true
    }

    /// The Leaves newly earned: none for a set that was already counted.
    mutating func finish(_ level: Difficulty, on day: Int) -> Int {
        finished[day, default: []].insert(level.rawValue).inserted ? Self.setLeaves : 0
    }

    func summary(today: Int) -> Summary {
        var result = Summary()
        result.todayLevels = finished[today]?.count ?? 0
        let days = finished.keys.filter { $0 <= today }
        result.fruits = days.filter { finished[$0]!.count >= Self.fruitLevels }.count
        guard let first = days.min() else { return result }
        var slots = 1
        var reached = Set<Int>()
        for number in first...today {
            if finished[number] != nil {
                result.streak += 1
                for milestone in Self.milestones where result.streak >= milestone && reached.insert(milestone).inserted {
                    slots += 1
                }
                if result.streak % Self.rootDays == 0 {
                    result.roots += 1
                    result.restDays = min(slots, result.restDays + 1)
                }
            } else if number == today {
                break // Today isn't over.
            } else if result.streak > 0, result.restDays > 0 {
                result.restDays -= 1
            } else {
                result.streak = 0
            }
        }
        return result
    }

    /// Why to finish the level on screen. `leaves` is false for players who are
    /// never charged for hints.
    func goal(_ level: Difficulty, on day: Int, leaves: Bool) -> String {
        let now = summary(today: day)
        let reward = leaves ? " and earn \(Self.setLeaves) Leaves" : ""
        if now.todayLevels >= Self.fruitLevels { return "All three levels finished. Your banyan has a new fruit." }
        if isFinished(level, on: day) { return "Finished. All three levels today grow a fruit." }
        if now.todayDone { return "Solve these five too\(reward). All three levels today grow a fruit." }
        if now.streak == 0 { return "Solve all five to start your streak\(reward)." }
        return "Solve all five to reach \(now.streak + 1) days in a row\(reward)."
    }
}
