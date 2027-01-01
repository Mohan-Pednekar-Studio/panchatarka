import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class DailyGardenTests: XCTestCase {
    private func garden(_ days: [Int], _ level: Difficulty = .beginner) -> DailyGarden {
        var garden = DailyGarden()
        for day in days { _ = garden.finish(level, on: day) }
        return garden
    }

    func testASetPaysOnceAndAllThreeLevelsGrowAFruit() {
        var garden = DailyGarden()
        XCTAssertEqual(garden.finish(.beginner, on: 100), DailyGarden.setLeaves)
        XCTAssertEqual(garden.finish(.beginner, on: 100), 0)
        _ = garden.finish(.easy, on: 100)
        XCTAssertEqual(garden.summary(today: 100).fruits, 0)
        _ = garden.finish(.medium, on: 100)
        XCTAssertEqual(garden.summary(today: 100).fruits, 1)
        XCTAssertEqual(garden.summary(today: 100).streak, 1)
    }

    func testStreakSurvivesTheUnfinishedDayAndBreaksAfterAMiss() {
        let garden = garden([10, 11, 12])
        XCTAssertEqual(garden.summary(today: 13).streak, 3)
        XCTAssertEqual(garden.summary(today: 14).streak, 0)
    }

    func testAWeekGrowsARootAndSavesARestDay() {
        var garden = garden(Array(1...7))
        XCTAssertEqual(garden.summary(today: 7), .init(streak: 7, restDays: 1, roots: 1, fruits: 0, todayLevels: 1))
        _ = garden.finish(.beginner, on: 9)
        XCTAssertEqual(garden.summary(today: 9).streak, 8)
        XCTAssertEqual(garden.summary(today: 9).restDays, 0)
        XCTAssertEqual(garden.summary(today: 11).streak, 0)
        XCTAssertEqual(garden.summary(today: 11).roots, 1)
    }

    func testGoalNamesTheRewardOnlyForPlayersWhoPayLeaves() {
        let garden = garden([10])
        XCTAssertEqual(garden.goal(.beginner, on: 11, leaves: true), "Solve all five to reach 2 days in a row and earn 2 Leaves.")
        XCTAssertEqual(garden.goal(.beginner, on: 11, leaves: false), "Solve all five to reach 2 days in a row.")
        XCTAssertEqual(garden.goal(.beginner, on: 10, leaves: true), "Finished. All three levels today grow a fruit.")
    }

    func testDayNumbersAreConsecutiveAcrossAMonth() {
        let last = LocalDailyDay(year: 2027, month: 1, day: 31, timeZoneID: "Asia/Kolkata")
        let first = LocalDailyDay(year: 2027, month: 2, day: 1, timeZoneID: "Asia/Kolkata")
        XCTAssertEqual(DailyGarden.number(first), DailyGarden.number(last) + 1)
    }
}
