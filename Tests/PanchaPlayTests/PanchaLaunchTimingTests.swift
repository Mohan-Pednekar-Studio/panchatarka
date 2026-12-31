import XCTest
@testable import PanchaPlay

final class PanchaLaunchTimingTests: XCTestCase {
    func testInitialSequenceAlwaysCompletesEvenWhenReadyImmediately() {
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 0, ready: true, reducedMotion: false))
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 1.899, ready: true, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 1.9, ready: true, reducedMotion: false))
        let initial = PanchaLaunchTiming.frame(elapsed: 0, ready: true, reducedMotion: false)
        XCTAssertEqual(initial.branches, 0); XCTAssertEqual(initial.roman, 0)
        XCTAssertEqual(initial.nodes, Array(repeating: 0, count: 5))
        let complete = PanchaLaunchTiming.frame(elapsed: 1.9, ready: true, reducedMotion: false)
        XCTAssertEqual(complete.branches, 1); XCTAssertEqual(complete.roots, 1)
        XCTAssertEqual(complete.aerial, 1); XCTAssertEqual(complete.roman, 1)
        XCTAssertEqual(complete.devanagari, 1); XCTAssertEqual(complete.nodes, Array(repeating: 1, count: 5))
        XCTAssertEqual(complete.glow, 0)
    }

    func testDrawOrderHasFiveNodesAndIndividualWordmarks() {
        let early = PanchaLaunchTiming.frame(elapsed: 0.8, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(early.branches, 0)
        XCTAssertGreaterThan(early.nodes[0], early.nodes[1])
        XCTAssertEqual(early.nodes[4], 0)
        XCTAssertEqual(early.roman, 0); XCTAssertEqual(early.devanagari, 0)
        let lettering = PanchaLaunchTiming.frame(elapsed: 1.1, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(lettering.roman, 0); XCTAssertEqual(lettering.devanagari, 0)
        let second = PanchaLaunchTiming.frame(elapsed: 1.5, ready: false, reducedMotion: false)
        XCTAssertEqual(second.roman, 1); XCTAssertGreaterThan(second.devanagari, 0)
        XCTAssertEqual(second.nodes, Array(repeating: 1, count: 5))
    }

    func testOnlyGenuinePendingUsesGlowAndBoundedWait() {
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 2.5, ready: false, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 2.5, ready: true, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 4.0, ready: false, reducedMotion: false))
        let pending = PanchaLaunchTiming.frame(elapsed: 2.5, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(pending.glow, 0); XCTAssertLessThanOrEqual(pending.glow, 0.16)
        XCTAssertEqual(pending.branches, 1); XCTAssertEqual(pending.roman, 1); XCTAssertEqual(pending.devanagari, 1)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 2.5, ready: true, reducedMotion: false).glow, 0)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 1.0, ready: false, reducedMotion: false).glow, 0)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 4.0, ready: false, reducedMotion: false).glow, 0)
    }

    func testReducedMotionIsStaticAndShortWithBoundedFallback() {
        let staticFrame = PanchaLaunchTiming.frame(elapsed: 0, ready: false, reducedMotion: true)
        XCTAssertEqual(staticFrame.branches, 1); XCTAssertEqual(staticFrame.roots, 1)
        XCTAssertEqual(staticFrame.aerial, 1); XCTAssertEqual(staticFrame.nodes, Array(repeating: 1, count: 5))
        XCTAssertEqual(staticFrame.roman, 1); XCTAssertEqual(staticFrame.devanagari, 1); XCTAssertEqual(staticFrame.glow, 0)
        XCTAssertEqual(staticFrame, PanchaLaunchTiming.frame(elapsed: 0.5, ready: false, reducedMotion: true))
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 0.21, ready: true, reducedMotion: true))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 0.22, ready: true, reducedMotion: true))
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 0.22, ready: false, reducedMotion: true))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 0.9, ready: false, reducedMotion: true))
    }
}
