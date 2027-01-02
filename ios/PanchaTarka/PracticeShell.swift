import SwiftUI
import PuzzleMechanics

/// What a board needs to make a move.
struct PracticeTurn {
    let busy: Bool
    let play: @MainActor (LocalDailyMove) -> Void
}

/// Header, levels, status, tools, rules and saving around one puzzle board.
struct PracticeShell<Game: PracticeGame, Board: View>: View {
    let family: PracticeFamily
    let levels: [Difficulty]
    let saveKey: String
    let howToPlay: [String]
    let generate: @Sendable (Difficulty, UInt64) -> Game?
    @ViewBuilder let board: (Game, PracticeTurn) -> Board

    @State private var game: Game?
    @State private var level: Difficulty = .beginner
    @State private var pending = false
    @State private var failedToLoad = false
    @State private var brokenSave = false
    @State private var confirmNew = false
    @State private var showRules = false
    @State private var opened = false
    @State private var generation = UUID()
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var boardID: String? { game.map { "\($0.level.rawValue)-\($0.seed)" } }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var admittedLevels: [Difficulty] { family.phonePreviewBands(nativeBands: levels) }
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 12) {
            PanchaPuzzleHeader(family: family) {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules = true }
                    PanchaRestartTool { restart() }
                        .disabled(pending || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.level)
                    }.disabled(pending || !admittedLevels.contains(game.level))
                }
            }
            if admittedLevels.isEmpty {
                Text(game == nil ? "No new difficulties are currently available." : "No new difficulties are currently available. You can keep playing your saved puzzle.")
                    .font(.subheadline).multilineTextAlignment(.center)
            } else {
                PanchaDifficultyBar(levels: admittedLevels, selected: game?.level ?? level,
                                    disabled: pending) { if $0 != game?.level { propose($0) } }
                if let game, !admittedLevels.contains(game.level) {
                    Text("This saved difficulty is unavailable for new puzzles. Keep playing or choose an available difficulty.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
            }
            if pending { ProgressView("Preparing your puzzle…") }
            if failedToLoad {
                if brokenSave {
                    Text(admittedLevels.isEmpty ? "Your saved puzzle could not be opened. It has been kept." : "Your saved puzzle could not be opened. Start a new puzzle only to replace it.")
                        .font(.subheadline).multilineTextAlignment(.center)
                } else if !admittedLevels.isEmpty {
                    Text("Could not prepare a puzzle yet.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                if admittedLevels.contains(level) {
                    Button("Try another") { propose(level) }.buttonStyle(.bordered).disabled(pending)
                }
            }
            if let game { content(game) }
        }
        .foregroundStyle(palette.ink)
        .panchaSolvedFeedback(game.map { $0.solved })
        .task {
            guard !opened else { return }
            opened = true
            await initialLoad()
        }
        // A tab switch mid-load drops the result, so load again on return.
        .onDisappear { if pending { generation = UUID(); pending = false; opened = false } }
        .confirmationDialog("Start a new puzzle?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Start new puzzle", role: .destructive) { load(level) }
                .disabled(pending || !admittedLevels.contains(level))
            Button("Keep playing", role: .cancel) {}
        } message: { Text("Your current practice will be replaced only when a new puzzle is ready.") }
        .toolbar {
            if let game {
                ToolbarItem(placement: .principal) {
                    PanchaClockBar(clock: $clock)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if PanchaHintTool.isAvailable {
                        PanchaHintTool(next: { self.game?.hint }, apply: play)
                            .disabled(game.solved || pending)
                    }
                }
            }
        }
        .panchaClock($clock, family: family, puzzle: boardID, moves: game?.snapshot,
                     solved: game?.solved == true, restarts: restarts, covered: showRules)
        .panchaFirstRules(family, isPresented: $showRules)
        .sheet(isPresented: $showRules) { rules }
    }

    private func content(_ state: Game) -> some View {
        PanchaSplit {
            PanchaStatusCard(title: state.statusTitle, detail: state.statusDetail)

            board(state, PracticeTurn(busy: pending, play: play)).panchaPaused($clock)
        } second: {
            if state.solved {
                if admittedLevels.contains(state.level) && !pending {
                    PanchaSolvedCard(next: { propose(state.level) })
                } else {
                    PanchaSolvedCard()
                }
            } else if state.failed {
                Text("Not this one. Tap Undo.").font(.headline)
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { editUndo() }
                    .disabled(!state.canUndo || pending || clock.paused)
            }
        }
    }

    private var rules: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(family.name).font(.title.bold())
                    ForEach(howToPlay, id: \.self) { Text($0) }
                }.padding(20)
            }
            .navigationTitle("How to play")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRules = false } } }
        }.presentationDetents([.medium, .large])
    }

    private func play(_ move: LocalDailyMove) {
        guard !pending, var next = game, next.apply(move) else { return }
        if reduceMotion { game = next } else { withAnimation(.easeInOut(duration: 0.22)) { game = next } }
        save()
        PanchaFeel.playLanded(move)
    }
    private func restart() {
        guard !pending, var next = game else { return }
        next.restart()
        game = next
        restarts += 1
        save()
    }
    private func editUndo() {
        guard !pending, var next = game, next.undo() else { return }
        game = next
        save()
    }
    private func save() {
        guard let game, let data = try? JSONEncoder().encode(game.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: saveKey)
    }
    private func propose(_ difficulty: Difficulty) {
        guard !pending, admittedLevels.contains(difficulty) else { return }
        level = difficulty
        if game?.hasProgress == true || brokenSave { confirmNew = true } else { load(difficulty) }
    }
    private func load(_ difficulty: Difficulty) {
        guard admittedLevels.contains(difficulty) else { failedToLoad = true; return }
        level = difficulty
        pending = true
        failedToLoad = false
        brokenSave = false
        let token = UUID()
        generation = token
        let seed = UInt64.random(in: 1...UInt64.max), make = generate
        Task { @MainActor in
            let candidate = await Task.detached(priority: .userInitiated) { make(difficulty, seed) }.value
            guard generation == token else { return }
            pending = false
            if let candidate {
                game = candidate
                save()
            } else {
                failedToLoad = true
                brokenSave = game == nil && UserDefaults.standard.data(forKey: saveKey) != nil
            }
        }
    }
    private func initialLoad() async {
        guard let data = UserDefaults.standard.data(forKey: saveKey) else {
            guard let first = admittedLevels.first else { failedToLoad = true; return }
            load(first)
            return
        }
        let token = UUID()
        generation = token
        pending = true
        let restored = await Task.detached(priority: .userInitiated) { () -> Game? in
            guard let snapshot = try? JSONDecoder().decode(Game.Snapshot.self, from: data) else { return nil }
            return Game.restore(snapshot)
        }.value
        guard generation == token else { return }
        pending = false
        if let restored {
            game = restored
            level = restored.level
        } else {
            failedToLoad = true
            brokenSave = true
        }
    }
}

/// Wooden board colours shared by the point-and-line boards.
enum PanchaWood {
    static let fill = Color(red: 0.82, green: 0.72, blue: 0.55)
    static let line = Color(red: 0.44, green: 0.34, blue: 0.21)
    static let empty = Color(red: 0.90, green: 0.82, blue: 0.66)
    static let rim = Color(red: 0.98, green: 0.87, blue: 0.67)
    static let mine = Color(red: 0.18, green: 0.37, blue: 0.28)
    static let theirs = Color(red: 0.68, green: 0.33, blue: 0.21)
}

/// A point on an engine board, whose coordinates run from −1 to 1.
func panchaPlace(_ point: LeapPoint, size: CGFloat) -> CGPoint {
    let half = (size - 44) / 2
    return CGPoint(x: size / 2 + half * CGFloat(point.x), y: size / 2 + half * CGFloat(point.y))
}

/// "point 3, top left": unique, and says where it is.
func panchaPointName(_ index: Int, _ point: LeapPoint) -> String {
    let vertical = point.y < -0.05 ? "top" : point.y > 0.05 ? "bottom" : "middle"
    let horizontal = point.x < -0.05 ? "left" : point.x > 0.05 ? "right" : "centre"
    return "point \(index + 1), \(vertical) \(horizontal)"
}
