import XCTest
@testable import PanchaPlay

final class PanchaLaunchTimingTests: XCTestCase {
    func testInitialSequenceAlwaysCompletesEvenWhenReadyImmediately() {
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 0, ready: true, reducedMotion: false))
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 2.999, ready: true, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 3.0, ready: true, reducedMotion: false))
        let initial = PanchaLaunchTiming.frame(elapsed: 0, ready: true, reducedMotion: false)
        XCTAssertEqual(initial.branches, 0); XCTAssertEqual(initial.roman, 0)
        XCTAssertEqual(initial.nodes, Array(repeating: 0, count: 5))
        let complete = PanchaLaunchTiming.frame(elapsed: 3.0, ready: true, reducedMotion: false)
        XCTAssertEqual(complete.branches, 1); XCTAssertEqual(complete.roots, 1)
        XCTAssertEqual(complete.aerial, 1); XCTAssertEqual(complete.roman, 1)
        XCTAssertEqual(complete.devanagari, 1); XCTAssertEqual(complete.nodes, Array(repeating: 1, count: 5))
        XCTAssertEqual(complete.glow, 0)
    }

    func testDrawOrderHasFiveNodesAndIndividualWordmarks() {
        let early = PanchaLaunchTiming.frame(elapsed: 1.10, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(early.branches, 0)
        XCTAssertGreaterThan(early.nodes[0], early.nodes[1])
        XCTAssertEqual(early.nodes[4], 0)
        XCTAssertEqual(early.roman, 0); XCTAssertEqual(early.devanagari, 0)
        let lettering = PanchaLaunchTiming.frame(elapsed: 1.70, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(lettering.roman, 0); XCTAssertEqual(lettering.devanagari, 0)
        let second = PanchaLaunchTiming.frame(elapsed: 2.40, ready: false, reducedMotion: false)
        XCTAssertEqual(second.roman, 1); XCTAssertGreaterThan(second.devanagari, 0)
        XCTAssertEqual(second.nodes, Array(repeating: 1, count: 5))
    }

    func testCompletedBrandGetsAReadableBeatAndHandoffDoesNotRush() {
        // At 2.6s the final word is still being revealed, not paused on a
        // completed logo or already flying to the home title.
        let finalReveal = PanchaLaunchTiming.frame(elapsed: 2.60, ready: true, reducedMotion: false)
        XCTAssertEqual(finalReveal.roman, 1)
        XCTAssertGreaterThan(finalReveal.devanagari, 0)
        XCTAssertLessThan(finalReveal.devanagari, 1)
        let complete = PanchaLaunchTiming.frame(elapsed: 2.73, ready: true, reducedMotion: false)
        XCTAssertEqual(complete.roman, 1)
        XCTAssertEqual(complete.devanagari, 1)
        XCTAssertEqual(complete.nodes, Array(repeating: 1, count: 5))
        XCTAssertEqual(complete, PanchaLaunchTiming.frame(elapsed: 2.999, ready: true, reducedMotion: false))
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 2.999, ready: true, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 3.0, ready: true, reducedMotion: false))
        XCTAssertEqual(PanchaLaunchTiming.handoffDuration, 0.90)
        XCTAssertEqual(PanchaLaunchTiming.fraction(0.45, from: 0, duration: PanchaLaunchTiming.handoffDuration), 0.5, accuracy: 0.001)
        XCTAssertLessThan(PanchaLaunchTiming.fraction(0.65, from: 0, duration: PanchaLaunchTiming.handoffDuration), 1)
        XCTAssertEqual(PanchaLaunchTiming.fraction(0.90, from: 0, duration: PanchaLaunchTiming.handoffDuration), 1)
    }

    func testIntroNeverRestartsWhenReadinessChanges() {
        for t in stride(from: 0.0, through: 3.0, by: 0.05) {
            XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: t, ready: true, reducedMotion: false),
                           PanchaLaunchTiming.frame(elapsed: t, ready: false, reducedMotion: false))
        }
        let complete = PanchaLaunchTiming.frame(elapsed: 3.0, ready: true, reducedMotion: false)
        XCTAssertEqual(complete, PanchaLaunchTiming.frame(elapsed: 5.1, ready: true, reducedMotion: false))
    }

    func testOnlyGenuinePendingUsesGlowAndBoundedWait() {
        XCTAssertFalse(PanchaLaunchTiming.shouldHandoff(elapsed: 3.6, ready: false, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 3.6, ready: true, reducedMotion: false))
        XCTAssertTrue(PanchaLaunchTiming.shouldHandoff(elapsed: 5.0, ready: false, reducedMotion: false))
        let pending = PanchaLaunchTiming.frame(elapsed: 3.6, ready: false, reducedMotion: false)
        XCTAssertGreaterThan(pending.glow, 0); XCTAssertLessThanOrEqual(pending.glow, 0.16)
        XCTAssertEqual(pending.branches, 1); XCTAssertEqual(pending.roman, 1); XCTAssertEqual(pending.devanagari, 1)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 3.6, ready: true, reducedMotion: false).glow, 0)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 1.0, ready: false, reducedMotion: false).glow, 0)
        XCTAssertEqual(PanchaLaunchTiming.frame(elapsed: 5.0, ready: false, reducedMotion: false).glow, 0)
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

    func testBanyanSweepLandsAtMeasuredTodayTree() {
        for size in [CGSize(width: 320, height: 600), CGSize(width: 390, height: 844),
                     CGSize(width: 1024, height: 768), CGSize(width: 844, height: 390)] {
            let source = PanchaLaunchLayout(size: size).emblem
            let target = CGRect(x: 18, y: 96, width: min(size.width - 36, 520), height: 288)
            XCTAssertEqual(PanchaLaunchLayout.moving(source, to: target, progress: 0), source)
            XCTAssertEqual(PanchaLaunchLayout.moving(source, to: target, progress: 1), target)
            for tick in 0...10 {
                let frame = PanchaLaunchLayout.moving(source, to: target, progress: Double(tick) / 10)
                XCTAssertTrue(PanchaLaunchLayout.isValid(frame))
            }
        }
    }

    func testIndependentWordmarksLandExactlyOnMeasuredHeaderFrames() {
        for size in [CGSize(width: 320, height: 600), CGSize(width: 390, height: 844),
                     CGSize(width: 1024, height: 768), CGSize(width: 844, height: 390)] {
            let layout = PanchaLaunchLayout(size: size)
            for frame in [layout.emblem, layout.roman, layout.devanagari] {
                XCTAssertTrue(PanchaLaunchLayout.isValid(frame))
                XCTAssertGreaterThanOrEqual(frame.minX, 0)
                XCTAssertGreaterThanOrEqual(frame.minY, 0)
                XCTAssertLessThanOrEqual(frame.maxX, size.width)
                XCTAssertLessThanOrEqual(frame.maxY, size.height)
            }
            XCTAssertFalse(layout.roman.intersects(layout.devanagari))
            let stacked = size.width < 360
            let romanTarget = CGRect(x: stacked ? 56 : 28, y: 74, width: 208, height: 208 * 250 / 1044)
            let devanagariTarget = CGRect(x: stacked ? 108 : 248, y: stacked ? 128 : 80,
                                         width: 104, height: 104 * 197 / 547)
            for (source, target) in [(layout.roman, romanTarget), (layout.devanagari, devanagariTarget)] {
                XCTAssertEqual(PanchaLaunchLayout.moving(source, to: target, progress: 0), source)
                XCTAssertEqual(PanchaLaunchLayout.moving(source, to: target, progress: 1), target)
                let midpoint = PanchaLaunchLayout.moving(source, to: target, progress: 0.5)
                XCTAssertEqual(midpoint.midX, (source.midX + target.midX) / 2, accuracy: 0.001)
                XCTAssertEqual(midpoint.midY, (source.midY + target.midY) / 2, accuracy: 0.001)
                XCTAssertEqual(midpoint.width, (source.width + target.width) / 2, accuracy: 0.001)
                XCTAssertTrue(PanchaLaunchLayout.isValid(midpoint))
            }
        }
        XCTAssertFalse(PanchaLaunchLayout.isValid(.null))
        XCTAssertFalse(PanchaLaunchLayout.isValid(.zero))
    }
}
