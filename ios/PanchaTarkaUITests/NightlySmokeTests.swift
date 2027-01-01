import XCTest

/// Only visible player controls and rule clues; never seed or read the app's save.
final class NightlySmokeTests: XCTestCase {
    @MainActor
    func testFreshTodayTreeAndMagicSquarePractice() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        // XCTest launch can return after the brief splash. Require its actual
        // successor (not an injected launch state), with five ready daily leaves.
        let progress = app.staticTexts["0 / 5 solved"]
        XCTAssertTrue(progress.waitForExistence(timeout: 90), "Today tree did not finish its real daily load")
        XCTAssertTrue(progress.isHittable, "Daily tree progress must be visible")
        let leaves = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", not solved"))
        XCTAssertEqual(leaves.count, 5, "Fresh Today must show five actual playable leaves")
        for leaf in leaves.allElementsBoundByIndex {
            XCTAssertTrue(leaf.isHittable && leaf.isEnabled, "Daily leaf must be playable")
        }

        // Native iOS 27 may expose the tab under either a bar or toolbar.
        tap(app.buttons.matching(NSPredicate(format: "label == %@", "Collection")).firstMatch, in: app)
        let family = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Bhadra Ganita, Magic Square")).firstMatch
        tap(family, in: app)
        // Fresh players must see the real first-time rules. Dismiss them
        // through the visible toolbar before trying to interact with the board.
        XCTAssertTrue(app.navigationBars["How to play"].waitForExistence(timeout: 30))
        tap(app.buttons["Done"], in: app)
        let total = app.staticTexts["Sum = 15"]
        XCTAssertTrue(total.waitForExistence(timeout: 90), "Beginner board must render a genuine 3×3 magic square")
        // The classic 3×3 square is the eight symmetries of Lo Shu. Derive
        // the answer only from visible accessible givens, as a player could.
        let cells = (0..<9).map { index in
            app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix(index))).firstMatch
        }
        var givens = [Int?]()
        for (index, cell) in cells.enumerated() {
            XCTAssertTrue(cell.waitForExistence(timeout: 15))
            XCTAssertFalse(cell.frame.isEmpty, "The actual board cell must be laid out")
            let clue = String(cell.label.dropFirst(prefix(index).count))
            if clue == "empty" {
                XCTAssertTrue(cell.isEnabled)
                givens.append(nil)
            } else {
                guard let value = Int(clue) else { XCTFail("Expected a numeric visible given: \(clue)"); return }
                XCTAssertFalse(cell.isEnabled)
                givens.append(value)
            }
        }
        let answers = loShu().filter { board in
            (0..<9).allSatisfy { givens[$0] == nil || givens[$0] == board[$0] }
        }
        XCTAssertEqual(answers.count, 1, "Visible clues must determine one solution")
        guard let solution = answers.first else { return }
        let missing = givens.indices.filter { givens[$0] == nil }
        XCTAssertGreaterThan(missing.count, 1, "Need a real nonterminal move to prove Undo")
        guard let first = missing.first else { return }
        // The clock is a visible time-labelled button, not a hidden test ID.
        // Its label can evolve while running; match the displayed time format.
        let clock = app.buttons.matching(NSPredicate(format: "label MATCHES %@", ".*[0-9]+:[0-9]{2}.*")).firstMatch
        XCTAssertTrue(clock.waitForExistence(timeout: 15))
        XCTAssertFalse(clock.isEnabled, "Clock must not start before a real move")
        enter(solution[first], at: first, cells: cells, app: app)
        let filledFirst = app.buttons[prefix(first) + String(solution[first])]
        XCTAssertTrue(filledFirst.waitForExistence(timeout: 10))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: clock)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 10), .completed)
        tap(clock, in: app)
        let resume = app.buttons["Resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 15))
        XCTAssertFalse(filledFirst.isHittable, "Paused board must not be playable")
        tap(resume, in: app)
        XCTAssertTrue(filledFirst.waitForExistence(timeout: 10), "Pause must preserve the move")
        tap(app.buttons["Undo"], in: app)
        XCTAssertTrue(app.buttons[prefix(first) + "empty"].waitForExistence(timeout: 10))

        enter(solution[first], at: first, cells: cells, app: app)
        XCTAssertTrue(filledFirst.waitForExistence(timeout: 10))
        tap(app.buttons["Restart"], in: app)
        let confirmation = app.sheets.firstMatch
        XCTAssertTrue(confirmation.waitForExistence(timeout: 15), "Restart must ask for confirmation")
        tap(confirmation.buttons["Restart"], in: app)
        XCTAssertTrue(app.buttons[prefix(first) + "empty"].waitForExistence(timeout: 10))
        for (index, clue) in givens.enumerated() where clue != nil {
            XCTAssertTrue(app.buttons[prefix(index) + String(clue!)].exists, "Restart must preserve the same givens")
        }

        for index in missing {
            enter(solution[index], at: index, cells: cells, app: app)
        }
        XCTAssertTrue(app.staticTexts["Solved!"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Play another"].isEnabled)
    }

    private func prefix(_ i: Int) -> String { "Row \(i / 3 + 1), column \(i % 3 + 1), " }

    @MainActor
    private func enter(_ value: Int, at index: Int, cells: [XCUIElement], app: XCUIApplication) {
        tap(cells[index], in: app)
        tap(app.buttons["Enter \(value)"], in: app)
    }

    @MainActor
    private func tap(_ element: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(element.waitForExistence(timeout: 30), "Missing visible control")
        // Scroll normally; never force interactions with clipped controls.
        for _ in 0..<5 where !element.isHittable {
            // Use the element's actual on-screen geometry to choose direction
            // when the board or tool row is below/above the scroll viewport.
            if !element.frame.isEmpty && element.frame.midY < app.frame.midY {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
        }
        XCTAssertTrue(element.isHittable && element.isEnabled)
        element.tap()
    }

    private func loShu() -> [[Int]] {
        var board = [8, 1, 6, 3, 5, 7, 4, 9, 2]
        var result = [[Int]]()
        for _ in 0..<4 {
            result.append(board)
            result.append((0..<9).map { board[($0 / 3) * 3 + 2 - $0 % 3] })
            let prior = board
            board = (0..<9).map { prior[(2 - $0 % 3) * 3 + $0 / 3] }
        }
        return result
    }
}
