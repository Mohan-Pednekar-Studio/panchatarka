import XCTest
import PuzzleMechanics
@testable import PanchaPlay

final class FriendChallengeTests: XCTestCase {
    private let recipe = LocalDailyPayload.Identity(family: .magic, recipe: 2, difficulty: .beginner, seed: 7)
    private func result(_ seconds: Int, _ solved: Bool = true) -> FriendChallenge.Result {
        .init(seconds: seconds, solved: solved)
    }

    /// A challenge carries only the recipe, so the recipient must rebuild the
    /// sender's exact board from it, for every family and level offered.
    func testEveryOfferedRecipeRebuildsTheSameBoard() throws {
        for family in PracticeFamily.allCases {
            for level in family.dailySupported {
                for seed in [UInt64(3), 0x1234_5678_9ABC] {
                    let sent = try XCTUnwrap(LocalDailyPayload.generate(family: family, difficulty: level, seed: seed),
                                             "\(family) \(level) \(seed)")
                    XCTAssertEqual(sent.identity.board(), sent, "\(family) \(level) \(seed)")
                }
            }
        }
    }

    func testRoundTripAnswerAndWinner() throws {
        var challenge = FriendChallenge(puzzle: recipe, creator: "a", result: result(50))
        XCTAssertFalse(challenge.isFinished)
        XCTAssertNil(challenge.winner)
        XCTAssertEqual(try FriendChallenge.decode(challenge.encoded()), challenge)
        XCTAssertThrowsError(try challenge.answer(result(1), by: "a"))
        XCTAssertThrowsError(try challenge.answer(result(-1), by: "b"))
        try challenge.answer(result(40), by: "b")
        XCTAssertEqual(challenge.winner, "b")
        XCTAssertThrowsError(try challenge.answer(result(1), by: "b"))
        XCTAssertEqual(try FriendChallenge.decode(challenge.encoded()), challenge)
    }

    func testSolvedBeatsUnsolvedAndTiesHaveNoWinner() throws {
        var solvedSlowly = FriendChallenge(puzzle: recipe, creator: "a", result: result(900))
        try solvedSlowly.answer(result(5, false), by: "b")
        XCTAssertEqual(solvedSlowly.winner, "a")
        var tie = FriendChallenge(puzzle: recipe, creator: "a", result: result(9))
        try tie.answer(result(9), by: "b")
        XCTAssertNil(tie.winner)
        var neither = FriendChallenge(puzzle: recipe, creator: "a", result: result(9, false))
        try neither.answer(result(3, false), by: "b")
        XCTAssertNil(neither.winner)
    }

    func testDecodeRefusesTamperedAndForeignData() throws {
        let good = FriendChallenge(puzzle: recipe, creator: "a", result: result(50))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: good.encoded()) as? [String: Any])
        func decoded(_ key: String, _ value: Any) throws -> FriendChallenge {
            var copy = json
            copy[key] = value
            return try FriendChallenge.decode(JSONSerialization.data(withJSONObject: copy))
        }
        XCTAssertThrowsError(try decoded("engineRevision", "other"))
        XCTAssertThrowsError(try decoded("version", 2))
        XCTAssertThrowsError(try decoded("creator", ""))
        XCTAssertThrowsError(try decoded("responder", "b"))
        XCTAssertThrowsError(try decoded("creatorResult", ["seconds": -4, "solved": true]))
        json["creator"] = String(repeating: "x", count: FriendChallenge.maxBytes)
        XCTAssertThrowsError(try FriendChallenge.decode(JSONSerialization.data(withJSONObject: json)))
        XCTAssertThrowsError(try FriendChallenge.decode(Data("nonsense".utf8)))
    }

    func testRunTimesFromStartAndStopsAfterGivingUp() throws {
        let board = try XCTUnwrap(LocalDailyPayload.generate(family: .magic, difficulty: .beginner, seed: 7))
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var run = try XCTUnwrap(FriendRun(board: board, started: start))
        XCTAssertNil(run.result)
        XCTAssertEqual(run.elapsed(at: start.addingTimeInterval(-5)), 0)
        run.giveUp(at: start.addingTimeInterval(90))
        XCTAssertEqual(run.result, result(90, false))
        XCTAssertFalse(run.play(.undo, at: start))
        let restored = try XCTUnwrap(FriendRun.restore(run.saved))
        XCTAssertEqual(restored.result, run.result)
        XCTAssertEqual(restored.started, start)
    }

    func testRunFinishesWhenSolved() throws {
        let board = try XCTUnwrap(LocalDailyPayload.generate(family: .magic, difficulty: .beginner, seed: 7))
        guard case .magic(let snapshot) = board,
              let solution = MagicSquareSession.restore(snapshot)?.puzzle else { return XCTFail() }
        let start = Date(timeIntervalSinceReferenceDate: 1_000)
        var run = try XCTUnwrap(FriendRun(board: board, started: start))
        for index in solution.givens.indices where solution.givens[index] == nil {
            XCTAssertTrue(run.play(.squareEnter(index: index, value: solution.solution[index]),
                                   at: start.addingTimeInterval(30)))
        }
        XCTAssertEqual(run.result, result(30))
    }

    func testFenceDropsReadsFromAnEarlierAccount() {
        var fence = SocialReadFence()
        fence.update(identity: "a")
        let token = fence.begin(identity: "a")!
        XCTAssertTrue(fence.accepts(token, actualIdentity: "a"))
        fence.update(identity: "b")
        XCTAssertFalse(fence.accepts(token, actualIdentity: "b"))
        XCTAssertNil(fence.begin(identity: "a"))
    }
}
