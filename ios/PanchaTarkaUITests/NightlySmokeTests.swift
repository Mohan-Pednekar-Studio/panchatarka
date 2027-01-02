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
        let search = app.textFields["Search puzzles"]
        let friends = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Friends")).firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 20))
        XCTAssertTrue(search.isHittable, "Collection search must be immediately reachable")
        XCTAssertTrue(friends.waitForExistence(timeout: 20))
        XCTAssertTrue(friends.isHittable, "The real Friends entry must remain reachable below search")
        XCTAssertLessThan(search.frame.midY, friends.frame.midY, "Search belongs before the social entry")
        tap(search, in: app)
        search.typeText("Bhadra\n") // normal Search submission dismisses the keyboard
        let family = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Bhadra Ganita, Magic Square")).firstMatch
        tap(family, in: app)
        // Fresh players must see the real first-time rules. Dismiss them
        // through the visible toolbar before trying to interact with the board.
        XCTAssertTrue(app.navigationBars["How to play"].waitForExistence(timeout: 30))
        let ruleTitle = app.staticTexts.matching(NSPredicate(format: "label == %@", "Bhadra Ganita"))
        let regionalTitle = app.staticTexts.matching(NSPredicate(format: "label == %@", "भद्रगणित"))
        let ruleCopy = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Use every number once."))
        XCTAssertTrue(ruleTitle.allElementsBoundByIndex.contains(where: \.isHittable), "Rules show the actual puzzle title")
        XCTAssertTrue(regionalTitle.allElementsBoundByIndex.contains(where: \.isHittable), "Rules keep the regional title visible")
        XCTAssertTrue(ruleCopy.allElementsBoundByIndex.contains(where: \.isHittable), "Rules keep the actual instructions visible")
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
        let check = app.buttons["Check"]
        let hints = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Hint"))
        let hint = hints.firstMatch
        let navigation = app.navigationBars.firstMatch
        XCTAssertTrue(navigation.waitForExistence(timeout: 15))
        XCTAssertTrue(check.waitForExistence(timeout: 15))
        XCTAssertTrue(hint.waitForExistence(timeout: 15)) // don't spend a Leaf just to locate it
        XCTAssertEqual(hints.count, 1)
        // Actual geometry, not a test-only ID: help and clock live in the top
        // native bar. Undo remains under the board (used normally below).
        for control in [clock, check, hint] {
            XCTAssertFalse(control.frame.isEmpty)
            XCTAssertLessThanOrEqual(control.frame.midY, navigation.frame.maxY)
            XCTAssertLessThan(control.frame.midY, total.frame.midY)
        }
        XCTAssertTrue(check.isHittable && check.isEnabled)
        tap(check, in: app)
        let feedback = app.staticTexts["No rule conflicts so far."]
        XCTAssertTrue(feedback.waitForExistence(timeout: 15), "Check still reports actual rule feedback")
        for _ in 0..<5 where !feedback.isHittable { app.swipeUp() }
        XCTAssertTrue(feedback.isHittable, "Rule feedback must be visible through normal scrolling")
        tap(check, in: app)
        let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: feedback)
        XCTAssertEqual(XCTWaiter.wait(for: [closed], timeout: 10), .completed)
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

        // The actual visible keypad and correction controls must leave
        // the board and real elapsed clock consistent, even taking older edits back.
        let known = givens.compactMap { $0 }
        guard missing.count > 1, known.count > 1 else {
            XCTFail("Need two editable cells and two visible givens")
            return
        }
        let second = missing[1], wrongA = known[0], wrongB = known[1]
        XCTAssertTrue(clock.isHittable && clock.isEnabled)
        let beforeReadStart = ProcessInfo.processInfo.systemUptime
        guard let before = clockSeconds(clock.label) else {
            XCTFail("Expected the visible running clock")
            return
        }
        let beforeReadEnd = ProcessInfo.processInfo.systemUptime
        enter(wrongA, at: first, cells: cells, app: app)
        enter(wrongB, at: second, cells: cells, app: app)
        enter(wrongB, at: first, cells: cells, app: app) // overwrite an earlier entry
        XCTAssertTrue(app.buttons[prefix(first) + String(wrongB)].waitForExistence(timeout: 10))
        tap(cells[second], in: app)
        tap(app.buttons["Erase"], in: app)
        XCTAssertTrue(app.buttons[prefix(second) + "empty"].waitForExistence(timeout: 10))
        for (index, expected) in [(second, String(wrongB)), (first, String(wrongA)),
                                  (second, "empty"), (first, "empty")] {
            tap(app.buttons["Undo"], in: app)
            XCTAssertTrue(app.buttons[prefix(index) + expected].waitForExistence(timeout: 10))
        }
        XCTAssertTrue(clock.isHittable && clock.isEnabled)
        let afterReadStart = ProcessInfo.processInfo.systemUptime
        guard let after = clockSeconds(clock.label) else {
            XCTFail("Expected the real clock after corrections")
            return
        }
        let afterReadEnd = ProcessInfo.processInfo.systemUptime
        // Allow display rounding/refresh, not accumulated per-edit penalties.
        // The read-time brackets account for XCTest's accessibility calls.
        let observed = after - before
        XCTAssertGreaterThanOrEqual(observed, max(0, Int(floor(afterReadStart - beforeReadEnd)) - 2))
        XCTAssertLessThanOrEqual(observed, Int(ceil(afterReadEnd - beforeReadStart)) + 2)
        XCTAssertFalse(app.buttons["Resume"].exists)

        for index in missing {
            enter(solution[index], at: index, cells: cells, app: app)
        }
        XCTAssertTrue(app.staticTexts["Solved!"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Play another"].isEnabled)
    }

    @MainActor
    func testTodayDifficultyAccessoryKeepsSelectionAndScope() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let progress = app.staticTexts["0 / 5 solved"]
        XCTAssertTrue(progress.waitForExistence(timeout: 90))

        let beginner = app.buttons["Beginner"]
        let beginnerMenu = app.buttons["Difficulty: Beginner"]
        let initial = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            beginner.isHittable || beginnerMenu.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [initial], timeout: 20), .completed)
        let trigger = beginner.isHittable ? beginner : beginnerMenu
        // A 27.x iPhone Nightly must use the actual native bottom accessory,
        // not a second copy of the old top-of-page selector.
        XCTAssertGreaterThan(trigger.frame.midY, app.frame.midY)
        XCTAssertEqual([beginner, beginnerMenu].filter(\.isHittable).count, 1)
        if beginnerMenu.isHittable { tap(beginnerMenu, in: app) }
        tap(app.buttons["Easy"], in: app)

        let easyChip = app.buttons["Easy"]
        let easyMenu = app.buttons["Difficulty: Easy"]
        let selected = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (easyChip.isHittable && easyChip.isSelected) || easyMenu.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 20), .completed)
        XCTAssertTrue(progress.waitForExistence(timeout: 90))
        XCTAssertTrue(progress.isHittable)

        tap(app.buttons["Collection"], in: app)
        XCTAssertTrue(app.staticTexts["The collection"].waitForExistence(timeout: 20))
        let hidden = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            !easyChip.isHittable && !easyMenu.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [hidden], timeout: 20), .completed)
        tap(app.buttons["Today"], in: app)
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (easyChip.isHittable && easyChip.isSelected) || easyMenu.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 20), .completed)
        XCTAssertTrue(progress.waitForExistence(timeout: 90))

        // Enter an actual leaf through its normal route. That board's visible
        // badge must show the chosen difficulty and the Today control must be gone.
        let leaf = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", ", not solved")).firstMatch
        tap(leaf, in: app)
        if app.navigationBars["How to play"].waitForExistence(timeout: 5) {
            tap(app.buttons["Done"], in: app)
        }
        let badge = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "Easy difficulty")).firstMatch
        // The header exists even while opening or after preparation fails.
        // Undo is rendered only with an actual, admitted board adapter. Wait
        // for it before treating the visible badge as loaded-board evidence.
        let undo = app.buttons["Undo"]
        XCTAssertTrue(undo.waitForExistence(timeout: 90), "The actual Daily board must finish loading")
        let visibleBadge = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            badge.isHittable
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [visibleBadge], timeout: 20), .completed,
                       "The actual loaded Easy difficulty badge must be visible")
        // The board tool may sit below the viewport, particularly on smaller
        // devices. Reveal it through the normal scroll gesture, never a force tap.
        for _ in 0..<5 where !undo.isHittable {
            if !undo.frame.isEmpty && undo.frame.midY < app.frame.midY {
                app.swipeDown()
            } else {
                app.swipeUp()
            }
        }
        XCTAssertTrue(undo.isHittable, "The loaded board's normal Undo control must be visible")
        XCTAssertFalse(app.buttons["Reload puzzle"].exists)
        XCTAssertFalse(easyChip.isHittable || easyMenu.isHittable)
    }

    @MainActor
    func testSettingsFromEveryRootAndPreferencesPersist() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let progress = app.staticTexts["0 / 5 solved"]
        XCTAssertTrue(progress.waitForExistence(timeout: 90))
        let todayGearY = openSettings(app)
        let haptics = app.switches["Haptic feedback"]
        let sound = app.switches["Sound effects"]
        XCTAssertTrue(haptics.waitForExistence(timeout: 20))
        XCTAssertTrue(sound.waitForExistence(timeout: 20))
        guard let initialHaptics = haptics.value as? String,
              let initialSound = sound.value as? String else {
            XCTFail("Visible native switches must expose their current values")
            return
        }
        XCTAssertTrue(["0", "1"].contains(initialHaptics))
        XCTAssertTrue(["0", "1"].contains(initialSound))
        tap(haptics, in: app)
        tap(sound, in: app)
        let changedHaptics = initialHaptics == "1" ? "0" : "1"
        let changedSound = initialSound == "1" ? "0" : "1"
        XCTAssertEqual(haptics.value as? String, changedHaptics)
        XCTAssertEqual(sound.value as? String, changedSound)
        closeSettings(app)
        XCTAssertTrue(progress.waitForExistence(timeout: 20))

        for (tab, title) in [("Explore", "Discover India’s puzzle traditions"), ("Collection", "The collection")] {
            tap(app.buttons[tab], in: app)
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 20))
            let rootGearY = openSettings(app)
            if let todayGearY, let rootGearY {
                // The compact header is shared, with Today retaining its tighter
                // vertical page inset. Compare real visible gear geometry.
                XCTAssertEqual(rootGearY, todayGearY, accuracy: 24, "Root settings gear should stay in the same top row")
            }
            XCTAssertTrue(haptics.waitForExistence(timeout: 20))
            XCTAssertEqual(haptics.value as? String, changedHaptics)
            XCTAssertEqual(sound.value as? String, changedSound)
            closeSettings(app)
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 20))
        }

        // Relaunch normally, and verify the actual switches rather than reading
        // the preferences store. Restore the previous values for other tests.
        app.terminate()
        app.launch()
        XCTAssertTrue(progress.waitForExistence(timeout: 90))
        openSettings(app)
        XCTAssertTrue(haptics.waitForExistence(timeout: 20))
        XCTAssertEqual(haptics.value as? String, changedHaptics)
        XCTAssertEqual(sound.value as? String, changedSound)
        tap(haptics, in: app)
        tap(sound, in: app)
        XCTAssertEqual(haptics.value as? String, initialHaptics)
        XCTAssertEqual(sound.value as? String, initialSound)
        closeSettings(app)
        XCTAssertTrue(progress.waitForExistence(timeout: 20))
    }

    @MainActor
    @discardableResult
    private func openSettings(_ app: XCUIApplication) -> CGFloat? {
        let gears = app.buttons.matching(NSPredicate(format: "label == %@", "Settings"))
        let visible = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            gears.allElementsBoundByIndex.filter(\.isHittable).count == 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [visible], timeout: 20), .completed)
        guard let gear = gears.allElementsBoundByIndex.first(where: \.isHittable) else {
            XCTFail("A visible Settings gear must exist on this root")
            return nil
        }
        XCTAssertLessThan(gear.frame.midY, app.frame.midY, "Settings belongs at the root heading")
        XCTAssertGreaterThanOrEqual(gear.frame.width, 44)
        XCTAssertGreaterThanOrEqual(gear.frame.height, 44)
        let rootY = gear.frame.midY
        tap(gear, in: app)
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.buttons["Difficulty: Beginner"].isHittable)
        XCTAssertFalse(app.buttons["Beginner"].isHittable)
        return rootY
    }

    @MainActor
    private func closeSettings(_ app: XCUIApplication) {
        // A pushed page uses the system back control, not an extra Done sheet.
        tap(app.navigationBars["Settings"].buttons.firstMatch, in: app)
    }

    private func clockSeconds(_ label: String) -> Int? {
        guard let range = label.range(of: #"[0-9]+:[0-9]{2}(?::[0-9]{2})?"#, options: .regularExpression)
        else { return nil }
        let parts = label[range].split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 || parts.count == 3 else { return nil }
        return parts.reduce(0) { $0 * 60 + $1 }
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
