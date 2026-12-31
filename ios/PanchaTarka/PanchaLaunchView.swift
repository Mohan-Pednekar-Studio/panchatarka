import SwiftUI

/// The existing home remains mounted underneath, including its real initial
/// load task. This overlay is per scene, never constructs a second home or
/// owns game state, and the bounded wait cannot trap a player on launch.
@MainActor struct PanchaLaunchContainer<Content: View>: View {
    let ready: Bool
    private let content: Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var startedAt: ContinuousClock.Instant?
    @State private var readyLatched = false
    @State private var handingOff = false
    @State private var overlayVisible = true

    init(ready: Bool, @ViewBuilder content: () -> Content) {
        self.ready = ready
        self.content = content()
    }

    private var elapsed: Double {
        guard let startedAt else { return 0 }
        let parts = startedAt.duration(to: ContinuousClock.now).components
        return max(0, Double(parts.seconds) + Double(parts.attoseconds) / 1e18)
    }

    var body: some View {
        ZStack {
            content
                .disabled(overlayVisible)
                .allowsHitTesting(!overlayVisible)
                .accessibilityHidden(overlayVisible)
            if overlayVisible {
                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion || handingOff)) { _ in
                    let drawing = PanchaLaunchTiming.frame(elapsed: elapsed, ready: readyLatched || ready,
                                                         reducedMotion: reduceMotion)
                    PanchaLaunchArtwork(drawing: drawing, handingOff: handingOff,
                                         waiting: !(readyLatched || ready))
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
        if !handingOff {
            while !PanchaLaunchTiming.shouldHandoff(elapsed: elapsed, ready: readyLatched || ready,
                                                   reducedMotion: reduceMotion) {
                do { try await Task.sleep(nanoseconds: 40_000_000) }
                catch { return }
            }
            guard !Task.isCancelled else { return }
            if reduceMotion {
                overlayVisible = false
                return
            }
            withAnimation(.easeInOut(duration: PanchaLaunchTiming.handoffDuration)) { handingOff = true }
        }
        do { try await Task.sleep(nanoseconds: UInt64(PanchaLaunchTiming.handoffDuration * 1_000_000_000)) }
        catch { return }
        guard !Task.isCancelled else { return }
        overlayVisible = false
    }
}

private struct PanchaLaunchArtwork: View {
    let drawing: PanchaLaunchTiming.Frame
    let handingOff: Bool
    let waiting: Bool
    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let wide = width >= 560 && width > height * 1.2
            let side = min(wide ? width * 0.42 : width * 0.86, min(wide ? height * 0.84 : height * 0.48, 310))
            let titleWidth = min(wide ? width * 0.42 : width * 0.66, 280)
            let layout = wide ? AnyLayout(HStackLayout(spacing: 24)) : AnyLayout(VStackLayout(spacing: 10))
            // Follow the same page margins and 208 + 12 + 104pt title fit
            // used by PanchaBrandTitle; the home owns its actual final title.
            let titleCenterX: CGFloat = wide ? (side + 24) / 2 : 0
            let titleCenterY: CGFloat = height / 2 + (wide ? 0 : (side + 10) / 2)
            let homeTitleY: CGFloat = width >= 360 ? 39 : 59
            layout {
                PanchaBanyanEmblem(drawing: drawing)
                    .frame(width: side, height: side)
                    .scaleEffect(handingOff ? 0.7 : 1)
                    .opacity(handingOff ? 0 : 1)
                wordmarks(width: titleWidth)
                    .offset(x: handingOff ? -titleCenterX : 0,
                            y: handingOff ? homeTitleY - titleCenterY : 0)
                    .scaleEffect(handingOff ? 0.86 : 1)
                    .opacity(handingOff ? 0 : 1)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color("LaunchBackground").opacity(handingOff ? 0 : 1).ignoresSafeArea())
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(waiting ? "PanchaTarka, पंचतर्क. Preparing daily puzzles." : "PanchaTarka, पंचतर्क")
        .accessibilityAddTraits(.isHeader)
    }

    private func wordmarks(width: CGFloat) -> some View {
        VStack(spacing: 8) {
            revealedWordmark("BrandWordmarkRoman", progress: drawing.roman)
                .frame(width: width)
            revealedWordmark("BrandWordmarkDevanagari", progress: drawing.devanagari)
                .frame(width: width * 0.60)
        }
    }

    private func revealedWordmark(_ asset: String, progress: Double) -> some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .mask(alignment: .leading) {
                Rectangle().scaleEffect(x: CGFloat(progress), y: 1, anchor: .leading)
            }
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
