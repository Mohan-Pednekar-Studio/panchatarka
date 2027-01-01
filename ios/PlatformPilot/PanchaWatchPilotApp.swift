import SwiftUI
import PuzzleMechanics

/// A wrist-first 3×3 Bhadra Ganita practice. It does not claim parity with
/// the phone, send progress to it or modify any existing player records.
@main
struct PanchaWatchPilotApp: App {
    var body: some Scene { WindowGroup { WatchSquareView() } }
}

private struct WatchSquareView: View {
    @State private var practice = PortableSquarePractice(family: .magic, saved: nil, scope: .watch)
    @State private var number: Double = 1
    @State private var loading = PortablePracticeLoading()
    @State private var generationTask: Task<Void, Never>?
    @State private var failure = false
    @State private var checking = false
    @State private var confirmReplace = false
    @State private var confirmRestart = false
    @State private var showRules = false
    private var pending: Bool { loading.pending }

    var body: some View {
        ScrollView {
            VStack(spacing: 9) {
                Image("BrandWordmarkRoman")
                    .resizable().scaledToFit().frame(maxWidth: 112)
                    .accessibilityLabel("PanchaTarka")
                Text(practice.catalogEntry.name).font(.caption.bold()).accessibilityAddTraits(.isHeader)
                HStack(spacing: 4) {
                    Button("How to play") { showRules = true }
                    Button("Restart") { confirmRestart = true }
                        .disabled(practice.session == nil || pending)
                }.font(.caption2).buttonStyle(.bordered)
                if pending { ProgressView() }
                if practice.unreadableSave {
                    Text("Saved puzzle could not open.").font(.caption2)
                }
                if failure {
                    Text("Puzzle unavailable. Try again.").font(.caption2)
                }
                if let game = practice.session {
                    Text("Sum = \(game.magicTotal)").font(.caption.bold())
                    VStack(spacing: 3) {
                        ForEach(0..<3, id: \.self) { row in
                            HStack(spacing: 3) {
                                ForEach(0..<3, id: \.self) { col in
                                    let i = row*3+col
                                    let value = game.entries[i].map(String.init) ?? "–"
                                    let conflict = checking && game.conflicts.contains(i)
                                    if game.givens[i] != nil || game.solved {
                                        Text(value).font(.body.bold())
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .background(.secondary.opacity(0.20), in: RoundedRectangle(cornerRadius: 6))
                                            .accessibilityLabel(spoken(game, i))
                                    } else {
                                        Button {
                                            _ = practice.select(i)
                                        } label: {
                                            VStack(spacing: 0) {
                                                Text(value)
                                                if conflict { Image(systemName: "exclamationmark.circle").font(.caption2) }
                                            }
                                            .frame(maxWidth: .infinity, minHeight: 44)
                                            .overlay(RoundedRectangle(cornerRadius: 6)
                                                .strokeBorder(practice.selected == i ? Color.orange : Color.clear, lineWidth: 2))
                                        }
                                        .buttonStyle(.plain)
                                        .background(.secondary.opacity(0.13), in: RoundedRectangle(cornerRadius: 6))
                                        .accessibilityLabel(spoken(game, i) + (conflict ? ", conflicts" : ""))
                                        .accessibilityAddTraits(practice.selected == i ? [.isSelected] : [])
                                        .disabled(pending)
                                    }
                                }
                            }
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Magic square")
                    if game.solved {
                        Label("Solved!", systemImage: "checkmark.seal.fill").font(.headline)
                        Button("Next puzzle") { prepare() }.disabled(pending)
                    } else {
                        HStack {
                            Button { number = max(1, number-1) } label: { Image(systemName: "minus") }
                                .accessibilityLabel("Previous number").disabled(number <= 1 || pending)
                            Text(String(Int(number))).font(.title3.monospacedDigit())
                                .accessibilityLabel("Number \(Int(number))")
                                .focusable()
                                .digitalCrownRotation($number, from: 1, through: 9, by: 1,
                                                      sensitivity: .medium, isContinuous: false,
                                                      isHapticFeedbackEnabled: true)
                            Button { number = min(9, number+1) } label: { Image(systemName: "plus") }
                                .accessibilityLabel("Next number").disabled(number >= 9 || pending)
                        }.buttonStyle(.bordered)
                        Button("Enter \(Int(number))") { commit(Int(number)) }
                            .buttonStyle(.borderedProminent)
                            .disabled(practice.selected == nil || pending)
                        HStack {
                            Button { commit(nil) } label: { Image(systemName: "eraser") }
                                .accessibilityLabel("Clear square")
                                .disabled(practice.selected == nil || pending)
                            Button { if practice.undo() { persist() } } label: { Image(systemName: "arrow.uturn.backward") }
                                .accessibilityLabel("Undo")
                                .disabled(!game.canUndo || pending)
                            Button { checking.toggle() } label: { Image(systemName: checking ? "checkmark.circle.fill" : "checkmark.circle") }
                                .accessibilityLabel(checking ? "Hide checks" : "Check")
                                .disabled(pending)
                        }.buttonStyle(.bordered)
                        Button("New puzzle") { request() }.disabled(pending)
                    }
                } else if !pending {
                    Button("Start puzzle") { request() }.buttonStyle(.borderedProminent)
                }
            }
        }
        .tint(.orange)
        .task { await restoreOrOpen() }
        .onDisappear {
            generationTask?.cancel()
            generationTask = nil
            loading.abandonPending()
        }
        .sheet(isPresented: $showRules) { rulesSheet }
        .alert("Restart this puzzle?", isPresented: $confirmRestart) {
            Button("Restart", role: .destructive) { restart() }
            Button("Keep playing", role: .cancel) {}
        } message: { Text("Clear your entries and undo history. The same puzzle and given numbers will remain.") }
        .alert("Replace puzzle?", isPresented: $confirmReplace) {
            Button("Start new", role: .destructive) { prepare() }
            Button("Keep puzzle", role: .cancel) {}
        } message: { Text("Saved inputs stay until the replacement is ready.") }
    }


    private var rulesSheet: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 9) {
                Text("How to play").font(.headline).accessibilityAddTraits(.isHeader)
                Text(practice.catalogEntry.name).font(.caption.bold())
                ForEach(practice.rules, id: \.self) { Text($0).font(.caption) }
                Button("Done") { showRules = false }.buttonStyle(.borderedProminent)
            }.padding(8)
        }
        .onAppear { UserDefaults.standard.set(true, forKey: practice.rulesSeenKey) }
    }

    private func restart() {
        guard !pending, practice.restart() else { return }
        number = 1
        checking = false
        persist()
    }

    private func spoken(_ game: SquarePractice, _ i: Int) -> String {
        "Row \(i/3+1), column \(i%3+1), \(game.entries[i].map(String.init) ?? "empty")"
        + (game.givens[i] != nil ? ", given" : "")
    }
    private func request() {
        guard !pending else { return }
        if practice.unreadableSave || practice.session?.hasProgress == true {
            confirmReplace = true
        } else { prepare() }
    }
    private func commit(_ value: Int?) { if practice.enter(value) { persist() } }
    private func persist() {
        if let data = practice.snapshot { UserDefaults.standard.set(data, forKey: practice.saveKey) }
    }
    private func restoreOrOpen() async {
        guard !Task.isCancelled else { return }
        if !UserDefaults.standard.bool(forKey: practice.rulesSeenKey) { showRules = true }
        guard loading.beginOpen() else { return }
        guard let stored = UserDefaults.standard.object(forKey: practice.saveKey) else { prepare(); return }
        let bytes = stored as? Data ?? Data()
        guard let ticket = loading.beginWork() else { return }
        let worker = Task.detached(priority: .userInitiated) {
            PortableSquarePractice(family: .magic, saved: bytes, scope: .watch)
        }
        let restored = await withTaskCancellationHandler {
            await worker.value
        } onCancel: { worker.cancel() }
        guard !Task.isCancelled else { loading.cancel(ticket); return }
        guard loading.finish(ticket) else { return }
        practice = restored
    }
    private func prepare() {
        guard let ticket = loading.beginWork() else { return }
        let seed = UInt64.random(in: 0...UInt64.max)
        failure = false
        generationTask = Task {
            let worker = Task.detached(priority: .userInitiated) {
                SquarePractice.generate(family: .magic, difficulty: .beginner, seed: seed)
            }
            let prepared = await withTaskCancellationHandler {
                await worker.value
            } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { loading.cancel(ticket); return }
            guard loading.finish(ticket) else { return }
            generationTask = nil
            if let prepared, practice.replace(with: prepared) {
                number = 1
                checking = false
                persist()
            } else { failure = true }
        }
    }
}
