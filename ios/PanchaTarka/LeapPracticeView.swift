import SwiftUI
import PuzzleMechanics

/// A solo tactic on one of the capture-by-leaping boards: win in the turns shown.
struct LeapPracticeView: View {
    let kind: LeapGame
    @State private var game: LeapPracticeState?
    @State private var level: Difficulty = .beginner
    @State private var selected: Int?
    @State private var pending = false
    @State private var failed = false
    @State private var brokenSave = false
    @State private var confirmNew = false
    @State private var showRules = false
    @State private var opened = false
    @State private var generation = UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var palette: PanchaPalette { PanchaPalette(scheme) }
    private var family: PracticeFamily { PracticeFamily(kind) }

    var body: some View {
        VStack(spacing: 12) {
            PanchaPuzzleHeader(family: family) {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules = true }
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.session.puzzle.difficulty)
                    }.disabled(pending)
                }
            }
            PanchaDifficultyBar(levels: LeapGenerator.supportedDifficulties,
                                selected: game?.session.puzzle.difficulty ?? level,
                                disabled: pending) { if $0 != game?.session.puzzle.difficulty { propose($0) } }
            if pending { ProgressView("Preparing your puzzle…") }
            if failed {
                Text(brokenSave ? "Your saved puzzle could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle yet.")
                    .font(.subheadline).multilineTextAlignment(.center)
                Button("Try another") { propose(level) }.buttonStyle(.bordered).disabled(pending)
            }
            if let game { play(game) }
        }
        .foregroundStyle(palette.ink)
        .panchaSelectFeedback(selected)
        .panchaSolvedFeedback(game.map { $0.session.status == .won })
        .task {
            guard !opened else { return }
            opened = true
            await initialLoad()
        }
        .onDisappear { generation = UUID() }
        .confirmationDialog("Start a new puzzle?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Start new puzzle", role: .destructive) { load(level) }
            Button("Keep playing", role: .cancel) {}
        } message: { Text("Your current practice will be replaced only when a new puzzle is ready.") }
        .sheet(isPresented: $showRules) { rules }
    }

    @ViewBuilder private func play(_ state: LeapPracticeState) -> some View {
        let turns = "\(state.session.remaining) turn\(state.session.remaining == 1 ? "" : "s") left"
        PanchaStatusCard(title: state.session.status == .won ? "Solved!"
                            : state.session.status == .failed ? "Not this time"
                            : state.session.active != nil ? "Keep capturing" : "Win from here",
                         detail: turns)
        board(state)
        if state.session.status == .won {
            PanchaSolvedCard(next: { propose(state.session.puzzle.difficulty) })
        }
        HStack {
            Label("Your stones: \(state.session.player.count)", systemImage: "circle.circle").foregroundStyle(palette.gold)
            Spacer()
            Label("Opponent: \(state.session.defender.count)", systemImage: "diamond.circle")
        }.font(.subheadline)
        if state.session.status == .playing {
            Text(goal)
                .font(.subheadline).multilineTextAlignment(.center)
            PanchaMoveList {
                Menu {
                    ForEach(state.session.legal.indices, id: \.self) { index in
                        let hop = state.session.legal[index]
                        Button("\(pointName(hop.from)) to \(pointName(hop.to))\(hop.captured == nil ? "" : ", capture")") {
                            move(from: hop.from, to: hop.to)
                        }
                    }
                } label: { Label("Select move", systemImage: "hand.point.up.left").frame(minHeight: 44) }
                    .disabled(pending)
            }
        } else if state.session.status == .failed {
            Text("Not this one. Tap Undo.").font(.headline)
        }
        HStack(spacing: 10) {
            PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { editUndo() }
                .disabled(!state.canUndo || pending)
            PanchaHintTool(next: { self.game?.hint }, apply: applyHint)
                .disabled(state.session.status == .won || pending)
        }
    }

    private var rules: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(family.name).font(.title.bold())
                    Text(howToMove)
                    Text("\(howToCapture) \(goal)")
                    Text("\(family.note) This is a modern solo practice from a position reachable by legal play, not a full match. Each puzzle has one first turn that wins in time.")
                }.padding(20)
            }
            .navigationTitle("How to play")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRules = false } } }
        }.presentationDetents([.medium, .large])
    }

    private var goal: String {
        kind.losingCount == 3 ? "Leave your opponent three stones, or no move." : "Take every opponent stone, or leave no move."
    }
    private var howToMove: String {
        "A stone moves one step along a line to an empty point. It captures by leaping over a neighbouring opponent stone to the empty point beyond, on the same line."
    }
    private var howToCapture: String {
        kind == .terhuchu ? "Capturing is your choice, and one turn takes at most one stone."
            : "A capture must be taken, and the same stone keeps capturing while it can."
    }

    /// Spoken position, by rows and columns as drawn.
    private func pointName(_ point: Int) -> String {
        let place = kind.points[point]
        let vertical = place.y < -0.05 ? "top" : place.y > 0.05 ? "bottom" : "middle"
        let horizontal = place.x < -0.05 ? "left" : place.x > 0.05 ? "right" : "centre"
        return "point \(point + 1), \(vertical) \(horizontal)"
    }

    private func location(_ point: Int, size: CGFloat) -> CGPoint {
        let half = (size - 44) / 2, place = kind.points[point]
        return CGPoint(x: size / 2 + half * CGFloat(place.x), y: size / 2 + half * CGFloat(place.y))
    }

    private func board(_ state: LeapPracticeState) -> some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.82, green: 0.72, blue: 0.55).gradient)
                lines(size: size)
                ForEach(kind.points.indices, id: \.self) { point in
                    intersection(point, state: state, size: size)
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
                path.move(to: location(segment[0], size: size))
                path.addLine(to: location(segment[1], size: size))
            }
        }
        .stroke(Color(red: 0.44, green: 0.34, blue: 0.21), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        .accessibilityHidden(true)
    }

    private func intersection(_ point: Int, state: LeapPracticeState, size: CGFloat) -> some View {
        let yours = state.session.player.contains(point)
        let theirs = state.session.defender.contains(point)
        let from = state.session.active ?? selected
        let destination = state.session.legal.contains { $0.from == from && $0.to == point }
        let movable = state.session.legal.contains { $0.from == point }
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
        .position(location(point, size: size))
        .disabled(pending || !(destination || movable))
        .accessibilityLabel(pointName(point) + ", " + stone)
        .accessibilityAddTraits(from == point ? [.isSelected] : [])
    }

    private func artwork(yours: Bool, theirs: Bool, chosen: Bool, destination: Bool) -> some View {
        let occupied = yours || theirs
        let fill: Color = yours ? Color(red: 0.18, green: 0.37, blue: 0.28)
            : theirs ? Color(red: 0.68, green: 0.33, blue: 0.21) : Color(red: 0.90, green: 0.82, blue: 0.66)
        let border: Color = chosen || destination ? Color.yellow
            : occupied ? Color(red: 0.98, green: 0.87, blue: 0.67) : Color(red: 0.52, green: 0.40, blue: 0.23)
        let diameter: CGFloat = occupied ? 24 : destination ? 20 : 13
        return ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(border, lineWidth: chosen || destination ? 3 : 1.5)
            if yours { Circle().strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5).padding(5) }
            if theirs { Image(systemName: "diamond").font(.caption.bold()).foregroundStyle(Color.white.opacity(0.85)) }
        }.frame(width: diameter, height: diameter)
    }

    private func move(from: Int, to: Int) {
        guard !pending, var next = game, next.play(from: from, to: to) != nil else { return }
        selected = nil
        if reduceMotion { game = next } else { withAnimation(.easeInOut(duration: 0.22)) { game = next } }
        save()
        PanchaFeel.play(.move)
    }
    private func applyHint(_ hint: LocalDailyMove) {
        guard case .leap(let from, let to) = hint else { return }
        move(from: from, to: to)
    }
    private func editUndo() {
        guard !pending, game?.undo() == true else { return }
        selected = nil
        save()
    }
    private func save() {
        guard let game, let data = try? JSONEncoder().encode(game.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: LeapPracticeState.saveKey(kind))
    }
    private func propose(_ difficulty: Difficulty) {
        guard !pending else { return }
        level = difficulty
        if game?.hasProgress == true || brokenSave { confirmNew = true } else { load(difficulty) }
    }
    private func load(_ difficulty: Difficulty) {
        level = difficulty
        pending = true
        failed = false
        brokenSave = false
        let token = UUID()
        generation = token
        let seed = UInt64.random(in: 1...UInt64.max), chosen = kind
        Task { @MainActor in
            let candidate = await Task.detached(priority: .userInitiated) {
                LeapPracticeState.generate(game: chosen, difficulty: difficulty, seed: seed)
            }.value
            guard generation == token else { return }
            pending = false
            if let candidate {
                game = candidate
                selected = nil
                save()
            } else {
                failed = true
                brokenSave = game == nil && UserDefaults.standard.data(forKey: LeapPracticeState.saveKey(kind)) != nil
            }
        }
    }
    private func initialLoad() async {
        guard let data = UserDefaults.standard.data(forKey: LeapPracticeState.saveKey(kind)) else {
            load(.beginner)
            return
        }
        let token = UUID()
        generation = token
        pending = true
        let restored = await Task.detached(priority: .userInitiated) { () -> LeapPracticeState? in
            guard let snapshot = try? JSONDecoder().decode(LeapPracticeState.Snapshot.self, from: data) else { return nil }
            return LeapPracticeState.restore(snapshot)
        }.value
        guard generation == token else { return }
        pending = false
        if let restored {
            game = restored
            level = restored.session.puzzle.difficulty
        } else {
            failed = true
            brokenSave = true
        }
    }
}
