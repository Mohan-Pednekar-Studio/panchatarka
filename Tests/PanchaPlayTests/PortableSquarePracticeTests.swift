import XCTest
@testable import PanchaPlay
import PuzzleMechanics

final class PortableSquarePracticeTests: XCTestCase {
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
            }
        }
    }

    func testCorruptSaveAndCrossFamilyReplacementDoNotOverwrite() throws {
        let magic = try XCTUnwrap(SquarePractice.generate(family: .magic, difficulty: .beginner, seed: 12345))
        let pandiagonal = try XCTUnwrap(SquarePractice.generate(family: .pandiagonal, difficulty: .easy, seed: 12345))
        var play = PortableSquarePractice(family: .magic, saved: Data("bad".utf8))
        XCTAssertTrue(play.unreadableSave)
        XCTAssertNil(play.snapshot)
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
        let refused=PortableSquarePractice(family: .magic, saved: try XCTUnwrap(other.snapshotData()), scope: .watch)
        XCTAssertTrue(refused.unreadableSave)
        XCTAssertNil(refused.snapshot)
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
