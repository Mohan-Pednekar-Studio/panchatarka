import SwiftUI
import PuzzleMechanics

/// A solo tactic on one of the capture-by-leaping boards: win in the turns shown.
struct LeapPracticeView: View {
    let kind: LeapGame
    private var family: PracticeFamily { PracticeFamily(kind) }

    var body: some View {
        PracticeShell(family: family, levels: LeapGenerator.supportedDifficulties,
                      saveKey: LeapPracticeState.saveKey(kind), howToPlay: howToPlay,
                      generate: { [kind] level, seed in LeapPracticeState.generate(game: kind, difficulty: level, seed: seed) }) { game, turn in
            LeapBoard(kind: kind, game: game, turn: turn)
        }
    }

    private var howToPlay: [String] {
        let goal = kind.losingCount == 3 ? "Leave your opponent three stones, or no move." : "Take every opponent stone, or leave no move."
        let capture = kind == .terhuchu ? "Capturing is your choice, and one turn takes at most one stone."
            : "A capture must be taken, and the same stone keeps capturing while it can."
        return ["A stone moves one step along a line to an empty point. It captures by leaping over a neighbouring opponent stone to the empty point beyond, on the same line.",
                "\(capture) \(goal)",
                "\(family.note) This is a modern solo practice from a position reachable by legal play, not a full match. Each puzzle has one first turn that wins in time."]
    }
}

private struct LeapBoard: View {
    let kind: LeapGame
    let game: LeapPracticeState
    let turn: PracticeTurn
    @State private var selected: Int?

    private var from: Int? { game.session.active ?? selected }

    var body: some View {
        VStack(spacing: 10) {
            board
            HStack {
                Label("Your stones: \(game.session.player.count)", systemImage: "circle.circle")
                Spacer()
                Label("Opponent: \(game.session.defender.count)", systemImage: "diamond.circle")
            }.font(.subheadline)
            if !game.solved && !game.failed {
                Text(kind.losingCount == 3 ? "Leave your opponent three stones, or no move." : "Take every opponent stone, or leave no move.")
                    .font(.subheadline).multilineTextAlignment(.center)
                PanchaMoveList {
                    Menu {
                        ForEach(game.session.legal.indices, id: \.self) { index in
                            let hop = game.session.legal[index]
                            Button("\(name(hop.from)) to \(name(hop.to))\(hop.captured == nil ? "" : ", capture")") {
                                move(from: hop.from, to: hop.to)
                            }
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

    private func name(_ point: Int) -> String { panchaPointName(point, kind.points[point]) }

    private var board: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(PanchaWood.fill.gradient)
                lines(size: size)
                ForEach(kind.points.indices, id: \.self) { point in
                    intersection(point, size: size)
                }
            }.frame(width: size, height: size)
        }.aspectRatio(1, contentMode: .fit)
    }

    private func lines(size: CGFloat) -> some View {
        Path { path in
            for ring in kind.rings {
                let radius = (size - 44) / 2 * CGFloat(ring)
                path.addEllipse(in: CGRect(x: size / 2 - radius, y: size / 2 - radius,
                                           width: radius * 2, height: radius * 2))
            }
            for segment in kind.segments {
                path.move(to: panchaPlace(kind.points[segment[0]], size: size))
                path.addLine(to: panchaPlace(kind.points[segment[1]], size: size))
            }
        }
        .stroke(PanchaWood.line, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        .accessibilityHidden(true)
    }

    private func intersection(_ point: Int, size: CGFloat) -> some View {
        let yours = game.session.player.contains(point)
        let theirs = game.session.defender.contains(point)
        let destination = game.session.legal.contains { $0.from == from && $0.to == point }
        let movable = game.session.legal.contains { $0.from == point }
        let target: CGFloat = min(44, max(24, (size - 44) / 7))
        let stone = yours ? "your stone" : theirs ? "opponent stone" : destination ? "you can move here" : "empty"
        return Button {
            if destination, let from { move(from: from, to: point) }
            else if movable { selected = point }
        } label: {
            artwork(yours: yours, theirs: theirs, chosen: from == point, destination: destination)
                .frame(width: target, height: target)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(panchaPlace(kind.points[point], size: size))
        .disabled(turn.busy || !(destination || movable))
        .accessibilityLabel(name(point) + ", " + stone)
        .accessibilityAddTraits(from == point ? [.isSelected] : [])
    }

    private func artwork(yours: Bool, theirs: Bool, chosen: Bool, destination: Bool) -> some View {
        let occupied = yours || theirs
        let fill: Color = yours ? PanchaWood.mine : theirs ? PanchaWood.theirs : PanchaWood.empty
        let border: Color = chosen || destination ? Color.yellow : occupied ? PanchaWood.rim : PanchaWood.line
        let diameter: CGFloat = occupied ? 24 : destination ? 20 : 13
        return ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(border, lineWidth: chosen || destination ? 3 : 1.5)
            if yours { Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5).padding(5) }
            if theirs { Image(systemName: "diamond").font(.caption.bold()).foregroundStyle(Color.white.opacity(0.85)) }
        }.frame(width: diameter, height: diameter)
    }

    private func move(from: Int, to: Int) {
        selected = nil
        turn.play(.leap(from: from, to: to))
    }
}
