import SwiftUI
import PuzzleMechanics

/// A ring maze named for the Chakravyuha: drag from the gap to the centre.
struct RingMazePracticeView: View {
    var body: some View {
        PracticeShell(family: .chakravyuha, levels: RingMazeGenerator.supportedDifficulties,
                      saveKey: RingMazePracticeState.saveKey,
                      howToPlay: ["Start at the gap at the top. Drag or tap through open passages to reach the centre. Step back along your trail to try another way.",
                                  "There is exactly one way in.",
                                  PracticeFamily.chakravyuha.note],
                      generate: { RingMazePracticeState.generate(difficulty: $0, seed: $1) }) { game, turn in
            RingMazeBoard(game: game, turn: turn)
        }
    }
}

/// Ring 0 is outermost; sector 0 starts at the top and runs clockwise.
private struct RingGeometry {
    let size: CGFloat
    private var sectors: Int { RingMazeGenerator.sectors }
    private var rings: Int { RingMazeGenerator.rings }
    var middle: CGPoint { CGPoint(x: size / 2, y: size / 2) }
    var outer: CGFloat { size / 2 - 8 }
    var hub: CGFloat { outer * 0.2 }
    var depth: CGFloat { (outer - hub) / CGFloat(rings) }

    /// The radius of the boundary `ring` steps in from the outside.
    func radius(_ ring: Int) -> CGFloat { outer - depth * CGFloat(ring) }
    func angle(_ sector: CGFloat) -> Double { Double(sector) * 360 / Double(sectors) - 90 }

    func point(radius: CGFloat, degrees: Double) -> CGPoint {
        let radians = degrees * .pi / 180
        return CGPoint(x: middle.x + radius * CGFloat(cos(radians)), y: middle.y + radius * CGFloat(sin(radians)))
    }

    func place(_ cell: Int) -> CGPoint {
        guard cell != RingMazeGenerator.centre else { return middle }
        return point(radius: radius(cell / sectors) - depth / 2, degrees: angle(CGFloat(cell % sectors) + 0.5))
    }

    func cell(at location: CGPoint) -> Int? {
        let dx = location.x - middle.x, dy = location.y - middle.y
        let distance = (dx * dx + dy * dy).squareRoot()
        if distance < hub { return RingMazeGenerator.centre }
        guard distance <= outer else { return nil }
        let ring = min(rings - 1, max(0, Int((outer - distance) / depth)))
        var turn = atan2(Double(dy), Double(dx)) * 180 / .pi + 90
        if turn < 0 { turn += 360 }
        let sector = min(sectors - 1, Int(turn / (360 / Double(sectors))))
        return ring * sectors + sector
    }

    func arc(_ path: inout Path, radius: CGFloat, sector: Int) {
        let start = angle(CGFloat(sector)), end = angle(CGFloat(sector + 1))
        path.move(to: point(radius: radius, degrees: start))
        path.addArc(center: middle, radius: radius, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
    }

    func walls(_ open: [[Int]]) -> Path {
        var path = Path()
        for sector in 0..<sectors {
            // The entrance is the gap in the outer wall above cell 0.
            if sector != 0 { arc(&path, radius: outer, sector: sector) }
            for ring in 0..<rings {
                let cell = ring * sectors + sector
                let beside = ring * sectors + (sector + 1) % sectors
                if !open[cell].contains(beside) {
                    let edge = angle(CGFloat(sector + 1))
                    path.move(to: point(radius: radius(ring), degrees: edge))
                    path.addLine(to: point(radius: radius(ring + 1), degrees: edge))
                }
                let inward = ring < rings - 1 ? cell + sectors : RingMazeGenerator.centre
                if !open[cell].contains(inward) { arc(&path, radius: radius(ring + 1), sector: sector) }
            }
        }
        return path
    }
}

private struct RingMazeBoard: View {
    let game: RingMazePracticeState
    let turn: PracticeTurn

    var body: some View {
        VStack(spacing: 10) {
            maze
            if !game.solved {
                PanchaMoveList {
                    Menu {
                        ForEach(game.session.legal, id: \.self) { cell in
                            Button(name(cell)) { turn.play(.step(cell: cell)) }
                        }
                    } label: { Label("Select step", systemImage: "hand.point.up.left").frame(minHeight: 44) }
                        .disabled(turn.busy)
                }
            }
        }
    }

    private func name(_ cell: Int) -> String {
        guard cell != RingMazeGenerator.centre else { return "Centre" }
        let sectors = RingMazeGenerator.sectors
        return "Ring \(cell / sectors + 1), \(cell % sectors + 1) of \(sectors) clockwise"
    }

    private var maze: some View {
        GeometryReader { geometry in
            let shape = RingGeometry(size: min(geometry.size.width, geometry.size.height))
            let current = game.session.path.last ?? RingMazeGenerator.entrance
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(PanchaWood.fill.gradient)
                Path { path in
                    path.move(to: shape.place(RingMazeGenerator.entrance))
                    for cell in game.session.path.dropFirst() { path.addLine(to: shape.place(cell)) }
                }
                .stroke(PanchaWood.theirs, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                shape.walls(game.session.puzzle.open)
                    .stroke(PanchaWood.line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                Circle().fill(PanchaWood.mine).frame(width: 16, height: 16).position(shape.place(current))
            }
            .frame(width: shape.size, height: shape.size)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                guard !turn.busy, let cell = shape.cell(at: value.location),
                      cell != current, game.session.legal.contains(cell) else { return }
                turn.play(.step(cell: cell))
            })
            .accessibilityElement()
            .accessibilityLabel("Ring maze. You are at \(name(current)).")
        }.aspectRatio(1, contentMode: .fit)
    }
}
