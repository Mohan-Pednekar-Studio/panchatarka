import SwiftUI
import Observation

/// Scene-local measured title destinations. The actual mounted title views
/// publish their frames even while their artwork is visually concealed.
@MainActor @Observable final class PanchaLaunchDestination {
    var roman: CGRect = .null
    var devanagari: CGRect = .null
    var tree: CGRect = .null
    var isMeasured: Bool {
        PanchaLaunchLayout.isValid(roman) && PanchaLaunchLayout.isValid(devanagari)
    }
}

extension EnvironmentValues {
    @Entry var panchaLaunchDestination: PanchaLaunchDestination? = nil
    @Entry var panchaLaunchTitleHidden = false
    @Entry var panchaLaunchTreeHidden = false
    @Entry var panchaLaunchLanding = false
}

/// Keep the existing home mounted and start the handoff only after the
/// complete intro and both real title positions have been measured.
@MainActor struct PanchaLaunchContainer<Content: View>: View {
    let ready: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: ContinuousClock.Instant?
    @State private var readyLatched = false
    @State private var handoffStartedAt: ContinuousClock.Instant?
    @State private var overlayVisible = true
    @State private var treeArriving = false
    @State private var destination = PanchaLaunchDestination()

    init(ready: Bool, @ViewBuilder content: () -> Content) {
        self.ready = ready
        self.content = content()
    }

    private func secondsSince(_ start: ContinuousClock.Instant?) -> Double {
        guard let start else { return 0 }
        let parts = start.duration(to: ContinuousClock.now).components
        return max(0, Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }

    private var elapsed: Double { secondsSince(startedAt) }

    var body: some View {
        ZStack {
            content
                .environment(\.panchaLaunchDestination, overlayVisible ? destination : nil)
                .environment(\.panchaLaunchTitleHidden, overlayVisible)
                .environment(\.panchaLaunchTreeHidden, overlayVisible && !treeArriving)
                .disabled(overlayVisible)
                .allowsHitTesting(!overlayVisible)
                .accessibilityHidden(overlayVisible)
            if overlayVisible {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { _ in
                    let drawing = PanchaLaunchTiming.frame(elapsed: elapsed, ready: readyLatched || ready,
                                                         reducedMotion: reduceMotion)
                    let progress = handoffStartedAt == nil ? 0 : PanchaLaunchTiming.fraction(
                        secondsSince(handoffStartedAt), from: 0, duration: PanchaLaunchTiming.handoffDuration)
                    PanchaLaunchArtwork(drawing: drawing, progress: progress,
                                         romanTarget: destination.roman, devanagariTarget: destination.devanagari,
                                         treeTarget: destination.tree, waiting: !(readyLatched || ready))
                }
                .zIndex(1)
            }
        }
        .onChange(of: ready, initial: true) { _, value in
            if value { readyLatched = true }
        }
        .task { await runIntro() }
    }

    private func runIntro() async {
        guard overlayVisible else { return }
        if startedAt == nil { startedAt = ContinuousClock.now }
        if ready { readyLatched = true }
        if handoffStartedAt == nil {
            while !PanchaLaunchTiming.shouldHandoff(elapsed: elapsed, ready: readyLatched || ready,
                                                   reducedMotion: reduceMotion) ||
                    (!reduceMotion && !destination.isMeasured && elapsed < PanchaLaunchTiming.maximumDuration) {
                do { try await Task.sleep(nanoseconds: 40_000_000) }
                catch { return }
            }
            guard !Task.isCancelled else { return }
            // Never trap the player or animate to a guessed location. Reduced
            // Motion and an unavailable destination use an immediate handoff.
            if reduceMotion || !destination.isMeasured {
                overlayVisible = false
                return
            }
            handoffStartedAt = ContinuousClock.now
        }
        // Reveal the actual tree, including its interactive leaves, as the
        // moving artwork reaches the measured destination. The final overlay
        // frame is transparent over the already-visible Today tree.
        let landingLead = PanchaLaunchTiming.handoffDuration * 0.72
        let untilLanding = max(0, landingLead - secondsSince(handoffStartedAt))
        do { try await Task.sleep(nanoseconds: UInt64(untilLanding * 1_000_000_000)) }
        catch { return }
        guard !Task.isCancelled else { return }
        withAnimation(.linear(duration: PanchaLaunchTiming.handoffDuration * 0.28)) {
            treeArriving = true
        }
        // Hold the exact terminal frame before revealing the real header in
        // the same state update that removes the overlay (no opacity gap).
        let remaining = max(0, PanchaLaunchTiming.handoffDuration - secondsSince(handoffStartedAt))
        do { try await Task.sleep(nanoseconds: UInt64((remaining + 0.032) * 1_000_000_000)) }
        catch { return }
        guard !Task.isCancelled else { return }
        overlayVisible = false
    }
}

private struct PanchaLaunchArtwork: View {
    let drawing: PanchaLaunchTiming.Frame
    let progress: Double
    let romanTarget: CGRect
    let devanagariTarget: CGRect
    let treeTarget: CGRect
    let waiting: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let source = PanchaLaunchLayout(size: proxy.size)
            let origin = proxy.frame(in: .global).origin
            let roman = moving(source.roman, target: romanTarget, origin: origin)
            let devanagari = moving(source.devanagari, target: devanagariTarget, origin: origin)
            let hasTree = PanchaLaunchLayout.isValid(treeTarget)
            let tree = moving(source.emblem, target: treeTarget, origin: origin)
            ZStack {
                if hasTree {
                    // One moving silhouette: the gold emblem expands and its
                    // canopy grows into the exact Today background. The
                    // destination is concealed until the terminal frame.
                    ZStack {
                        BanyanArtwork(palette: PanchaPalette(scheme))
                            .opacity(progress)
                        PanchaBanyanEmblem(drawing: drawing)
                            .opacity(1 - progress)
                    }
                    .frame(width: tree.width, height: tree.height)
                    .position(x: tree.midX, y: tree.midY)
                    .opacity(1 - PanchaLaunchTiming.fraction(progress, from: 0.80, duration: 0.20))
                    .accessibilityHidden(true)
                } else {
                    // Public collection, load failure and accessible list
                    // have no Today tree destination.
                    PanchaBanyanEmblem(drawing: drawing)
                        .frame(width: source.emblem.width, height: source.emblem.height)
                        .scaleEffect(1 - 0.30 * progress)
                        .opacity(1 - progress)
                        .position(x: source.emblem.midX, y: source.emblem.midY)
                }
                revealedWordmark("BrandWordmarkRoman", progress: drawing.roman, frame: roman)
                revealedWordmark("BrandWordmarkDevanagari", progress: drawing.devanagari, frame: devanagari)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color("LaunchBackground").opacity(1 - progress).ignoresSafeArea())
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "PanchaTarka, पंचतर्क. Preparing daily puzzles." : "PanchaTarka, पंचतर्क")
        .accessibilityAddTraits(.isHeader)
    }

    private func moving(_ source: CGRect, target: CGRect, origin: CGPoint) -> CGRect {
        guard PanchaLaunchLayout.isValid(target) else { return source }
        return PanchaLaunchLayout.moving(source, to: target.offsetBy(dx: -origin.x, dy: -origin.y),
                                         progress: progress)
    }

    private func revealedWordmark(_ asset: String, progress: Double, frame: CGRect) -> some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .frame(width: frame.width, height: frame.height)
            .mask(alignment: .leading) {
                Rectangle().scaleEffect(x: CGFloat(progress), y: 1, anchor: .leading)
            }
            .position(x: frame.midX, y: frame.midY)
            .accessibilityHidden(true)
    }
}

/// Original banyan geometry from docs/app-icon.svg; cropped to its emblem,
/// not the icon background. Five traditional branch nodes, never planets.
private struct PanchaBanyanEmblem: View {
    let drawing: PanchaLaunchTiming.Frame
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            draw(context, size: size)
        }
        .accessibilityHidden(true)
    }

    private func draw(_ context: GraphicsContext, size: CGSize) {
        let palette = PanchaPalette(scheme)
        let unit = min(size.width, size.height) / 800
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: (x - 112) * unit + (size.width - unit * 800) / 2,
                    y: (y - 112) * unit + (size.height - unit * 800) / 2)
        }
        func ring(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
            let center = point(x, y), r = radius * unit
            return Path(ellipseIn: CGRect(x: center.x-r, y: center.y-r, width: 2*r, height: 2*r))
        }
        let halo = ring(512, 488, 370)
        context.stroke(halo, with: .color(palette.gold.opacity(0.18)), lineWidth: 3 * unit)
        if drawing.glow > 0 {
            context.stroke(halo, with: .color(palette.gold.opacity(drawing.glow)), lineWidth: 8 * unit)
        }
        stroke(branches(point), progress: drawing.branches, width: 34 * unit, in: context, color: palette.gold)
        stroke(roots(point), progress: drawing.roots, width: 21 * unit, in: context, color: palette.gold)
        stroke(aerial(point), progress: drawing.aerial, width: 12 * unit, in: context, color: palette.gold)

        let nodes: [(CGFloat, CGFloat, CGFloat)] = [(512,240,48),(340,310,43),(684,310,43),(250,418,39),(774,418,39)]
        let fill = scheme == .dark ? Color(red: 0.97, green: 0.83, blue: 0.58) : Color(red: 0.89, green: 0.67, blue: 0.30)
        for (index, node) in nodes.enumerated() {
            let progress = drawing.nodes[index]
            guard progress > 0 else { continue }
            let circle = ring(node.0, node.1, node.2 * CGFloat(0.74 + 0.26 * progress))
            context.fill(circle, with: .color(fill.opacity(progress)))
            context.stroke(circle, with: .color(palette.accent.opacity(progress)), lineWidth: 10 * unit)
        }
        for (x,y) in [(250.0,620.0),(340.0,572.0),(684.0,572.0),(774.0,620.0)] {
            context.fill(ring(CGFloat(x), CGFloat(y), 14), with: .color(palette.gold.opacity(drawing.aerial)))
        }
    }

    private func stroke(_ path: Path, progress: Double, width: CGFloat,
                        in context: GraphicsContext, color: Color) {
        guard progress > 0 else { return }
        let stroke = StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
        context.stroke(path.trimmedPath(from: 0, to: CGFloat(progress)), with: .color(color), style: stroke)
    }

    private func branches(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var path = Path()
        path.move(to: p(512,750)); path.addLine(to: p(512,448))
        path.addQuadCurve(to: p(512,240), control: p(512,356))
        path.move(to: p(512,508)); path.addQuadCurve(to: p(340,310), control: p(435,380))
        path.move(to: p(512,508)); path.addQuadCurve(to: p(684,310), control: p(589,380))
        path.move(to: p(512,548)); path.addQuadCurve(to: p(250,418), control: p(365,482))
        path.move(to: p(512,548)); path.addQuadCurve(to: p(774,418), control: p(659,482))
        return path
    }

    private func roots(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var path = Path()
        path.move(to: p(512,750)); path.addQuadCurve(to: p(365,730), control: p(431,700))
        path.move(to: p(512,750)); path.addQuadCurve(to: p(659,730), control: p(593,700))
        path.move(to: p(512,750)); path.addQuadCurve(to: p(430,842), control: p(460,800))
        path.move(to: p(512,750)); path.addQuadCurve(to: p(594,842), control: p(564,800))
        path.move(to: p(512,750)); path.addLine(to: p(512,858))
        return path
    }

    private func aerial(_ p: (CGFloat, CGFloat) -> CGPoint) -> Path {
        var path = Path()
        path.move(to: p(340,310)); path.addLine(to: p(340,572))
        path.move(to: p(684,310)); path.addLine(to: p(684,572))
        path.move(to: p(250,418)); path.addLine(to: p(250,620))
        path.move(to: p(774,418)); path.addLine(to: p(774,620))
        return path
    }
}
