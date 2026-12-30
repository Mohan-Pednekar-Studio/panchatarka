import SwiftUI
import PuzzleMechanics

@main
struct PanchaTarkaApp: App {
    var body: some Scene {
        WindowGroup { SquarePracticeView() }
    }
}

/// First playable internal practice. Engine proofs remain in PuzzleMechanics;
/// the view, local practice progress and identity belong to PanchaTarka.
private struct SquarePracticeView: View {
    @State private var session: SquarePractice?
    @State private var family: SquareFamily = .magic
    private enum PracticeMode:Equatable {case square,hunt,loop,knight,relay,mill}
    @State private var mode:PracticeMode = .square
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
    private var surface: Color { scheme == .dark ? Color(red: 0.06, green: 0.12, blue: 0.10) : Color(red: 0.99, green: 0.96, blue: 0.89) }
    private var ink: Color { scheme == .dark ? .white : forest }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header
                if mode == .hunt {
                    HuntPracticeView()
                } else if mode == .loop {
                    LoopPracticeView()
                } else if mode == .knight {
                    KnightPracticeView()
                } else if mode == .relay {
                    RelayPracticeView()
                } else if mode == .mill {
                    MillPracticeView()
                } else {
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
            PanchaBrandTitle()
            familySelector.padding(.top, 8)
            if mode == .square {
                Text(family == .magic ? "Magic Square" : "Pandiagonal Magic Square")
                    .font(.title3.bold()).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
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
    }

    private var familySelector: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    familyButton(.magic).id("magic")
                    familyButton(.pandiagonal).id("pandiagonal")
                    huntButton.id("hunt")
                    loopButton.id("loop")
                    knightButton.id("knight")
                    relayButton.id("relay")
                    millButton.id("mill")
                }.fixedSize(horizontal: true, vertical: false)
            }
            .onChange(of: mode) { _,active in
                switch active {
                case .square:proxy.scrollTo(family.rawValue,anchor:.center)
                case .hunt:proxy.scrollTo("hunt",anchor:.center)
                case .loop:proxy.scrollTo("loop",anchor:.center)
                case .knight:proxy.scrollTo("knight",anchor:.center)
                case .relay:proxy.scrollTo("relay",anchor:.center)
                case .mill:proxy.scrollTo("mill",anchor:.center)
                }
            }
            .onChange(of: family) { _,active in
                if mode == .square { proxy.scrollTo(active.rawValue,anchor:.center) }
            }
        }
    }

    private func familyButton(_ option: SquareFamily) -> some View {
        let active = mode == .square && family == option
        let roman = option == .magic ? "Bhadra Ganita" : "Sarvatobhadra"
        let native = option == .magic ? "भद्रगणित" : "सर्वतोभद्र"
        return Button { changeFamily(option) } label: {
            VStack(spacing: 3) {
                Text(roman).font(.subheadline.bold())
                Text(native).font(.caption.weight(.medium)).foregroundStyle(active ? gold.opacity(0.95) : goldText)
            }
            .padding(.vertical, 8).padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(active ? forest : Color.clear, in: RoundedRectangle(cornerRadius: 12))
            .foregroundStyle(active ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityLabel(roman + (option == .magic ? ", Magic Square" : ", Pandiagonal Magic Square"))
        .accessibilityAddTraits(active ? [.isSelected] : [])
    }

    private var huntButton: some View {
        Button {
            guard !pending, mode != .hunt else { return }
            save(); mode = .hunt
        } label: {
            VStack(spacing: 3) {
                Text("Aadu Puli Attam").font(.subheadline.bold())
                Text("ஆடு புலி ஆட்டம்").font(.caption.weight(.medium)).foregroundStyle(mode == .hunt ? gold : goldText)
            }
            .padding(.vertical,8).padding(.horizontal,10)
            .frame(minHeight:44)
            .background(mode == .hunt ? forest : Color.clear,in:RoundedRectangle(cornerRadius:12))
            .foregroundStyle(mode == .hunt ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityAddTraits(mode == .hunt ? [.isSelected] : [])
        .accessibilityLabel("Aadu Puli Attam, Goat and Tiger")
    }

    private var loopButton: some View {
        Button {
            guard !pending, mode != .loop else { return }
            save(); mode = .loop
        } label: {
            VStack(spacing: 3) {
                Text("Pulli Kolam").font(.subheadline.bold())
                Text("புள்ளிக் கோலம்").font(.caption.weight(.medium)).foregroundStyle(mode == .loop ? gold : goldText)
            }
            .padding(.vertical,8).padding(.horizontal,10)
            .frame(minHeight:44)
            .background(mode == .loop ? forest : Color.clear,in:RoundedRectangle(cornerRadius:12))
            .foregroundStyle(mode == .loop ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityAddTraits(mode == .loop ? [.isSelected] : [])
        .accessibilityLabel("Pulli Kolam-inspired, Single-loop practice")
    }

    private var knightButton: some View {
        Button {
            guard !pending, mode != .knight else { return }
            save(); mode = .knight
        } label: {
            VStack(spacing: 3) {
                Text("Turagapada").font(.subheadline.bold())
                Text("तुरगपद").font(.caption.weight(.medium)).foregroundStyle(mode == .knight ? gold : goldText)
            }
            .padding(.vertical,8).padding(.horizontal,10)
            .frame(minHeight:44)
            .background(mode == .knight ? forest : Color.clear,in:RoundedRectangle(cornerRadius:12))
            .foregroundStyle(mode == .knight ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityAddTraits(mode == .knight ? [.isSelected] : [])
        .accessibilityLabel("Turagapada, Knight’s Tour")
    }

    private var relayButton: some View {
        Button {
            guard !pending, mode != .relay else { return }
            save(); mode = .relay
        } label: {
            VStack(spacing: 3) {
                Text("Pallanguzhi").font(.subheadline.bold())
                Text("பல்லாங்குழி").font(.caption.weight(.medium)).foregroundStyle(mode == .relay ? gold : goldText)
            }
            .padding(.vertical,8).padding(.horizontal,10)
            .frame(minHeight:44)
            .background(mode == .relay ? forest : Color.clear,in:RoundedRectangle(cornerRadius:12))
            .foregroundStyle(mode == .relay ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityAddTraits(mode == .relay ? [.isSelected] : [])
        .accessibilityLabel("Pallanguzhi, Seed-sowing tactics")
    }

    private var millButton: some View {
        Button {
            guard !pending, mode != .mill else { return }
            save(); mode = .mill
        } label: {
            VStack(spacing: 3) {
                Text("Navakankari").font(.subheadline.bold())
                Text("ಸಾಲು ಮನೆ ಆಟ").font(.caption.weight(.medium)).foregroundStyle(mode == .mill ? gold : goldText)
            }
            .padding(.vertical,8).padding(.horizontal,10)
            .frame(minHeight:44)
            .background(mode == .mill ? forest : Color.clear,in:RoundedRectangle(cornerRadius:12))
            .foregroundStyle(mode == .mill ? .white : ink)
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(forest.opacity(0.4)))
        }
        .buttonStyle(.plain).disabled(pending)
        .accessibilityAddTraits(mode == .mill ? [.isSelected] : [])
        .accessibilityLabel("Navakankari, Nine Men’s Morris placement tactics")
    }

    private func changeFamily(_ next: SquareFamily) {
        guard !pending else { return }
        mode = .square
        guard next != family else { return }
        // Each family's existing board persists independently and never needs
        // replacement confirmation merely for switching views.
        save()
        started = true
        family = next
        session = nil
        selected = nil
        checking = false
        wrapDiagonal = nil
        requestedDifficulty = .beginner
        loadFailed = false
        restoreFailed = false
        pending = true
        Task { @MainActor in await openInitial() }
    }

    // Illustrates rule geometry only; no answer, calculation or hint.
    private func isWrappedCell(_ index: Int) -> Bool {
        guard family == .pandiagonal, let wrapDiagonal else { return false }
        let start = wrapDiagonal % 4, direction = wrapDiagonal < 4 ? 1 : -1
        let row = index / 4, column = index % 4
        return column == (start + direction * row + 4) % 4
    }

    private var diagonalControl: some View {
        HStack {
            Button {
                wrapDiagonal = wrapDiagonal.map { ($0 + 1) % 8 } ?? 2
            } label: {
                Label(wrapDiagonal == nil ? "Show a wrapping diagonal" : "Next diagonal",
                      systemImage: "arrow.turn.down.right")
                    .frame(minHeight: 44)
            }
            .accessibilityHint("Highlights a diagonal's cells, including where it wraps across board edges")
            if wrapDiagonal != nil {
                Button("Hide") { wrapDiagonal = nil }
                    .frame(minHeight: 44)
            }
        }
        .buttonStyle(.bordered).tint(forest)
        .disabled(pending)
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
                .tint(forest)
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
        .tint(forest)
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
private struct PanchaBrandTitle: View {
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
