import SwiftUI
import PuzzleMechanics

/// A modern number-pyramid practice inspired by the summing rule of Meru
/// Prastara: every stone is the sum of the two it rests on.
struct MeruPracticeView: View {
    @State private var game: MeruPracticeState?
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
        game.map { "\($0.puzzle.difficulty.rawValue)-\($0.puzzle.seed)" }
    }
    @State private var opened = false
    @State private var generation = UUID()
    @Environment(\.colorScheme) private var scheme
    private var admittedLevels: [Difficulty] { PracticeFamily.meru.phonePreviewBands(nativeBands: MeruPracticeState.supported) }
    private var palette: PanchaPalette { PanchaPalette(scheme) }

    var body: some View {
        VStack(spacing: 12) {
            PanchaPuzzleHeader(family: .meru) {
                if let game {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules = true }
                    PanchaRestartTool { restart() }
                        .disabled(pending || game.solved || !game.hasProgress)
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        propose(game.puzzle.difficulty)
                    }.disabled(pending || !admittedLevels.contains(game.puzzle.difficulty))
                }
            }
            if admittedLevels.isEmpty {
                Text(game == nil ? "No new difficulties are currently available." : "No new difficulties are currently available. You can keep playing your saved puzzle.")
                    .font(.subheadline).multilineTextAlignment(.center)
            } else {
                PanchaDifficultyBar(levels: admittedLevels,
                                    selected: game?.puzzle.difficulty ?? level,
                                    disabled: pending) { propose($0) }
                if let game, !admittedLevels.contains(game.puzzle.difficulty) {
                    Text("This saved difficulty is unavailable for new puzzles. Keep playing or choose an available difficulty.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
            }
            if pending { ProgressView("Preparing your puzzle…") }
            if failed {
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
            if let game {
                playArea(game)
            }
        }
        .foregroundStyle(palette.ink)
        .panchaSelectFeedback(selected)
        .panchaSolvedFeedback(game?.solved)
        .task {
            guard !opened else { return }
            opened = true
            await initialLoad()
        }
        .onDisappear { generation = UUID() }
        .confirmationDialog("Start a new puzzle?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Start new puzzle", role: .destructive) { load(level) }
                .disabled(pending || !admittedLevels.contains(level))
            Button("Keep playing", role: .cancel) {}
        } message: { Text("Your board will be replaced only when a new puzzle is ready.") }
        .toolbar {
            if let game {
                ToolbarItem(placement: .principal) {
                    PanchaClockBar(clock: $clock)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if PanchaHintTool.isAvailable {
                        PanchaHintTool(next: { self.game?.hint(selected: selected) }, apply: applyHint)
                            .disabled(game.solved || pending)
                    }
                }
            }
        }
        .panchaClock($clock, family: .meru, puzzle: boardID,
                     moves: game?.entries, solved: game?.solved == true, restarts: restarts, covered: showRules)
        .panchaFirstRules(.meru, isPresented: $showRules)
        .sheet(isPresented: $showRules) {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Number pyramid").font(.title.bold())
                        Text("Every stone above the bottom row holds the sum of the two stones directly below it. Fill all the empty stones with whole numbers above zero. When no sum has just one gap, give one stone a trial number and see which sums agree.")
                        Text("This is a modern practice puzzle inspired by the summing rule of Meru Prastara, the mountain-shaped arrangement of the Sanskrit prosody tradition. It is not a historical puzzle.")
                    }.padding(20)
                }
                .navigationTitle("How to play")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRules = false } } }
            }.presentationDetents([.medium, .large])
        }
    }

    private func pyramid(_ state: MeruPracticeState) -> some View {
        let conflicts = state.conflicts
        return VStack(spacing: 6) {
            ForEach(0..<NumberPyramidGenerator.rows, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0...row, id: \.self) { column in
                        stone(row * (row + 1) / 2 + column, row: row, column: column,
                              state: state, wrong: conflicts)
                    }
                }
            }
        }
    }

    private func stone(_ index: Int, row: Int, column: Int, state: MeruPracticeState, wrong: Set<Int>) -> some View {
        let value = state.entries[index]
        let given = state.puzzle.givens[index] != nil
        let border: Color = selected == index && !state.solved ? palette.accent
            : wrong.contains(index) ? palette.alert : palette.line
        return Button { selected = index } label: {
            Text(value.map(String.init) ?? " ")
                .font(.title3.weight(given ? .bold : .regular).monospacedDigit())
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: 62, minHeight: 48)
                .background(given ? palette.gold.opacity(0.25) : palette.tint,
                            in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(border, lineWidth: selected == index || wrong.contains(index) ? 3 : 1)
                }
        }
        .buttonStyle(.plain)
        .disabled(pending || !state.editable(index))
        .accessibilityLabel("Row \(row + 1), stone \(column + 1), \(value.map(String.init) ?? "empty")\(given ? ", given" : "")\(wrong.contains(index) ? ", sum does not add up" : "")")
        .accessibilityAddTraits(selected == index ? [.isSelected] : [])
    }

    private func keypad(_ state: MeruPracticeState) -> some View {
        let ready = selected.map(state.editable) == true && !pending
        return VStack(spacing: 6) {
            ForEach([[1, 2, 3, 4, 5], [6, 7, 8, 9, 0]], id: \.self) { digits in
                HStack(spacing: 6) {
                    ForEach(digits, id: \.self) { digit in
                        Button { type(digit) } label: {
                            Text("\(digit)").font(.title3.monospacedDigit())
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }.buttonStyle(.bordered)
                    }
                }
            }
            Button("Clear stone") { clear() }
                .buttonStyle(.bordered)
        }
        .disabled(!ready)
    }

    private func type(_ digit: Int) {
        guard !pending, let selected, game?.type(digit, at: selected) == true else { return }
        PanchaFeel.play(.place)
        save()
    }
    private func clear() {
        guard !pending, let selected, game?.enter(nil, at: selected) == true else { return }
        PanchaFeel.play(.clear)
        save()
    }
    private func applyHint(_ move: LocalDailyMove) {
        guard !pending, case .squareEnter(let index, let value) = move,
              game?.enter(value, at: index) == true else { return }
        selected = index
        save()
    }
    private func editUndo() {
        guard !pending, game?.undo() == true else { return }
        save()
    }
    private func restart() {
        guard !pending, game != nil else { return }
        game?.restart();restarts += 1
        selected = nil
        save()
    }
    private func playArea(_ game: MeruPracticeState) -> some View {
        PanchaSplit {
            HStack {
                Text(game.solved ? "Your completed mountain" : "Raise the mountain").font(.headline)
                Spacer()
                if !game.solved { Text("\(game.filled)/\(game.entries.count) stones").monospacedDigit() }
            }

            pyramid(game).panchaPaused($clock)
        } second: {
            Text(game.solved ? "Every stone is the sum of the two it rests on." : "Each stone is the sum of the two stones below it. Tap an empty stone, then type its number.")
                .font(.subheadline).multilineTextAlignment(.center)
            if game.solved {
                if admittedLevels.contains(game.puzzle.difficulty) && !pending {
                    PanchaSolvedCard(next: { propose(game.puzzle.difficulty) })
                } else {
                    PanchaSolvedCard()
                }
            } else {
                keypad(game).disabled(clock.paused)
            }
            HStack(spacing: 10) {
                PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") { editUndo() }
                    .disabled(!game.canUndo || pending || clock.paused)
            }
        }
    }

    private func save() {
        guard let game, let data = try? JSONEncoder().encode(game.snapshot) else { return }
        UserDefaults.standard.set(data, forKey: MeruPracticeState.saveKey)
    }
    private func propose(_ difficulty: Difficulty) {
        guard !pending, admittedLevels.contains(difficulty) else { return }
        level = difficulty
        if (game?.hasProgress == true && game?.solved != true) || brokenSave { confirmNew = true }
        else { load(difficulty) }
    }
    private func load(_ difficulty: Difficulty) {
        guard admittedLevels.contains(difficulty) else { failed = true; return }
        level = difficulty
        pending = true
        failed = false
        brokenSave = false
        let token = UUID()
        generation = token
        let seed = UInt64.random(in: 1...UInt64.max)
        Task { @MainActor in
            let candidate = await Task.detached(priority: .userInitiated) {
                MeruPracticeState.generate(difficulty: difficulty, seed: seed)
            }.value
            guard generation == token else { return }
            pending = false
            if let candidate {
                game = candidate
                selected = nil
                save()
            } else {
                failed = true
                brokenSave = game == nil && UserDefaults.standard.data(forKey: MeruPracticeState.saveKey) != nil
            }
        }
    }
    private func initialLoad() async {
        guard let data = UserDefaults.standard.data(forKey: MeruPracticeState.saveKey) else {
            guard let first = admittedLevels.first else { failed = true; return }
            load(first)
            return
        }
        let token = UUID()
        generation = token
        pending = true
        let restored = await Task.detached(priority: .userInitiated) { () -> MeruPracticeState? in
            guard let snapshot = try? JSONDecoder().decode(MeruPracticeState.Snapshot.self, from: data) else { return nil }
            return MeruPracticeState.restore(snapshot)
        }.value
        guard generation == token else { return }
        pending = false
        if let restored {
            game = restored
            level = restored.puzzle.difficulty
        } else {
            failed = true
            brokenSave = true
        }
    }
}
