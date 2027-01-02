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

    private let epoch = Date(timeIntervalSinceReferenceDate: 500)

    private func challenge(_ creatorResult: FriendChallenge.Result?) throws -> FriendChallenge {
        var value = FriendChallenge(puzzle: recipe, creator: "a", invitee: "b", started: epoch)
        if let creatorResult { try value.record(creatorResult, by: "a") }
        return value
    }

    func testBothAttemptsAreRecordedOnceInTheMatch() throws {
        var value = try challenge(nil)
        XCTAssertEqual(value.started(by: "a"), epoch)
        XCTAssertThrowsError(try value.begin(by: "b", at: epoch), "nothing to answer yet")
        try value.record(result(50), by: "a")
        XCTAssertThrowsError(try value.record(result(1), by: "a"))
        XCTAssertThrowsError(try value.record(result(40), by: "b"), "must start first")
        XCTAssertThrowsError(try value.begin(by: "a", at: epoch))
        try value.begin(by: "b", at: epoch.addingTimeInterval(10))
        try value.begin(by: "b", at: epoch.addingTimeInterval(99))
        XCTAssertEqual(value.started(by: "b"), epoch.addingTimeInterval(10), "the first start stands")
        XCTAssertThrowsError(try value.begin(by: "c", at: epoch))
        XCTAssertEqual(try FriendChallenge.decode(value.encoded()), value)
        XCTAssertThrowsError(try value.record(result(-1), by: "b"))
        try value.record(result(40), by: "b")
        XCTAssertTrue(value.isFinished)
        XCTAssertEqual(value.winner, "b")
        XCTAssertThrowsError(try value.record(result(1), by: "b"))
        XCTAssertEqual(try FriendChallenge.decode(value.encoded()), value)
    }

    func testOnlyTheInviteeMayAnswer() throws {
        var value = try challenge(result(50))
        XCTAssertThrowsError(try value.begin(by: "c", at: epoch))
        try value.begin(by: "b", at: epoch)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: value.encoded()) as? [String: Any])
        json["responder"] = "c"
        XCTAssertThrowsError(try FriendChallenge.decode(JSONSerialization.data(withJSONObject: json)))
    }

    func testMatchMustBeExactlyTheTwoNamedPlayers() throws {
        let sent = try challenge(result(50))
        XCTAssertTrue(sent.admits(local: "a", participants: ["a", "b"]))
        XCTAssertTrue(sent.admits(local: "b", participants: ["a", "b"]))
        XCTAssertTrue(sent.admits(local: "a", participants: ["a", nil]), "my own, friend unresolved")
        XCTAssertFalse(sent.admits(local: "b", participants: [nil, "b"]), "unknown sender")
        XCTAssertFalse(sent.admits(local: "a", participants: ["a", "c"]))
        XCTAssertFalse(sent.admits(local: "b", participants: ["c", "b"]), "sender is not the named creator")
        XCTAssertFalse(sent.admits(local: "c", participants: ["a", "c"]), "not the invitee")
        XCTAssertFalse(sent.admits(local: "a", participants: ["a", "b", "c"]))
        XCTAssertFalse(sent.admits(local: "a", participants: ["a"]))
        XCTAssertFalse(sent.admits(local: "a", participants: ["c", "b"]), "I am not in it")
        var started = sent
        try started.begin(by: "b", at: epoch)
        XCTAssertFalse(started.admits(local: "a", participants: ["a", nil]))
    }

    func testSolvedBeatsUnsolvedAndTiesHaveNoWinner() throws {
        func winner(_ first: FriendChallenge.Result, _ second: FriendChallenge.Result) throws -> String? {
            var value = try challenge(first)
            try value.begin(by: "b", at: epoch)
            try value.record(second, by: "b")
            return value.winner
        }
        XCTAssertEqual(try winner(result(900), result(5, false)), "a")
        XCTAssertNil(try winner(result(9), result(9)))
        XCTAssertNil(try winner(result(9, false), result(3, false)))
    }

    func testDecodeRefusesTamperedAndForeignData() throws {
        let good = try challenge(result(50))
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: good.encoded()) as? [String: Any])
        func decoded(_ key: String, _ value: Any) throws -> FriendChallenge {
            var copy = json
            copy[key] = value
            return try FriendChallenge.decode(JSONSerialization.data(withJSONObject: copy))
        }
        XCTAssertThrowsError(try decoded("engineRevision", "other"))
        XCTAssertThrowsError(try decoded("version", 2))
        XCTAssertThrowsError(try decoded("creator", ""))
        XCTAssertThrowsError(try decoded("invitee", "a"))
        XCTAssertThrowsError(try decoded("responder", "b"))
        XCTAssertThrowsError(try decoded("creatorResult", ["seconds": -4, "solved": true]))
        json["creator"] = String(repeating: "x", count: FriendChallenge.maxBytes)
        XCTAssertThrowsError(try FriendChallenge.decode(JSONSerialization.data(withJSONObject: json)))
        XCTAssertThrowsError(try FriendChallenge.decode(Data("nonsense".utf8)))
    }

    func testResumeKeepsTheMatchClock() throws {
        let board = try XCTUnwrap(LocalDailyPayload.generate(family: .magic, difficulty: .beginner, seed: 7))
        var first = try XCTUnwrap(FriendRun(board: board, started: epoch))
        guard case .magic(let snapshot) = board, let puzzle = MagicSquareSession.restore(snapshot)?.puzzle,
              let empty = puzzle.givens.firstIndex(where: { $0 == nil }) else { return XCTFail() }
        XCTAssertTrue(first.play(.squareEnter(index: empty, value: puzzle.solution[empty]), at: epoch))
        let resumed = try XCTUnwrap(FriendRun.resume(first.saved, board: board, started: epoch))
        XCTAssertEqual(resumed.saved, first.saved)
        // Moves saved against another start or none are dropped, never the clock.
        let later = epoch.addingTimeInterval(60)
        let fresh = try XCTUnwrap(FriendRun.resume(first.saved, board: board, started: later))
        XCTAssertEqual(fresh.started, later)
        XCTAssertEqual(fresh.saved.payload, board)
        XCTAssertEqual(try XCTUnwrap(FriendRun.resume(nil, board: board, started: epoch)).saved.payload, board)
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

    func testFriendlyCorrectionsUseOnlyRealElapsedSeconds() throws {
        let board = try XCTUnwrap(LocalDailyPayload.generate(family: .magic, difficulty: .beginner, seed: 7))
        guard case .magic(let snapshot) = board,
              let puzzle = MagicSquareSession.restore(snapshot)?.puzzle else { return XCTFail() }
        let empty = puzzle.givens.indices.filter { puzzle.givens[$0] == nil }
        XCTAssertGreaterThan(empty.count, 1)
        let first = empty[0], second = empty[1]
        let wrong = puzzle.symbols.filter { $0 != puzzle.solution[first] }
        XCTAssertGreaterThan(wrong.count, 1)
        var run = try XCTUnwrap(FriendRun(board: board, started: epoch))
        var snapshots = [run.saved.payload]
        let edits: [(Int, Int?)] = [(first, wrong[0]), (second, puzzle.solution[second]),
                                    (first, wrong[1]), (second, nil)]
        var seconds = 3
        for (index, value) in edits {
            let now = epoch.addingTimeInterval(Double(seconds))
            XCTAssertTrue(run.play(.squareEnter(index: index, value: value), at: now))
            XCTAssertEqual(run.elapsed(at: now), seconds)
            XCTAssertNil(run.result)
            snapshots.append(run.saved.payload)
            seconds += 3
        }
        for prior in snapshots.dropLast().reversed() {
            let now = epoch.addingTimeInterval(Double(seconds))
            XCTAssertTrue(run.play(.undo, at: now))
            XCTAssertEqual(run.saved.payload, prior)
            XCTAssertEqual(run.elapsed(at: now), seconds)
            XCTAssertNil(run.result)
            seconds += 3
        }
        XCTAssertEqual(run.saved.payload, board)
        let finish = epoch.addingTimeInterval(60)
        for index in empty {
            XCTAssertTrue(run.play(.squareEnter(index: index, value: puzzle.solution[index]), at: finish))
        }
        XCTAssertEqual(run.result, result(60), "friendly result is elapsed time, not correction count")
        XCTAssertEqual(try XCTUnwrap(FriendRun.restore(run.saved)).result, run.result)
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

    func testFenceIsSettledOnlyWhenTheNewestReadHasLanded() {
        var fence = SocialReadFence()
        XCTAssertFalse(fence.isSettled)
        fence.update(identity: "a")
        let first = fence.begin(identity: "a")!
        XCTAssertFalse(fence.isSettled, "pending")
        XCTAssertTrue(fence.apply(first, actualIdentity: "a"))
        XCTAssertTrue(fence.isSettled)
        let second = fence.begin(identity: "a")!
        XCTAssertFalse(fence.isSettled, "a newer read is in flight")
        XCTAssertFalse(fence.apply(first, actualIdentity: "a"), "superseded")
        XCTAssertFalse(fence.isSettled)
        XCTAssertTrue(fence.apply(second, actualIdentity: "a"))
        XCTAssertTrue(fence.isSettled)
        fence.update(identity: "b")
        XCTAssertFalse(fence.isSettled)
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
