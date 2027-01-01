import XCTest
@testable import PanchaPlay
import PuzzleMechanics

final class PortableSquarePracticeTests: XCTestCase {
    func testBoardAndControlsOnlyTrySideBySideInLandscapeViewport() {
        // A large portrait window can easily fit the horizontal content but
        // still must stack; a square window is not landscape either.
        for size in [CGSize(width: 430, height: 932), CGSize(width: 1024, height: 1366),
                     CGSize(width: 1050, height: 1200), CGSize(width: 1024, height: 1024),
                     CGSize(width: 430, height: 320), CGSize(width: 601, height: 600),
                     CGSize(width: 699, height: 320), CGSize(width: 700, height: 700),
                     CGSize(width: 0, height: 500), CGSize(width: 900, height: 0),
                     CGSize(width: CGFloat.infinity, height: 900)] {
            XCTAssertFalse(PortablePracticeLayout.allowsSideBySide(in: size), "\(size)")
        }
        for size in [CGSize(width: 860, height: 720), CGSize(width: 1920, height: 1080),
                     CGSize(width: 700, height: 699), CGSize(width: 700, height: 320)] {
            XCTAssertTrue(PortablePracticeLayout.allowsSideBySide(in: size), "\(size)")
            XCTAssertFalse(PortablePracticeLayout.allowsSideBySide(in: size, accessibilityText: true))
        }
    }

    func testHomeCardsRespectWidthAndAccessibilityText() {
        XCTAssertEqual(PortablePracticeLayout.homeColumns(width: 699, accessibilityText: false), 1)
        XCTAssertEqual(PortablePracticeLayout.homeColumns(width: 700, accessibilityText: false), 2)
        XCTAssertEqual(PortablePracticeLayout.homeColumns(width: 1400, accessibilityText: true), 1)
        XCTAssertEqual(PortablePracticeLayout.homeColumns(width: .infinity, accessibilityText: false), 1)
    }

    func testCheckKeepRemoveAndPersistenceForAllPilotRoutes() throws {
        let routes: [(SquareFamily, Difficulty, PortableSquarePractice.StorageScope)] = [
            (.magic, .beginner, .platform), (.magic, .easy, .platform),
            (.pandiagonal, .beginner, .platform), (.pandiagonal, .easy, .platform), (.magic, .beginner, .watch)]
        for (family, level, scope) in routes {
            let generated = try XCTUnwrap(SquarePractice.generate(family: family, difficulty: level, seed: 12345))
            let answer = try XCTUnwrap(visibleSolution(generated))
            let blanks = generated.entries.indices.filter { generated.givens[$0] == nil }
            XCTAssertGreaterThanOrEqual(blanks.count, 2)
            var play = PortableSquarePractice(family: family, saved: nil, scope: scope)
            XCTAssertNil(play.checkReport)
            XCTAssertTrue(play.replace(with: generated))
            let key = play.saveKey
            XCTAssertEqual(play.checkReport?.wrongCount, 0)
            let incorrect = Array(blanks.prefix(blanks.count >= 3 ? 2 : 1))
            let correct = try XCTUnwrap(blanks.first(where: { !incorrect.contains($0) }))
            XCTAssertTrue(play.select(correct)); XCTAssertTrue(play.enter(answer[correct]))
            for index in incorrect {
                XCTAssertTrue(play.select(index))
                XCTAssertTrue(play.enter(try XCTUnwrap(generated.symbols.first { $0 != answer[index] })))
            }
            let wrongInputs = try XCTUnwrap(play.session?.entries)
            let report = try XCTUnwrap(play.checkReport)
            XCTAssertEqual(report.wrongCount, incorrect.count)
            XCTAssertTrue(report.summary.contains("0 seconds"))
            XCTAssertEqual(play.session?.entries, wrongInputs) // Check/Keep never changes entries.
            let kept = PortableSquarePractice(family: family, saved: try XCTUnwrap(play.snapshot), scope: scope)
            XCTAssertEqual(kept.session?.entries, wrongInputs)
            XCTAssertEqual(kept.checkReport, report)
            // A report from another scope or stale edited state cannot clear anything.
            if family == .magic && level == .beginner {
                let otherScope: PortableSquarePractice.StorageScope = scope == .watch ? .platform : .watch
                var other = PortableSquarePractice(family: family, saved: try XCTUnwrap(play.snapshot), scope: otherScope)
                XCTAssertFalse(other.removeWrongEntries(report))
                XCTAssertEqual(other.session?.entries, wrongInputs)
            }
            XCTAssertTrue(play.select(correct)); XCTAssertTrue(play.enter(nil))
            XCTAssertFalse(play.removeWrongEntries(report)); XCTAssertNil(play.session?.entries[correct])
            XCTAssertTrue(play.undo()); XCTAssertEqual(play.session?.entries, wrongInputs)
            XCTAssertTrue(play.removeWrongEntries(report))
            XCTAssertEqual(play.saveKey, key); XCTAssertEqual(play.session?.id, generated.id)
            XCTAssertEqual(play.session?.givens, generated.givens); XCTAssertEqual(play.session?.entries[correct], answer[correct])
            for index in incorrect { XCTAssertNil(play.session?.entries[index]) }
            XCTAssertEqual(play.checkReport?.wrongCount, 0)
            XCTAssertFalse(play.removeWrongEntries(report))
            let removed = PortableSquarePractice(family: family, saved: try XCTUnwrap(play.snapshot), scope: scope)
            XCTAssertEqual(removed.session?.entries, play.session?.entries)
            XCTAssertTrue(play.undo()); XCTAssertEqual(play.session?.entries, wrongInputs) // entire removal one undo
            XCTAssertTrue(play.removeWrongEntries(try XCTUnwrap(play.checkReport)))
            for index in blanks where play.session?.entries[index] == nil {
                XCTAssertTrue(play.select(index)); XCTAssertTrue(play.enter(answer[index]))
            }
            XCTAssertTrue(play.session?.solved == true)
            let solved = try XCTUnwrap(play.checkReport)
            XCTAssertEqual(solved.wrongCount, 0); XCTAssertFalse(play.removeWrongEntries(solved))
            XCTAssertTrue(play.restart()); XCTAssertEqual(play.session?.id, generated.id)
            XCTAssertEqual(play.checkReport?.wrongCount, 0); XCTAssertFalse(play.removeWrongEntries(report))
        }
    }

    func testRealVisibleBoardForBothFamiliesAndLevels() throws {
        for family in SquareFamily.allCases {
            for level in PortableSquarePractice.levels {
                let generated = try XCTUnwrap(SquarePractice.generate(
                    family: family, difficulty: level, seed: 12345))
                var play = PortableSquarePractice(family: family, saved: nil)
                XCTAssertTrue(play.replace(with: generated))
                let board = try XCTUnwrap(play.session)
                let blank = try XCTUnwrap(board.entries.firstIndex { $0 == nil })
                let given = try XCTUnwrap(board.givens.firstIndex { $0 != nil })
                let solution = try XCTUnwrap(visibleSolution(board))
                let initial = try XCTUnwrap(play.snapshot)
                XCTAssertFalse(play.select(given))
                XCTAssertFalse(play.select(-1))
                XCTAssertFalse(play.enter(1))
                XCTAssertEqual(play.snapshot, initial)
                XCTAssertTrue(play.select(blank))
                XCTAssertFalse(play.enter(99))
                XCTAssertTrue(play.enter(solution[blank]))
                XCTAssertFalse(play.enter(solution[blank]))
                if play.session?.solved != true {
                    XCTAssertTrue(play.undo())
                    XCTAssertNil(play.session?.entries[blank])
                    XCTAssertTrue(play.enter(solution[blank]))
                }
                // Restart a partial board before restoring. Uses exactly the
                // existing seed and givens and clears the active selection/undo.
                let saveKey = play.saveKey
                XCTAssertTrue(play.restart())
                XCTAssertEqual(play.saveKey, saveKey)
                XCTAssertEqual(play.session?.id, generated.id)
                XCTAssertEqual(play.session?.givens, generated.givens)
                XCTAssertEqual(play.session?.entries, generated.givens)
                XCTAssertEqual(play.session?.difficulty, generated.difficulty)
                XCTAssertFalse(play.session?.canUndo ?? true)
                XCTAssertNil(play.selected)
                XCTAssertTrue(play.select(blank))
                XCTAssertTrue(play.enter(solution[blank]))
                let snapshot = try XCTUnwrap(play.snapshot)
                play = PortableSquarePractice(family: family, saved: snapshot)
                XCTAssertEqual(play.session?.id, generated.id)
                XCTAssertEqual(play.session?.entries[blank], solution[blank])
                XCTAssertFalse(play.undo())
                // This uses only the independently solved clues and the same
                // select + enter methods used by each displayed native Button.
                for i in board.entries.indices where play.session?.entries[i] == nil {
                    XCTAssertTrue(play.select(i))
                    XCTAssertTrue(play.enter(solution[i]))
                }
                XCTAssertTrue(play.session?.solved == true)
                XCTAssertEqual(play.session?.conflicts, [])
                XCTAssertFalse(play.select(blank))
                XCTAssertFalse(play.enter(nil))
                // Even a solved board may be retried after confirmation.
                XCTAssertTrue(play.restart())
                XCTAssertFalse(play.session?.solved ?? true)
                let restarted = PortableSquarePractice(family: family, saved: try XCTUnwrap(play.snapshot))
                XCTAssertEqual(restarted.session?.id, generated.id)
                XCTAssertEqual(restarted.session?.givens, generated.givens)
                XCTAssertEqual(restarted.session?.entries, generated.givens)
                XCTAssertFalse(restarted.session?.canUndo ?? true)
            }
        }
    }

    func testCorruptSaveAndCrossFamilyReplacementDoNotOverwrite() throws {
        let magic = try XCTUnwrap(SquarePractice.generate(family: .magic, difficulty: .beginner, seed: 12345))
        let pandiagonal = try XCTUnwrap(SquarePractice.generate(family: .pandiagonal, difficulty: .easy, seed: 12345))
        var play = PortableSquarePractice(family: .magic, saved: Data("bad".utf8))
        XCTAssertTrue(play.unreadableSave)
        XCTAssertNil(play.snapshot)
        XCTAssertFalse(play.restart())
        XCTAssertTrue(play.unreadableSave)
        XCTAssertFalse(play.replace(with: pandiagonal))
        XCTAssertTrue(play.unreadableSave)
        XCTAssertTrue(play.replace(with: magic))
        XCTAssertFalse(play.unreadableSave)
        XCTAssertNotEqual(play.saveKey, SquareFamily.magic.saveKey)
        XCTAssertNotEqual(play.saveKey, PortableSquarePractice(family: .pandiagonal, saved: nil).saveKey)
        let saved = try XCTUnwrap(play.snapshot)
        XCTAssertFalse(play.replace(with: pandiagonal))
        XCTAssertEqual(play.snapshot, saved)
        let other = PortableSquarePractice(family: .pandiagonal, saved: saved)
        XCTAssertTrue(other.unreadableSave)
        XCTAssertNil(other.snapshot)
    }

    func testWatchThreeByThreeSolveAndNamespace() throws {
        let generated=try XCTUnwrap(SquarePractice.generate(family: .magic, difficulty: .beginner, seed: 12345))
        XCTAssertEqual(generated.size, 3)
        var watch=PortableSquarePractice(family: .magic, saved: nil, scope: .watch)
        XCTAssertEqual(watch.supportedLevels, [.beginner])
        XCTAssertTrue(watch.replace(with: generated))
        XCTAssertNotEqual(watch.saveKey, PortableSquarePractice(family: .magic, saved: nil).saveKey)
        let other=try XCTUnwrap(SquarePractice.generate(family: .magic, difficulty: .easy, seed: 12345))
        XCTAssertFalse(watch.replace(with: other))
        let answer=try XCTUnwrap(visibleSolution(generated))
        for i in generated.entries.indices where generated.entries[i] == nil {
            XCTAssertTrue(watch.select(i))
            XCTAssertTrue(watch.enter(answer[i]))
        }
        XCTAssertTrue(watch.session?.solved == true)
        let recovered=PortableSquarePractice(family: .magic, saved: try XCTUnwrap(watch.snapshot), scope: .watch)
        XCTAssertTrue(recovered.session?.solved == true)
        let watchKey = watch.saveKey
        XCTAssertTrue(watch.restart())
        XCTAssertEqual(watch.saveKey, watchKey)
        XCTAssertEqual(watch.session?.id, generated.id)
        XCTAssertEqual(watch.session?.entries, generated.givens)
        XCTAssertNil(watch.selected)
        XCTAssertFalse(watch.session?.canUndo ?? true)
        let wristRestored = PortableSquarePractice(family: .magic, saved: try XCTUnwrap(watch.snapshot), scope: .watch)
        XCTAssertEqual(wristRestored.session?.id, generated.id)
        XCTAssertEqual(wristRestored.session?.entries, generated.givens)
        let refused=PortableSquarePractice(family: .magic, saved: try XCTUnwrap(other.snapshotData()), scope: .watch)
        XCTAssertTrue(refused.unreadableSave)
        XCTAssertNil(refused.snapshot)
    }

    func testFirstEncounterRulesAreHonestAndIsolatedByFamilyAndScope() throws {
        let magic = PortableSquarePractice(family: .magic, saved: nil)
        let pandiagonal = PortableSquarePractice(family: .pandiagonal, saved: nil)
        let watch = PortableSquarePractice(family: .magic, saved: nil, scope: .watch)
        XCTAssertEqual(Set([magic.rulesSeenKey,pandiagonal.rulesSeenKey,watch.rulesSeenKey]).count,3)
        for practice in [magic,pandiagonal,watch] {
            XCTAssertNotEqual(practice.rulesSeenKey,practice.saveKey)
            XCTAssertNil(practice.snapshot)
            XCTAssertTrue(practice.rules.joined().contains("Given numbers cannot be changed"))
        }
        XCTAssertTrue(magic.rules[0].contains("1 to 9"))
        XCTAssertTrue(magic.rules[0].contains("1 to 16"))
        XCTAssertTrue(magic.rules[0].contains("both corner-to-corner diagonals"))
        XCTAssertTrue(pandiagonal.rules[0].contains("wrap around the edges"))
        XCTAssertTrue(pandiagonal.rules[0].contains("34"))
        XCTAssertTrue(watch.rules[0].contains("1 to 9 exactly once"))
        XCTAssertTrue(watch.rules[0].contains("15"))
        XCTAssertTrue(watch.rules[1].contains("Digital Crown"))
        XCTAssertFalse(watch.rules[0].contains("1 to 16"))
        let suite = "PortableRulesTests-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertFalse(defaults.bool(forKey: magic.rulesSeenKey))
        defaults.set(true,forKey:magic.rulesSeenKey)
        XCTAssertTrue(defaults.bool(forKey:magic.rulesSeenKey))
        XCTAssertFalse(defaults.bool(forKey:pandiagonal.rulesSeenKey))
        XCTAssertFalse(defaults.bool(forKey:watch.rulesSeenKey))
        XCTAssertNil(defaults.object(forKey:magic.saveKey))
    }

    func testAbandonedRestoreAndGenerationReopenWithoutAStaleOverwrite() throws {
        let generated = try XCTUnwrap(SquarePractice.generate(family:.magic,difficulty:.beginner,seed:12345))
        let fresh = try XCTUnwrap(SquarePractice.generate(family:.magic,difficulty:.beginner,seed:67890))
        for scope in [PortableSquarePractice.StorageScope.platform,.watch] {
            var play = PortableSquarePractice(family:.magic,saved:nil,scope:scope)
            XCTAssertTrue(play.replace(with:generated))
            let blank = try XCTUnwrap(generated.entries.firstIndex { $0 == nil })
            XCTAssertTrue(play.select(blank))
            XCTAssertTrue(play.enter(generated.symbols[0]))
            let saved = try XCTUnwrap(play.snapshot)

            var loading = PortablePracticeLoading()
            XCTAssertTrue(loading.beginOpen())
            let abandonedRestore = try XCTUnwrap(loading.beginWork())
            XCTAssertNil(loading.beginWork())
            XCTAssertFalse(loading.beginOpen())
            loading.abandonPending() // retained view disappears
            XCTAssertFalse(loading.pending)
            XCTAssertFalse(loading.opened)
            XCTAssertTrue(loading.beginOpen()) // view reappears
            let currentRestore = try XCTUnwrap(loading.beginWork())
            loading.cancel(abandonedRestore)
            XCTAssertTrue(loading.pending)
            XCTAssertFalse(loading.finish(abandonedRestore))
            XCTAssertTrue(loading.finish(currentRestore))
            XCTAssertFalse(loading.pending)
            XCTAssertTrue(loading.opened)
            play = PortableSquarePractice(family:.magic,saved:saved,scope:scope)
            XCTAssertEqual(play.session?.id,generated.id)

            let abandonedGeneration = try XCTUnwrap(loading.beginWork())
            loading.abandonPending()
            XCTAssertFalse(loading.pending)
            XCTAssertTrue(loading.beginOpen())
            let nextGeneration = try XCTUnwrap(loading.beginWork())
            if loading.finish(abandonedGeneration) { _ = play.replace(with:fresh) }
            XCTAssertEqual(play.session?.id,generated.id)
            XCTAssertEqual(play.session?.entries,PortableSquarePractice(family:.magic,saved:saved,scope:scope).session?.entries)
            loading.cancel(abandonedGeneration)
            XCTAssertTrue(loading.pending)
            XCTAssertTrue(loading.finish(nextGeneration))
            XCTAssertTrue(play.replace(with:fresh))
            XCTAssertEqual(play.session?.id,fresh.id)
            loading.abandonPending() // no pending work: already-open state remains valid
            XCTAssertTrue(loading.opened)
            XCTAssertFalse(loading.pending)
            XCTAssertFalse(loading.beginOpen())
        }
    }

    /// Derives the answer from the displayed rule, visible clues and symbols.
    /// Never reads Puzzle.solution, a hidden locator or a user-inaccessible move.
    private func visibleSolution(_ game: SquarePractice) -> [Int]? {
        let n = game.size, target = game.magicTotal
        var cells = game.givens
        var unused = Set(game.symbols).subtracting(cells.compactMap { $0 })
        let rows = (0..<n).map { r in (0..<n).map { r*n+$0 } }
        let columns = (0..<n).map { c in (0..<n).map { $0*n+c } }
        let diagonals: [[Int]]
        if game.family == .pandiagonal {
            diagonals = (0..<n).flatMap { start in
                [1, -1].map { d in (0..<n).map { r in r*n+(start+d*r+n)%n } }
            }
        } else {
            diagonals = [(0..<n).map { $0*n+$0 }, (0..<n).map { $0*n+n-1-$0 }]
        }
        let lines = rows + columns + diagonals
        func feasible() -> Bool {
            lines.allSatisfy { line in
                let filled = line.compactMap { cells[$0] }
                let sum = filled.reduce(0,+)
                return filled.count == n ? sum == target : sum < target
            }
        }
        func fill() -> Bool {
            guard feasible() else { return false }
            guard let i = cells.firstIndex(where: { $0 == nil }) else { return true }
            for v in unused.sorted() {
                cells[i] = v
                unused.remove(v)
                if fill() { return true }
                cells[i] = nil
                unused.insert(v)
            }
            return false
        }
        return fill() ? cells.compactMap { $0 } : nil
    }
}
