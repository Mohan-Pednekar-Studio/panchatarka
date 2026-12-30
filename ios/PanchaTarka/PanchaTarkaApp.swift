import SwiftUI
import PuzzleMechanics

@main
struct PanchaTarkaApp: App {
    var body: some Scene {
        WindowGroup { MagicSquarePractice() }
    }
}

/// First playable internal practice. Engine proofs remain in PuzzleMechanics;
/// the view, local practice progress and identity belong to PanchaTarka.
private struct MagicSquarePractice: View {
    @State private var session: MagicSquareSession?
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

    private let saveKey = "panchatarka.practice.magic-square.v2"
    private var forest: Color { Color(red: 0.12, green: 0.30, blue: 0.26) }
    private var gold: Color { Color(red: 0.85, green: 0.63, blue: 0.24) }
    private var surface: Color { scheme == .dark ? Color(red: 0.06, green: 0.12, blue: 0.10) : Color(red: 0.99, green: 0.96, blue: 0.89) }
    private var ink: Color { scheme == .dark ? .white : forest }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                difficultyControls
                if pending { ProgressView("Preparing your puzzle…").padding(.vertical, 8) }
                if loadFailed {
                    Text(restoreFailed ? "Your saved practice could not be opened. Start a new puzzle only if you want to replace it." : "Could not prepare a puzzle at this level yet.")
                        .multilineTextAlignment(.center)
                    Button("Try another") { request(requestedDifficulty) }
                        .buttonStyle(.borderedProminent).tint(forest)
                }
                if let session {
                    board(session).id(session.puzzle.id)
                    if session.solved {
                        Label("Solved!", systemImage: "checkmark.seal.fill")
                            .font(.title2.bold()).foregroundStyle(ink)
                        Button("Play another") { request(session.puzzle.difficulty) }
                            .buttonStyle(.borderedProminent).tint(forest).disabled(pending)
                    } else {
                        keypad(session)
                        controls(session)
                    }
                }
                Text("Local practice · more puzzle families coming")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 18)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        }
        .background(surface.ignoresSafeArea())
        .foregroundStyle(ink)
        .task {
            guard !started else { return }
            started = true
            await openInitial()
        }
        .confirmationDialog("Start a new puzzle?", isPresented: $confirmNew, titleVisibility: .visible) {
            Button("Start new puzzle", role: .destructive) { load(requestedDifficulty) }
            Button("Keep playing", role: .cancel) {}
        } message: {
            Text("Your current practice board will be replaced only when a new puzzle is ready.")
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("PanchaTarka").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text("पंचतर्क").font(.title2.weight(.semibold)).foregroundStyle(gold)
            Label("Bhadra Ganita", systemImage: "square.grid.3x3.fill")
                .font(.title3.bold()).padding(.top, 8)
                .accessibilityLabel("Bhadra Ganita, Magic Square")
            Text("भद्रगणित · Magic Square").font(.subheadline.weight(.medium))
            if let session {
                Text("Use every number once. Each row, column and diagonal totals \(session.magicTotal).")
                    .font(.subheadline).multilineTextAlignment(.center)
            }
        }
    }

    private var difficultyControls: some View {
        HStack(spacing: 10) {
            ForEach(MagicSquareSession.supported) { level in
                let active = level == (session?.puzzle.difficulty ?? requestedDifficulty)
                Button {
                    if level != session?.puzzle.difficulty { request(level) }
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

    private func board(_ game: MagicSquareSession) -> some View {
        let size = game.puzzle.size
        let conflicts = checking ? game.conflicts : []
        return VStack(spacing: 8) {
            HStack {
                Text("Target \(game.magicTotal)").font(.headline)
                Spacer()
                Text("\(game.filled)/\(game.puzzle.cellCount)").font(.subheadline.monospacedDigit())
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 44), spacing: 5), count: size), spacing: 5) {
                ForEach(0..<game.puzzle.cellCount, id: \.self) { cell in
                    let given = game.puzzle.givens[cell] != nil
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
                            selected == cell ? gold : forest.opacity(0.45), lineWidth: selected == cell ? 3 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Row \(cell / size + 1), column \(cell % size + 1), \(game.entries[cell].map(String.init) ?? "empty")")
                    .accessibilityHint(given ? "Given" : conflicts.contains(cell) ? "Conflicts with the rules" : "Select cell")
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

    private func keypad(_ game: MagicSquareSession) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
            ForEach(game.puzzle.symbols, id: \.self) { value in
                Button { edit(value) } label: {
                    Text(String(value)).font(.headline.monospacedDigit())
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .tint(forest)
                .accessibilityLabel("Enter \(value)")
                .disabled(selected == nil || pending)
            }
        }
    }

    private func controls(_ game: MagicSquareSession) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack { eraser; undo(game); check; newPuzzle(game) }
            VStack { HStack { eraser; undo(game) }; HStack { check; newPuzzle(game) } }
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
        .tint(forest)
    }

    private var eraser: some View {
        Button { edit(nil) } label: { Label("Erase", systemImage: "eraser") }
            .disabled(selected == nil || pending)
    }
    private func undo(_ game: MagicSquareSession) -> some View {
        Button { session?.undo(); checking = false; save() } label: { Label("Undo", systemImage: "arrow.uturn.backward") }
            .disabled(!game.canUndo || pending)
    }
    private var check: some View {
        Button { checking.toggle() } label: { Label("Check", systemImage: "checkmark.circle") }
            .disabled(pending)
    }
    private func newPuzzle(_ game: MagicSquareSession) -> some View {
        Button { request(game.puzzle.difficulty) } label: { Label("New", systemImage: "arrow.clockwise") }
            .disabled(pending)
    }

    private func edit(_ value: Int?) {
        guard let selected, session?.enter(value, at: selected) == true else { return }
        checking = false
        save()
    }

    private func save() {
        guard let snapshot = session?.snapshot, let data = try? JSONEncoder().encode(snapshot) else { return }
        UserDefaults.standard.set(data, forKey: saveKey)
    }

    private func request(_ difficulty: Difficulty) {
        guard !pending else { return }
        requestedDifficulty = difficulty
        if session?.hasProgress == true { confirmNew = true } else { load(difficulty) }
    }

    private func load(_ difficulty: Difficulty) {
        requestedDifficulty = difficulty
        pending = true
        loadFailed = false
        restoreFailed = false
        let id = UUID()
        generation = id
        let seed = UInt64.random(in: 1...UInt64.max)
        Task { @MainActor in
            let next = await Task.detached(priority: .userInitiated) {
                MagicSquareSession.generate(difficulty: difficulty, seed: seed)
            }.value
            guard generation == id else { return }
            pending = false
            if let next {
                session = next
                selected = nil
                checking = false
                save()
            } else {
                loadFailed = true
            }
        }
    }

    private func openInitial() async {
        pending = true
        if let data = UserDefaults.standard.data(forKey: saveKey) {
            if let snapshot = try? JSONDecoder().decode(MagicSquareSession.Snapshot.self, from: data),
               let restored = await Task.detached(priority: .userInitiated, operation: { MagicSquareSession.restore(snapshot) }).value {
                session = restored
                requestedDifficulty = restored.puzzle.difficulty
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
