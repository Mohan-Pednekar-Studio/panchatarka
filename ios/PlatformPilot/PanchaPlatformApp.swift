import SwiftUI
import PuzzleMechanics

/// Independent native practice pilot, intentionally separate from the phone's
/// ad, daily, friend, entitlement and sync code. All boards are real engine
/// sessions, not demonstrations of the finished phone experience.
@main
struct PanchaPlatformApp: App {
    var body: some Scene {
        #if os(macOS) || os(visionOS)
        Window("PanchaTarka", id: "pancha-practice") { PlatformCatalogueRoute() }
            .defaultSize(width: 860, height: 720)
        #else
        WindowGroup { PlatformCatalogueRoute() }
        #endif
    }
}

private struct PlatformCatalogueRoute:View {
    @State private var legacy=false
    var body:some View {
        if legacy {
            VStack {
                Button("Full puzzle catalogue",systemImage:"chevron.left"){legacy=false}
                PlatformPracticeHome()
            }
        } else {
            PortableCatalogueHome(legacy:{legacy=true})
        }
    }
}

private struct PlatformPracticeHome: View {
    @State private var family: SquareFamily?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Group {
            if let family {
                #if os(tvOS)
                PlatformSquareView(family: family, back: { self.family = nil })
                    .id(family)
                    .onExitCommand { self.family = nil }
                #else
                PlatformSquareView(family: family, back: { self.family = nil }).id(family)
                #endif
            } else {
                GeometryReader { viewport in
                    ScrollView {
                        VStack(spacing: 24) {
                            PlatformBrand()
                            Text("Practice").font(.title.bold())
                                .accessibilityAddTraits(.isHeader)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16),
                                                      count: PortablePracticeLayout.homeColumns(width: viewport.size.width,
                                                                                               accessibilityText: dynamicTypeSize.isAccessibilitySize)), spacing: 16) {
                                ForEach(SquareFamily.allCases) { item in
                                    let entry = item == .magic ? PracticeFamily.magic : .pandiagonal
                                    Button {
                                        family = item
                                    } label: {
                                        HStack(spacing: 16) {
                                            Image(systemName: entry.symbol)
                                                .font(.title)
                                                .accessibilityHidden(true)
                                            VStack(alignment: .leading, spacing: 4) {
                                                Text(entry.name).font(.headline)
                                                Text(entry.regionalName)
                                                Text(entry.description).font(.caption)
                                            }
                                            Spacer(minLength: 0)
                                            Image(systemName: "chevron.right").accessibilityHidden(true)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                    }
                                    .buttonStyle(.bordered)
                                    .accessibilityLabel("\(entry.name), \(entry.regionalName), \(entry.description)")
                                }
                            }
                            Text("Local practice · progress stays on this device")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: 1050)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .background(Color("LaunchBackground"))
        .tint(scheme == .dark ? Color(red: 0.92, green: 0.71, blue: 0.29)
                             : Color(red: 0.12, green: 0.30, blue: 0.26))
    }
}

private struct PlatformBrand: View {
    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 20) { roman.frame(width: 260); devanagari.frame(width: 145) }
            VStack(spacing: 6) { roman.frame(maxWidth: 240); devanagari.frame(maxWidth: 120) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PanchaTarka, पंचतर्क")
    }
    private var roman: some View { Image("BrandWordmarkRoman").resizable().scaledToFit() }
    private var devanagari: some View { Image("BrandWordmarkDevanagari").resizable().scaledToFit() }
}

private struct PlatformSquareView: View {
    let family: SquareFamily
    let back: () -> Void
    @State private var practice: PortableSquarePractice
    @State private var loading = PortablePracticeLoading()
    @State private var generationTask: Task<Void, Never>?
    @State private var loadFailed = false
    @State private var requested: Difficulty = .beginner
    @State private var confirmReplace = false
    @State private var confirmRestart = false
    @State private var showRules = false
    @State private var checkReport: PortablePracticeCheck?
    @State private var showCheck = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(family: SquareFamily, back: @escaping () -> Void) {
        self.family = family
        self.back = back
        _practice = State(initialValue: PortableSquarePractice(family: family, saved: nil))
    }

    private var pending: Bool { loading.pending }

    private var gold: Color {
        scheme == .dark ? Color(red: 0.92, green: 0.71, blue: 0.29)
                        : Color(red: 0.55, green: 0.35, blue: 0.08)
    }
    private var cellSize: CGFloat {
        #if os(tvOS)
        86
        #else
        52
        #endif
    }

    var body: some View {
        // Read the actual window viewport before the vertical ScrollView can
        // propose an unbounded content height. Width alone is not landscape.
        GeometryReader { viewport in scrollContent(viewport: viewport.size) }
        .task { await restoreOrOpen() }
        .onDisappear {
            generationTask?.cancel()
            generationTask = nil
            loading.abandonPending()
        }
        .sheet(isPresented: $showRules) { rulesSheet }
        .alert("Check puzzle", isPresented: $showCheck, presenting: checkReport) { report in
            if report.wrongCount > 0 {
                Button("Remove wrong entries", role: .destructive) { removeWrongEntries(report) }
                Button("Keep entries", role: .cancel) {}
            } else {
                Button("Done", role: .cancel) {}
            }
        } message: { report in Text(report.summary) }
        .alert("Restart this puzzle?", isPresented: $confirmRestart) {
            Button("Restart", role: .destructive) { restart() }
            Button("Keep playing", role: .cancel) {}
        } message: { Text("Your entries and undo history will be cleared. The same puzzle and given numbers will remain.") }
        .alert("Replace saved practice?", isPresented: $confirmReplace) {
            Button("Start new puzzle", role: .destructive) { prepare(requested) }
            Button("Keep practice", role: .cancel) {}
        } message: { Text("Your saved board is replaced only when a new puzzle is ready.") }
    }

    private func scrollContent(viewport: CGSize) -> some View {
        ScrollView {
            VStack(spacing: 18) {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        Button("Practice", systemImage: "chevron.left", action: back)
                        Spacer()
                        Text(practice.catalogEntry.name).font(.headline)
                        titleActions
                    }
                    VStack(spacing: 8) {
                        HStack {
                            Button("Practice", systemImage: "chevron.left", action: back)
                            Spacer()
                            Text(practice.catalogEntry.name).font(.headline)
                        }
                        titleActions
                    }
                }.buttonStyle(.bordered)
                Text(practice.catalogEntry.regionalName).font(.title2)
                    .accessibilityAddTraits(.isHeader)
                HStack {
                    ForEach(practice.supportedLevels) { level in
                        Button(level.rawValue.capitalized) { request(level) }
                            .buttonStyle(.bordered)
                            .accessibilityAddTraits(practice.session?.difficulty == level ? [.isSelected] : [])
                            .disabled(pending)
                    }
                }
                Text(family == .magic
                    ? "Use every number once. Each row, column and diagonal totals the target."
                    : "Use 1 to 16 once. Every row, column and diagonal (including wrapping diagonals) totals 34.")
                    .font(.callout).multilineTextAlignment(.center)
                if pending { ProgressView("Preparing your puzzle…") }
                if practice.unreadableSave {
                    Text("Saved practice cannot be opened. Start another puzzle only if you wish to replace it.")
                        .foregroundStyle(.secondary)
                }
                if loadFailed {
                    Text("Could not prepare a puzzle. Your existing practice has not changed.")
                        .foregroundStyle(.secondary)
                }
                if let game = practice.session {
                    check
                        .buttonStyle(.bordered)
                    Text("Sum = \(game.magicTotal) · \(game.filled)/\(game.cellCount) filled")
                        .font(.headline)
                    if PortablePracticeLayout.allowsSideBySide(in: viewport, accessibilityText: dynamicTypeSize.isAccessibilitySize) {
                        ViewThatFits(in: .horizontal) {
                            HStack(alignment: .top, spacing: 32) { board(game); playControls(game) }
                            VStack(spacing: 18) { board(game); playControls(game) }
                        }
                    } else {
                        VStack(spacing: 18) { board(game); playControls(game) }
                    }
                } else if !pending {
                    Button("Start a puzzle") { request(.beginner) }.buttonStyle(.borderedProminent)
                }
            }
            .frame(maxWidth: 1050)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }


    private var titleActions: some View {
        HStack {
            Button("How to play", systemImage: "questionmark.circle") { showRules = true }
            Button("Restart", systemImage: "arrow.counterclockwise") { confirmRestart = true }
                .disabled(practice.session == nil || pending)
        }
    }

    private var rulesSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("How to play").font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text(practice.catalogEntry.name).font(.headline)
                ForEach(practice.rules, id: \.self) { Text($0) }
                Button("Done") { showRules = false }.buttonStyle(.borderedProminent)
            }.frame(maxWidth: 520).padding(24)
        }
        .onAppear { UserDefaults.standard.set(true, forKey: practice.rulesSeenKey) }
    }

    private func requestCheck() {
        guard !pending, let report = practice.checkReport else { return }
        checkReport = report
        showCheck = true
    }

    private func removeWrongEntries(_ report: PortablePracticeCheck) {
        guard !pending, practice.removeWrongEntries(report) else { return }
        checkReport = nil
        persist()
    }

    private func restart() {
        guard !pending, practice.restart() else { return }
        checkReport = nil
        persist()
    }

    private func board(_ game: SquarePractice) -> some View {
        VStack(spacing: 6) {
            ForEach(0..<game.size, id: \.self) { row in
                HStack(spacing: 6) {
                    ForEach(0..<game.size, id: \.self) { column in
                        let i = row * game.size + column
                        let label = game.entries[i].map(String.init) ?? "–"
                        if game.givens[i] != nil || game.solved {
                            Text(label).font(.title2.bold())
                                .frame(width: cellSize, height: cellSize)
                                .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                                .accessibilityLabel(spoken(game, i))
                        } else {
                            Button {
                                _ = practice.select(i)
                            } label: {
                                VStack(spacing: 2) {
                                    Text(label).font(.title2)
                                }
                                .frame(width: cellSize, height: cellSize)
                                .overlay(RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(practice.selected == i ? gold : .clear, lineWidth: 3))
                            }
                            .buttonStyle(.bordered)
                            .accessibilityLabel(spoken(game, i))
                            .accessibilityAddTraits(practice.selected == i ? [.isSelected] : [])
                            .disabled(pending)
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Puzzle board")
    }

    @ViewBuilder private func playControls(_ game: SquarePractice) -> some View {
        VStack(spacing: 12) {
            if game.solved {
                Label("Solved!", systemImage: "checkmark.seal.fill").font(.title2.bold())
                Button("Next puzzle") { request(game.difficulty) }.buttonStyle(.borderedProminent)
                    .disabled(pending)
            } else {
                Text(practice.selected.map { "Row \($0 / game.size + 1), column \($0 % game.size + 1)" } ?? "Select an empty square")
                    .font(.headline)
                VStack(spacing: 6) {
                    ForEach(Array(stride(from: 0, to: game.symbols.count, by: 4)), id: \.self) { offset in
                        HStack(spacing: 6) {
                            ForEach(Array(game.symbols[offset..<min(offset+4, game.symbols.count)]), id: \.self) { value in
                                Button(String(value)) { commit(value) }
                                    .buttonStyle(.bordered)
                                    .accessibilityLabel("Enter \(value)")
                                    .disabled(practice.selected == nil || pending)
                            }
                        }
                    }
                }
                ViewThatFits(in: .horizontal) {
                    HStack { clear; undo }
                    VStack { clear; undo }
                }.buttonStyle(.bordered)
                Button("New puzzle") { request(game.difficulty) }
                    .buttonStyle(.bordered).disabled(pending)
            }
        }.frame(minWidth: 245)
    }

    private var clear: some View {
        Button("Clear") { commit(nil) }.disabled(practice.selected == nil || pending)
    }
    private var undo: some View {
        Button("Undo") { if practice.undo() { persist() } }
            .disabled(practice.session?.canUndo != true || pending)
    }
    private var check: some View {
        Button("Check", systemImage: "checkmark.circle", action: requestCheck).disabled(pending)
    }

    private func spoken(_ game: SquarePractice, _ i: Int) -> String {
        let value = game.entries[i].map(String.init) ?? "empty"
        return "Row \(i/game.size+1), column \(i%game.size+1), \(value)"
            + (game.givens[i] != nil ? ", given" : "")
    }

    private func commit(_ value: Int?) {
        if practice.enter(value) { persist() }
    }
    private func persist() {
        if let data = practice.snapshot { UserDefaults.standard.set(data, forKey: practice.saveKey) }
    }

    private func request(_ level: Difficulty) {
        guard !pending else { return }
        if practice.unreadableSave || practice.session?.hasProgress == true {
            requested = level
            confirmReplace = true
        } else { prepare(level) }
    }

    private func restoreOrOpen() async {
        guard !Task.isCancelled else { return }
        if !UserDefaults.standard.bool(forKey: practice.rulesSeenKey) { showRules = true }
        guard loading.beginOpen() else { return }
        guard let stored = UserDefaults.standard.object(forKey: practice.saveKey) else {
            prepare(.beginner)
            return
        }
        // A non-Data value is unreadable, never a missing save. Replay can be
        // costly for a particular seed, so it must not block native navigation.
        let bytes = stored as? Data ?? Data()
        let chosenFamily = family
        guard let ticket = loading.beginWork() else { return }
        let worker = Task.detached(priority: .userInitiated) {
            PortableSquarePractice(family: chosenFamily, saved: bytes)
        }
        let restored = await withTaskCancellationHandler {
            await worker.value
        } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { loading.cancel(ticket); return }
        guard loading.finish(ticket) else { return }
        practice = restored
    }

    private func prepare(_ level: Difficulty) {
        guard practice.supportedLevels.contains(level),
              let ticket = loading.beginWork() else { return }
        let chosenFamily = family
        let seed = UInt64.random(in: 0...UInt64.max)
        loadFailed = false
        generationTask = Task {
            let worker = Task.detached(priority: .userInitiated) {
                SquarePractice.generate(family: chosenFamily, difficulty: level, seed: seed)
            }
            let prepared = await withTaskCancellationHandler {
                await worker.value
            } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { loading.cancel(ticket); return }
            guard loading.finish(ticket) else { return }
            generationTask = nil
            if let prepared, practice.replace(with: prepared) {
                checkReport = nil
                persist()
            } else { loadFailed = true }
        }
    }
}
