import SwiftUI
import PuzzleMechanics

@main
struct PanchaTarkaApp: App {
    var body: some Scene {
        WindowGroup {
#if PANCHATARKA_PUBLIC
            // The dedicated public binary cannot construct the daily hub.
            PublicPracticeHubView()
#else
            PracticeHubView()
#endif
        }
    }
}

/// First playable internal practice. Engine proofs remain in PuzzleMechanics;
/// the view, local practice progress and identity belong to PanchaTarka.
struct SquarePracticeView: View {
    @State private var session: SquarePractice?
    let family: SquareFamily

    init(family: SquareFamily) { self.family = family }
    @State private var wrapDiagonal: Int?
    @State private var selected: Int?
    @State private var checking = false
    @State private var noteMode = false
    @State private var notes = PanchaNotes(puzzle: "")
    @State private var pending = false
    @State private var loadFailed = false
    @State private var restoreFailed = false
    @State private var generation = UUID()
    @State private var requestedDifficulty: Difficulty = .beginner
    @State private var confirmNew = false
    @State private var showRules = false
    @State private var clock = PracticeClock(puzzle: "")
    @State private var restarts = 0
    private var entry: PracticeFamily { family == .magic ? .magic : .pandiagonal }
    @State private var started = false
    @Environment(\.colorScheme) private var scheme

    private var forest: Color { Color(red: 0.12, green: 0.30, blue: 0.26) }
    private var gold: Color { Color(red: 0.85, green: 0.63, blue: 0.24) }
    private var goldText: Color { scheme == .dark ? gold : Color(red: 0.55, green: 0.35, blue: 0.08) }
    private var ink: Color { scheme == .dark ? .white : forest }

    var body: some View {
        PracticePage(adapts: true) {
            VStack(spacing: 14) {
                squareHeader
                difficultyControls
                if pending { ProgressView("Preparing your puzzle…").padding(.vertical, 8) }
                if loadFailed {
                    Text(restoreFailed ? "Your saved practice could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle at this level yet.")
                        .multilineTextAlignment(.center)
                    Button("Try another") { request(requestedDifficulty) }
                        .buttonStyle(.borderedProminent).tint(forest)
                }
                if let session {
                    playArea(session)
                }
            }
        }
        .toolbar {
            if let session {
                ToolbarItem(placement: .principal) {
                    PanchaClockBar(clock: $clock)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !session.solved {
                        PanchaToolbarCheck(isOn: checking) {
                            checking.toggle()
                            if checking, clock.paused { clock.play(at: Date()) }
                        }.disabled(pending)
                    }
                    if PanchaHintTool.isAvailable {
                        PanchaHintTool(next: hint, apply: applyHint)
                            .disabled(session.solved || pending)
                    }
                }
            }
        }
        .panchaClock($clock, family: entry, puzzle: session?.id,
                     moves: session?.entries, solved: session?.solved == true, restarts: restarts, covered: showRules)
        .panchaFirstRules(entry, isPresented: $showRules)
        .sheet(isPresented: $showRules) {
            NavigationStack {
                ScrollView {
                    Text(rulesText)
                        .padding(20)
                }
                .navigationTitle("How to play")
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showRules = false } } }
            }
            .presentationDetents([.medium, .large])
        }
        .panchaSelectFeedback(selected)
        .panchaSolvedFeedback(session?.solved)
        .task {
            guard !started else { return }
            started = true
            await openInitial()
        }
        .onDisappear { generation = UUID() }
        .confirmationDialog("Start a new puzzle?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Start new puzzle", role: .destructive) { load(requestedDifficulty) }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("Your current practice board will be replaced only when a new puzzle is ready.")
        }
    }

    private func restart() {
        guard !pending, session != nil else { return }
        session?.restart()
        restarts += 1
        notes.clearAll()
        saveNotes()
        selected = nil
        checking = false
        save()
    }

    private func playArea(_ session: SquarePractice) -> some View {
        PanchaSplit(spacing: 14) {
            board(session).id(session.id).panchaPaused($clock)
        } second: {
            if family == .pandiagonal { diagonalControl }
            if session.solved {
                PanchaSolvedCard(next: { request(session.difficulty) })
            } else {
                keypad(session).disabled(clock.paused)
                controls(session)
            }
        }
    }

    private var rulesText: String {
        let goal = family == .magic
            ? "Use every number once. Each row, column and diagonal totals the target above the board."
            : "Use 1 to 16 once each. Each row, column and diagonal totals 34, including diagonals that wrap around the edges."
        let note = family == .pandiagonal ? " " + PracticeFamily.pandiagonal.note : ""
        return goal + " Tap an empty square, then a number. Notes pencils in candidates. Check marks squares that break a rule." + note
    }

    private var squareHeader: some View {
        let entry: PracticeFamily = family == .magic ? .magic : .pandiagonal
        return VStack(spacing: 8) {
            PanchaPuzzleHeader(family: entry) {
                if let session {
                    PanchaHeaderTool(symbol: "questionmark", label: "How to play") { showRules = true }
                    PanchaRestartTool { restart() }
                        .disabled(pending || session.solved || (!session.hasProgress && notes.isEmpty))
                    PanchaHeaderTool(symbol: "plus", label: "New puzzle") {
                        request(session.difficulty)
                    }.disabled(pending)
                }
            }
        }
    }

    // Illustrates rule geometry only; no answer, calculation or hint.
    private func isWrappedCell(_ index: Int) -> Bool {
        guard family == .pandiagonal, let wrapDiagonal else { return false }
        let start = wrapDiagonal % 4, direction = wrapDiagonal < 4 ? 1 : -1
        let row = index / 4, column = index % 4
        return column == (start + direction * row + 4) % 4
    }

    private var diagonalControl: some View {
        ViewThatFits(in: .horizontal) {
            HStack { showDiagonal; hideDiagonal }
            VStack { showDiagonal; hideDiagonal }
        }
        .buttonStyle(.bordered).tint(ink)
        .disabled(pending)
    }

    private var showDiagonal: some View {
        Button {
            wrapDiagonal = wrapDiagonal.map { ($0 + 1) % 8 } ?? 2
        } label: {
            Label(wrapDiagonal == nil ? "Show a wrapping diagonal" : "Next diagonal",
                  systemImage: "arrow.turn.down.right")
                .frame(minHeight: 44)
        }
        .accessibilityHint("Highlights a diagonal's cells, including where it wraps across board edges")
    }

    @ViewBuilder private var hideDiagonal: some View {
        if wrapDiagonal != nil {
            Button("Hide") { wrapDiagonal = nil }.frame(minHeight: 44)
        }
    }

    private var difficultyControls: some View {
        PanchaDifficultyBar(levels: family.supported,
                            selected: session?.difficulty ?? requestedDifficulty,
                            disabled: pending) { level in
            if level != session?.difficulty { request(level) }
        }
    }

    private func board(_ game: SquarePractice) -> some View {
        let size = game.size
        let conflicts = checking ? game.conflicts : []
        return VStack(spacing: 8) {
            PanchaStatusCard(title: family == .magic ? "Sum = \(game.magicTotal)" : "Sum = 34, wrapping too",
                             detail: "\(game.filled)/\(game.cellCount) filled")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 5), count: size), spacing: 5) {
                ForEach(0..<game.cellCount, id: \.self) { cell in
                    let given = game.givens[cell] != nil
                    let wrapped = isWrappedCell(cell)
                    Button {
                        if game.editable(cell) { selected = cell }
                    } label: {
                        VStack(spacing: 2) {
                            PanchaCellText(value: game.entries[cell], notes: notes[cell], bold: given)
                            if conflicts.contains(cell) {
                                Image(systemName: "exclamationmark.circle.fill").font(.caption2)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .aspectRatio(1, contentMode: .fit)
                        .background(cellFill(game, cell), in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(
                            selected == cell || wrapped ? goldText : forest.opacity(0.45), lineWidth: selected == cell || wrapped ? 3 : 1))
                        .overlay(alignment: .topLeading) {
                            if wrapped { Circle().fill(goldText).frame(width: 7,height: 7).padding(5) }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Row \(cell / size + 1), column \(cell % size + 1), \(PanchaNotes.spoken(game.entries[cell], notes: notes[cell]))")
                    .accessibilityHint((given ? "Given" : conflicts.contains(cell) ? "Conflicts with the rules" : "Select cell") + (wrapped ? ", highlighted wrapping diagonal" : ""))
                    .accessibilityAddTraits(selected == cell ? [.isSelected] : [])
                    .disabled(given || game.solved || pending)
                }
            }
            .padding(8)
            .background(forest.opacity(0.08), in: RoundedRectangle(cornerRadius: 15))
            if checking {
                Text(conflicts.isEmpty ? "No rule conflicts so far." : "Review the marked cells.")
                    .font(.subheadline)
            }
        }
    }

    // The selected cell, its row and column, and matching numbers stand out.
    private func cellFill(_ game: SquarePractice, _ cell: Int) -> Color {
        if selected == cell { return gold.opacity(0.48) }
        if let selected, let value = game.entries[selected], game.entries[cell] == value {
            return gold.opacity(0.38)
        }
        if game.givens[cell] != nil { return gold.opacity(0.22) }
        if let selected, selected % game.size == cell % game.size || selected / game.size == cell / game.size {
            return forest.opacity(scheme == .dark ? 0.45 : 0.16)
        }
        return Color.primary.opacity(0.065)
    }

    private func keypad(_ game: SquarePractice) -> some View {
        PanchaNumberPad(symbols: game.symbols, used: Set(game.entries.compactMap { $0 }),
                        noteMode: noteMode, disabled: selected == nil || pending) { edit($0) }
    }

    private func controls(_ game: SquarePractice) -> some View {
        HStack(spacing: 10) {
            PanchaTool(title: "Undo", symbol: "arrow.uturn.backward") {
                session?.undo(); checking = false; save()
            }
            .disabled(!game.canUndo || pending || clock.paused)
            PanchaTool(title: "Erase", symbol: "eraser") { edit(nil) }
                .disabled(selected == nil || pending || clock.paused)
            PanchaTool(title: "Notes", symbol: "pencil", isOn: noteMode) { noteMode.toggle() }
                .disabled(pending || clock.paused)
        }
    }

    private func hint() -> LocalDailyMove? {
        switch session {
        case .magic(let x)?: cellHint(x.puzzle.solution)
        case .pandiagonal(let x)?: cellHint(x.puzzle.solution)
        case nil: nil
        }
    }

    private func cellHint(_ solution: [Int]) -> LocalDailyMove? {
        guard let session else { return nil }
        return PracticeHint.cell(entries: session.entries, solution: solution,
                                 selected: selected, editable: session.editable)
            .map { .squareEnter(index: $0.index, value: $0.value) }
    }

    private func applyHint(_ move: LocalDailyMove) {
        guard !pending, case .squareEnter(let index, let value) = move,
              session?.enter(value, at: index) == true else { return }
        selected = index
        notes.clear(index)
        saveNotes()
        checking = false
        save()
    }

    private func edit(_ value: Int?) {
        guard let selected, let game = session, game.editable(selected) else { return }
        if noteMode, let value {
            if game.entries[selected] == nil { notes.toggle(value, at: selected); saveNotes() }
            return
        }
        if value == nil { notes.clear(selected); saveNotes() }
        guard session?.enter(value, at: selected) == true else { return }
        PanchaFeel.play(value == nil ? .clear : .place)
        notes.clear(selected)
        saveNotes()
        checking = false
        save()
    }

    private func saveNotes() {
        guard let session else { return }
        notes.save(key: session.family.saveKey + ".notes")
    }

    private func loadNotes(_ game: SquarePractice) {
        notes = .load(key: game.family.saveKey + ".notes", puzzle: game.id)
    }

    private func save() {
        guard let session, let data = session.snapshotData() else { return }
        UserDefaults.standard.set(data, forKey: session.family.saveKey)
    }

    private func request(_ difficulty: Difficulty) {
        guard !pending else { return }
        requestedDifficulty = difficulty
        if session?.hasProgress == true || !notes.isEmpty || restoreFailed { confirmNew = true } else { load(difficulty) }
    }

    private func load(_ difficulty: Difficulty) {
        requestedDifficulty = difficulty
        pending = true
        loadFailed = false
        restoreFailed = false
        let id = UUID()
        generation = id
        let seed = UInt64.random(in: 1...UInt64.max)
        let requestedFamily = family
        Task { @MainActor in
            let next = await Task.detached(priority: .userInitiated) {
                SquarePractice.generate(family: requestedFamily, difficulty: difficulty, seed: seed)
            }.value
            guard generation == id, family == requestedFamily else { return }
            pending = false
            if let next {
                session = next
                loadNotes(next)
                selected = nil
                checking = false
                wrapDiagonal = nil
                save()
            } else {
                loadFailed = true
            }
        }
    }

    private func openInitial() async {
        pending = true
        let requestedFamily = family
        let token = UUID()
        generation = token
        if let data = UserDefaults.standard.data(forKey: requestedFamily.saveKey) {
            let restored = await Task.detached(priority: .userInitiated) {
                SquarePractice.restore(family: requestedFamily, data: data)
            }.value
            guard generation == token, family == requestedFamily else { return }
            if let restored {
                session = restored
                loadNotes(restored)
                requestedDifficulty = restored.difficulty
            } else {
                restoreFailed = true
                loadFailed = true
            }
            pending = false
            return
        }
        pending = false
        load(.beginner)
    }
}

/// The game title uses authored, scalable Roman and Devanagari artwork, not
/// a system font. Ornament stays in the full brand lockup, outside gameplay.
struct PanchaBrandTitle: View {
    var compact = false
    @Environment(\.panchaLaunchLanding) private var launchDestination
    @Environment(\.panchaLaunchDestination) private var destination
    @Environment(\.panchaLaunchTitleHidden) private var launchTitleHidden

    var body: some View {
        VStack(spacing: 4) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    roman.frame(width: compact ? 170 : 208)
                    devanagari.frame(width: compact ? 86 : 104)
                }
                .fixedSize(horizontal: true, vertical: false)
                VStack(spacing: 4) {
                    roman.frame(maxWidth: compact ? 170 : 208)
                    devanagari.frame(maxWidth: compact ? 86 : 104)
                }
            }
            if !compact {
                Text("Indian Puzzles")
                    .font(.system(.subheadline, design: .serif).weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PanchaTarka, पंचतर्क")
        .accessibilityValue("Indian Puzzles")
        .accessibilityIdentifier("panchatarka-brand-wordmark")
        .accessibilityAddTraits(.isHeader)
    }

    private var roman: some View {
        Image("BrandWordmarkRoman")
            .resizable()
            .scaledToFit()
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if launchDestination, PanchaLaunchLayout.isValid(frame) { destination?.roman = frame }
            }
            .opacity(launchDestination && launchTitleHidden ? 0 : 1)
            .accessibilityHidden(true)
    }
    private var devanagari: some View {
        Image("BrandWordmarkDevanagari")
            .resizable()
            .scaledToFit()
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame in
                if launchDestination, PanchaLaunchLayout.isValid(frame) { destination?.devanagari = frame }
            }
            .opacity(launchDestination && launchTitleHidden ? 0 : 1)
            .accessibilityHidden(true)
    }
}
