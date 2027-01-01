import SwiftUI
import PuzzleMechanics

/// Bagh Bandi: move the goats so that neither tiger can move.
struct TigerTrapPracticeView: View {
    var body: some View {
        PracticeShell(family: .baghBandi, levels: TigerTrapGenerator.supportedDifficulties,
                      saveKey: TigerTrapPracticeState.saveKey,
                      howToPlay: ["You move the goats. A goat, or the top goat of a pile, steps along a line to an empty point.",
                                  "A tiger steps to an empty point or leaps over a goat or pile, taking one goat. Leave both tigers without a move within the turns shown.",
                                  "\(PracticeFamily.baghBandi.note) This is a modern solo practice from a position reachable by legal play, not a full match."],
                      generate: { TigerTrapPracticeState.generate(difficulty: $0, seed: $1) }) { game, turn in
            TigerTrapBoard(game: game, turn: turn)
        }
    }
}

private struct TigerTrapBoard: View {
    let game: TigerTrapPracticeState
    let turn: PracticeTurn
    @State private var selected: Int?
    private var points: [LeapPoint] { TigerTrapGenerator.points }

    var body: some View {
        VStack(spacing: 10) {
            board
            HStack {
                Label("Goats: \(game.session.goats.reduce(0, +))", systemImage: "circle.circle")
                Spacer()
                Label("Tigers: 2", systemImage: "triangle.fill")
            }.font(.subheadline)
            if !game.solved && !game.failed {
                PanchaMoveList {
                    Menu {
                        ForEach(game.session.legal.indices, id: \.self) { index in
                            let step = game.session.legal[index]
                            Button("\(name(step.from)) to \(name(step.to))") { move(from: step.from, to: step.to) }
                        }
                    } label: { Label("Select move", systemImage: "hand.point.up.left").frame(minHeight: 44) }
                        .disabled(turn.busy)
                }
            }
        }
        .panchaSelectFeedback(selected)
        // Undo, a hint or a new puzzle leaves no stale selection behind.
        .onChange(of: game.snapshot) { selected = nil }
    }

    private func name(_ point: Int) -> String { panchaPointName(point, points[point]) }

    private var board: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(PanchaWood.fill.gradient)
                Path { path in
                    for segment in TigerTrapGenerator.segments {
                        path.move(to: panchaPlace(points[segment[0]], size: size))
                        path.addLine(to: panchaPlace(points[segment[1]], size: size))
                    }
                }
                .stroke(PanchaWood.line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .accessibilityHidden(true)
                ForEach(points.indices, id: \.self) { point in
                    intersection(point, size: size)
                }
            }.frame(width: size, height: size)
        }.aspectRatio(1, contentMode: .fit)
    }

    private func intersection(_ point: Int, size: CGFloat) -> some View {
        let goats = game.session.goats[point]
        let tiger = game.session.tigers.contains(point)
        let destination = game.session.legal.contains { $0.from == selected && $0.to == point }
        let movable = game.session.legal.contains { $0.from == point }
        let target: CGFloat = min(44, max(28, (size - 44) / 5))
        let what = tiger ? "tiger" : goats > 1 ? "\(goats) goats" : goats == 1 ? "goat" : destination ? "you can move here" : "empty"
        return Button {
            if destination, let selected { move(from: selected, to: point) }
            else if movable { selected = point }
        } label: {
            ZStack {
                if tiger {
                    Circle().fill(PanchaWood.theirs).frame(width: 30, height: 30)
                    Image(systemName: "triangle.fill").font(.caption.bold()).foregroundStyle(Color.white)
                } else if goats > 0 {
                    Circle().fill(PanchaWood.mine).frame(width: 28, height: 28)
                    if goats > 1 { Text("\(goats)").font(.subheadline.bold()).foregroundStyle(Color.white) }
                } else {
                    Circle().fill(PanchaWood.empty).frame(width: destination ? 20 : 13, height: destination ? 20 : 13)
                }
                if selected == point || destination { Circle().strokeBorder(Color.yellow, lineWidth: 3).frame(width: 32, height: 32) }
            }
            .frame(width: target, height: target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(panchaPlace(points[point], size: size))
        .disabled(turn.busy || !(destination || movable))
        .accessibilityLabel(name(point) + ", " + what)
        .accessibilityAddTraits(selected == point ? [.isSelected] : [])
    }

    private func move(from: Int, to: Int) {
        selected = nil
        turn.play(.bagh(from: from, to: to))
    }
}
