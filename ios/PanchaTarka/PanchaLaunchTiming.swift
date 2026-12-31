import Foundation

/// Presentation timing only; these fractions draw the emblem, never report
/// game-loading progress. A genuine terminal initial-load signal can release
/// the overlay after its intro, with a bounded fallback to the real home UI.
struct PanchaLaunchTiming {
    static let introDuration = 1.9
    static let maximumDuration = 4.0
    static let reducedIntroDuration = 0.22
    static let reducedMaximumDuration = 0.9
    static let handoffDuration = 0.40

    static func shouldHandoff(elapsed: Double, ready: Bool, reducedMotion: Bool) -> Bool {
        let intro = reducedMotion ? reducedIntroDuration : introDuration
        let limit = reducedMotion ? reducedMaximumDuration : maximumDuration
        return elapsed >= intro && (ready || elapsed >= limit)
    }

    static func fraction(_ elapsed: Double, from start: Double, duration: Double) -> Double {
        let linear = min(1, max(0, (elapsed - start) / duration))
        return linear * linear * (3 - 2 * linear)
    }

    static func frame(elapsed: Double, ready: Bool, reducedMotion: Bool) -> Frame {
        if reducedMotion {
            return Frame(branches: 1, roots: 1, aerial: 1,
                         nodes: Array(repeating: 1, count: 5), roman: 1, devanagari: 1, glow: 0)
        }
        let t = max(0, elapsed)
        // Glow is only waiting for an actual initial load, never a percentage.
        let waiting = t >= introDuration && !ready && t < maximumDuration
        let pulse = waiting ? 0.16 * (1 - cos(2 * .pi * (t - introDuration) / 1.6)) / 2 : 0
        return Frame(branches: fraction(t, from: 0, duration: 0.94),
                     roots: fraction(t, from: 0.20, duration: 0.72),
                     aerial: fraction(t, from: 0.55, duration: 0.63),
                     nodes: (0..<5).map { fraction(t, from: 0.66 + Double($0) * 0.10, duration: 0.25) },
                     roman: fraction(t, from: 0.91, duration: 0.57),
                     devanagari: fraction(t, from: 1.24, duration: 0.56), glow: pulse)
    }

    struct Frame: Equatable {
        let branches, roots, aerial: Double
        let nodes: [Double]
        let roman, devanagari, glow: Double
    }
}
