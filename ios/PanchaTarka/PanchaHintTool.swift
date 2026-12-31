import SwiftUI

/// "Hint" beside a puzzle's tools. A free player chooses to watch a video
/// first; nothing plays unasked. Remove-ads buyers get the hint straight away.
struct PanchaHintTool: View {
    /// Both closures must read the board's current state, not a copy.
    let next: @MainActor () -> LocalDailyMove?
    let apply: @MainActor (LocalDailyMove) -> Void
    @ObservedObject private var store = RemoveAdsStore.shared
    @State private var offering = false
    @State private var message: String?
    @State private var watching: Task<Void, Never>?

    var body: some View {
        if PanchaAds.enabled {
            PanchaTool(title: watching == nil ? "Hint" : "Loading…", symbol: "lightbulb", action: ask)
                // Ownership must be known, or a buyer could be offered a video.
                .disabled(watching != nil || store.status == .unknown)
                .confirmationDialog("Watch a video for a hint?", isPresented: $offering, titleVisibility: .visible) {
                    Button("Watch video", action: watch)
                    Button("Not now", role: .cancel) {}
                } message: {
                    Text("The hint makes one correct move for you. You can undo it.")
                }
                .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("OK", role: .cancel) {}
                }
                .onDisappear { watching?.cancel() }
        }
    }

    private func ask() {
        // Never offer a video when there is no hint to give for it.
        guard next() != nil else {
            message = "No hint from here. Undo your last move and try again."
            return
        }
        if store.status == .owned { give() } else { offering = true }
    }

    private func watch() {
        watching = Task { @MainActor in
            await store.refresh()
            if store.status == .owned {
                watching = nil
                give()
                return
            }
            let earned = await PanchaAds.shared.watchRewarded()
            watching = nil
            switch earned {
            case true?: give()
            case false?: break
            case nil: message = "No video is available right now. Try again later."
            }
        }
    }

    private func give() {
        if let move = next() { apply(move) }
    }
}
