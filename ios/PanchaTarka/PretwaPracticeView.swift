import SwiftUI
import PuzzleMechanics

/// A solo tactic on Bihar's Pretwa board: win in the turns shown.
struct PretwaPracticeView: View {
    @State private var game: PretwaPracticeState?
    @State private var level: Difficulty = .beginner
    @State private var selected: Int?
    @State private var pending = false
    @State private var failed = false
    @State private var brokenSave = false
    @State private var confirmNew = false
    @State private var showRules = false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? {
        game.map { "\($0.session.puzzle.difficulty.rawValue)-\($0.session.puzzle.seed)" }
    }
    @State private var opened = false
    @State private var generation = UUID()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 12) {
            PanchaPuzzleHeader(family: .pretwa, subtitle: "Bihar board game · capture tactics") {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules = true }
                    PanchaRestartTool { restart() }
                        .disabled(pending || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.session.puzzle.difficulty)
                    }.disabled(pending)
                }
            }
            PanchaDifficultyBar(levels: PretwaGenerator.supportedDifficulties,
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
        .panchaClock($clock, family: .pretwa, puzzle: boardID,
                     moves: game?.inputs, solved: game?.session.status == .won, restarts: restarts, covered: showRules)
        .panchaFirstRules(.pretwa, isPresented: $showRules)
        .sheet(isPresented: $showRules) { rules }
    }

    @ViewBuilder private func play(_ state: PretwaPracticeState) -> some View {
        let turns = "\(state.session.remaining) turn\(state.session.remaining == 1 ? "" : "s") left"
        PanchaStatusCard(title: state.session.status == .won ? "Solved!"
                            : state.session.status == .failed ? "Not this time"
                            : state.session.active != nil ? "Keep capturing" : "Win from here",
                         detail: turns)
        PanchaClockBar(clock: $clock)
        board(state).panchaPaused($clock)
        if state.session.status == .won {
            PanchaSolvedCard(next: { propose(state.session.puzzle.difficulty) })
        }
        HStack {
            Label("Your stones: \(state.session.player.count)", systemImage: "circle.circle").foregroundStyle(palette.gold)
            Spacer()
            Label("Opponent: \(state.session.defender.count)", systemImage: "diamond.circle")
        }.font(.subheadline)
        if state.session.status == .playing {
            Text("Leave your opponent three stones, or no move.")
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
            .disabled(clock.paused)
        } else if state.session.status == .failed {
            Text("Not this one. Tap Undo.").font(.headline)
        }
        HStack(spacing: 10) {
            PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { editUndo() }
                .disabled(!state.canUndo || pending || clock.paused)
            PanchaHintTool(next: { self.game?.hint }, apply: applyHint)
                .disabled(state.session.status == .won || pending)
        }
    }

    private var rules: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Pretwa").font(.title.bold())
                    Text("A stone moves one step to an empty point along a circle or a straight line. It captures by leaping over a neighbouring opponent stone to the empty point beyond, on the same circle or line.")
                    Text("A capture must be taken, and the same stone keeps capturing while it can. You win when your opponent has three stones or cannot move.")
                    Text("H.J.R. Murray's 1952 history of board games records Pretwa as a game from Bihar. This is a modern solo practice from a position reachable by legal play, not a full match. Each puzzle has one first turn that wins in time.")
                }.padding(20)
            }
            .navigationTitle("How to play")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRules = false } } }
        }.presentationDetents([.medium, .large])
    }

    private func pointName(_ point: Int) -> String {
        guard point > 0 else { return "centre" }
        let rings = ["inner", "middle", "outer"]
        let spokes = ["top", "upper right", "lower right", "bottom", "lower left", "upper left"]
        return "\(rings[(point - 1) / 6]) circle \(spokes[(point - 1) % 6])"
    }

    /// Spoke 0 points up; spokes run clockwise, so s and s + 3 are one diameter.
    private func location(_ point: Int, size: CGFloat) -> CGPoint {
        let centre = size / 2
        guard point > 0 else { return CGPoint(x: centre, y: centre) }
        let radius = (size - 44) / 2 * CGFloat((point - 1) / 6 + 1) / 3
        let angle = (Double((point - 1) % 6) * 60 - 90) * .pi / 180
        return CGPoint(x: centre + radius * CGFloat(cos(angle)), y: centre + radius * CGFloat(sin(angle)))
    }

    private func board(_ state: PretwaPracticeState) -> some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                RoundedRectangle(cornerRadius: 18).fill(Color(red: 0.82, green: 0.72, blue: 0.55).gradient)
                lines(size: size)
                ForEach(0..<PretwaGenerator.nodeCount, id: \.self) { point in
                    intersection(point, state: state, size: size)
                }
            }.frame(width: size, height: size)
        }.aspectRatio(1, contentMode: .fit)
    }

    private func lines(size: CGFloat) -> some View {
        Path { path in
            for ring in 1...3 {
                let radius = (size - 44) / 2 * CGFloat(ring) / 3
                path.addEllipse(in: CGRect(x: size / 2 - radius, y: size / 2 - radius,
                                           width: radius * 2, height: radius * 2))
            }
            for spoke in 0..<3 {
                path.move(to: location(13 + spoke, size: size))
                path.addLine(to: location(16 + spoke, size: size))
            }
        }
        .stroke(Color(red: 0.44, green: 0.34, blue: 0.21), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
        .accessibilityHidden(true)
    }

    private func intersection(_ point: Int, state: PretwaPracticeState, size: CGFloat) -> some View {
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
        guard case .pretwa(let from, let to) = hint else { return }
        move(from: from, to: to)
    }
    private func editUndo() {
        guard !pending, game?.undo() == true else { return }
        selected = nil
        save()
    }
    private func restart() {
        guard !pending, game != nil else { return }
        game?.restart()
        restarts += 1
        selected = nil
        save()
    }
    private func save() {
        guard let game, let data = try? JSONEncoder().encode(game.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: PretwaPracticeState.saveKey)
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
        let seed = UInt64.random(in: 1...UInt64.max)
        Task { @MainActor in
            let candidate = await Task.detached(priority: .userInitiated) {
                PretwaPracticeState.generate(difficulty: difficulty, seed: seed)
            }.value
            guard generation == token else { return }
            pending = false
            if let candidate {
                game = candidate
                selected = nil
                save()
            } else {
                failed = true
                brokenSave = game == nil && UserDefaults.standard.data(forKey: PretwaPracticeState.saveKey) != nil
            }
        }
    }
    private func initialLoad() async {
        guard let data = UserDefaults.standard.data(forKey: PretwaPracticeState.saveKey) else {
            load(.beginner)
            return
        }
        let token = UUID()
        generation = token
        pending = true
        let restored = await Task.detached(priority: .userInitiated) { () -> PretwaPracticeState? in
            guard let snapshot = try? JSONDecoder().decode(PretwaPracticeState.Snapshot.self, from: data) else { return nil }
            return PretwaPracticeState.restore(snapshot)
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
