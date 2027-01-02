import Foundation

/// Presentation timing only; these fractions draw the emblem, never report
/// game-loading progress. A genuine terminal initial-load signal can release
/// the overlay after its intro, with a bounded fallback to the real home UI.
struct PanchaLaunchTiming {
    // A composed three-second reveal, not a delay after a short animation.
    // The tree draws first; the two wordmarks finish in sequence and get a
    // brief, legible beat together before the measured sweep begins.
    static let introDuration = 3.0
    static let maximumDuration = 5.0
    static let reducedIntroDuration = 0.22
    static let reducedMaximumDuration = 0.9
    static let handoffDuration = 0.90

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
        return Frame(branches: fraction(t, from: 0, duration: 1.30),
                     roots: fraction(t, from: 0.28, duration: 0.92),
                     aerial: fraction(t, from: 0.74, duration: 0.78),
                     nodes: (0..<5).map { fraction(t, from: 0.90 + Double($0) * 0.14, duration: 0.32) },
                     roman: fraction(t, from: 1.36, duration: 0.72),
                     devanagari: fraction(t, from: 2.08, duration: 0.64), glow: pulse)
    }

    struct Frame: Equatable {
        let branches, roots, aerial: Double
        let nodes: [Double]
        let roman, devanagari, glow: Double
    }
}

/// Exact geometry of the two independent splash assets. The destination
/// rectangles are measured in the mounted home rather than guessed from
/// device width, safe areas, or an assumed native tab/sidebar position.
struct PanchaLaunchLayout {
    let emblem: CGRect
    let roman: CGRect
    let devanagari: CGRect

    init(size: CGSize) {
        let width = max(0, size.width), height = max(0, size.height)
        let wide = width >= 560 && width > height * 1.2
        let side = min(wide ? width * 0.42 : width * 0.86,
                       min(wide ? height * 0.84 : height * 0.48, 310))
        let titleWidth = min(wide ? width * 0.42 : width * 0.66, 280)
        let romanHeight = titleWidth * 250 / 1044
        let devWidth = titleWidth * 0.60
        let devHeight = devWidth * 197 / 547
        let titleHeight = romanHeight + 8 + devHeight
        let titleX: CGFloat
        let titleY: CGFloat
        if wide {
            let left = (width - side - 24 - titleWidth) / 2
            emblem = CGRect(x: left, y: (height - side) / 2, width: side, height: side)
            titleX = left + side + 24
            titleY = (height - titleHeight) / 2
        } else {
            let top = (height - side - 10 - titleHeight) / 2
            emblem = CGRect(x: (width - side) / 2, y: top, width: side, height: side)
            titleX = (width - titleWidth) / 2
            titleY = top + side + 10
        }
        roman = CGRect(x: titleX, y: titleY, width: titleWidth, height: romanHeight)
        devanagari = CGRect(x: titleX + (titleWidth - devWidth) / 2,
                            y: titleY + romanHeight + 8, width: devWidth, height: devHeight)
    }

    static func isValid(_ rect: CGRect) -> Bool {
        !rect.isNull && !rect.isInfinite && rect.width > 0 && rect.height > 0 &&
        [rect.minX, rect.minY, rect.width, rect.height].allSatisfy(\.isFinite)
    }

    static func moving(_ source: CGRect, to target: CGRect, progress: Double) -> CGRect {
        let t = CGFloat(min(1, max(0, progress)))
        if t == 0 { return source }
        if t == 1 { return target }
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * t }
        return CGRect(x: mix(source.minX, target.minX), y: mix(source.minY, target.minY),
                      width: mix(source.width, target.width), height: mix(source.height, target.height))
    }
}
