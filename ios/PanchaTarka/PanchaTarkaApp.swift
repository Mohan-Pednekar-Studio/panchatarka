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
    @State private var pending = false
    @State private var loadFailed = false
    @State private var restoreFailed = false
    @State private var generation = UUID()
    @State private var requestedDifficulty: Difficulty = .beginner
    @State private var confirmNew = false
    @State private var started = false
    @Environment(\.colorScheme) private var scheme

    private var forest: Color { Color(red: 0.12, green: 0.30, blue: 0.26) }
    private var gold: Color { Color(red: 0.85, green: 0.63, blue: 0.24) }
    private var goldText: Color { scheme == .dark ? gold : Color(red: 0.55, green: 0.35, blue: 0.08) }
    private var ink: Color { scheme == .dark ? .white : forest }

    var body: some View {
        PracticePage {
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
                    board(session).id(session.id)
                    if family == .pandiagonal { diagonalControl }
                    if session.solved {
                        Label("Solved!", systemImage: "checkmark.seal.fill")
                            .font(.title2.bold()).foregroundStyle(ink)
                        Button("Play another") { request(session.difficulty) }
                            .buttonStyle(.borderedProminent).tint(forest).disabled(pending)
                    } else {
                        keypad(session)
                        controls(session)
                    }
                }
            }
        }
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

    private var squareHeader: some View {
        let entry: PracticeFamily = family == .magic ? .magic : .pandiagonal
        return VStack(spacing: 5) {
            Text(entry.name).font(.system(.title2, design: .serif).weight(.semibold))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
            Text(entry.regionalName).font(.headline).foregroundStyle(goldText)
            Text(entry.description).font(.subheadline)
            if let session {
                if family == .magic {
                    Text("Use every number once. Each row, column and diagonal totals \(session.magicTotal).")
                        .font(.subheadline).multilineTextAlignment(.center)
                } else {
                    Text("Use 1–16 exactly once. Each row, column and wrapping diagonal totals 34.")
                        .font(.subheadline).multilineTextAlignment(.center)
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
        HStack(spacing: 10) {
            ForEach(family.supported) { level in
                let active = level == (session?.difficulty ?? requestedDifficulty)
                Button {
                    if level != session?.difficulty { request(level) }
                } label: {
                    Text(level == .beginner ? "Beginner" : "Easy")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(active ? forest : Color.clear, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(active ? .white : ink)
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(forest.opacity(0.4)))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(active ? [.isSelected] : [])
                .disabled(pending)
            }
        }
    }

    private func board(_ game: SquarePractice) -> some View {
        let size = game.size
        let conflicts = checking ? game.conflicts : []
        return VStack(spacing: 8) {
            HStack {
                Text("Target \(game.magicTotal)").font(.headline)
                Spacer()
                Text("\(game.filled)/\(game.cellCount)").font(.subheadline.monospacedDigit())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 5), count: size), spacing: 5) {
                ForEach(0..<game.cellCount, id: \.self) { cell in
                    let given = game.givens[cell] != nil
                    let wrapped = isWrappedCell(cell)
                    Button {
                        if game.editable(cell) { selected = cell }
                    } label: {
                        VStack(spacing: 2) {
                            Text(game.entries[cell].map(String.init) ?? " ")
                                .font(.title2.weight(given ? .bold : .medium).monospacedDigit())
                            if conflicts.contains(cell) {
                                Image(systemName: "exclamationmark.circle.fill").font(.caption2)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .aspectRatio(1, contentMode: .fit)
                        .background(given ? gold.opacity(0.24) : selected == cell ? gold.opacity(0.48) : Color.primary.opacity(0.065),
                                    in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(
                            selected == cell || wrapped ? goldText : forest.opacity(0.45), lineWidth: selected == cell || wrapped ? 3 : 1))
                        .overlay(alignment: .topLeading) {
                            if wrapped { Circle().fill(goldText).frame(width: 7,height: 7).padding(5) }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Row \(cell / size + 1), column \(cell % size + 1), \(game.entries[cell].map(String.init) ?? "empty")")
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

    private func keypad(_ game: SquarePractice) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
            ForEach(game.symbols, id: \.self) { value in
                Button { edit(value) } label: {
                    Text(String(value)).font(.headline.monospacedDigit())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(ink)
                .accessibilityLabel("Enter \(value)")
                .disabled(selected == nil || pending)
            }
        }
    }

    private func controls(_ game: SquarePractice) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { eraser; undo(game); check; newPuzzle(game) }
            VStack { HStack { eraser; undo(game) }; HStack { check; newPuzzle(game) } }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(ink)
    }

    private var eraser: some View {
        Button { edit(nil) } label: { Label("Erase", systemImage: "eraser") }
            .disabled(selected == nil || pending)
    }
    private func undo(_ game: SquarePractice) -> some View {
        Button { session?.undo(); checking = false; save() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .disabled(!game.canUndo || pending)
    }
    private var check: some View {
        Button { checking.toggle() } label: { Label("Check", systemImage: "checkmark.circle") }
            .disabled(pending)
    }
    private func newPuzzle(_ game: SquarePractice) -> some View {
        Button { request(game.difficulty) } label: { Label("New", systemImage: "arrow.clockwise") }
            .disabled(pending)
    }

    private func edit(_ value: Int?) {
        guard let selected, session?.enter(value, at: selected) == true else { return }
        checking = false
        save()
    }

    private func save() {
        guard let session, let data = session.snapshotData() else { return }
        UserDefaults.standard.set(data, forKey: session.family.saveKey)
    }

    private func request(_ difficulty: Difficulty) {
        guard !pending else { return }
        requestedDifficulty = difficulty
        if session?.hasProgress == true || restoreFailed { confirmNew = true } else { load(difficulty) }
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
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                roman.frame(width: 208)
                devanagari.frame(width: 104)
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(spacing: 4) {
                roman.frame(maxWidth: 208)
                devanagari.frame(maxWidth: 104)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PanchaTarka, पंचतर्क")
        .accessibilityIdentifier("panchatarka-brand-wordmark")
        .accessibilityAddTraits(.isHeader)
    }

    private var roman: some View {
        Image("BrandWordmarkRoman")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
    private var devanagari: some View {
        Image("BrandWordmarkDevanagari")
            .resizable()
            .scaledToFit()
            .accessibilityHidden(true)
    }
}
