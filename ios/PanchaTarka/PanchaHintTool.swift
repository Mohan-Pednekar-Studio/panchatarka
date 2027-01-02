import SwiftUI

/// One balance shared by every puzzle.
@MainActor final class HintWallet: ObservableObject {
    static let shared = HintWallet()
    private static let key = "panchatarka.hints.bank.v1"

    @Published private(set) var bank: HintBank

    private init() {
        let saved = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(HintBank.self, from: $0) }
        bank = (saved ?? HintBank(since: Date())).settled(at: Date())
        save()
    }

    func settle() { store(bank.settled(at: Date())) }

    /// False, with nothing spent, when there are no Leaves.
    func spend() -> Bool {
        guard let next = bank.spending(at: Date()) else { settle(); return false }
        store(next)
        return true
    }

    func earnVideo() { store(bank.earningVideo(at: Date())) }

    func earn(_ leaves: Int) { store(bank.earning(leaves, at: Date())) }

    /// Buyers were never charged, so there is nothing to return to them.
    func refundHint() {
        guard RemoveAdsStore.shared.status != .owned else { return }
        store(bank.refunding(at: Date()))
    }

    private func store(_ next: HintBank) {
        guard next != bank else { return }
        bank = next
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(bank) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}

/// "Hint" in the native trailing toolbar. A hint spends a Leaf; only a player with
/// none is offered a video, and nothing plays unasked. Remove-ads buyers get
/// hints free.
struct PanchaHintTool: View {
    static var isAvailable: Bool { PanchaAds.enabled }

    /// Both closures must read the board's current state, not a copy.
    let next: @MainActor () -> LocalDailyMove?
    let apply: @MainActor (LocalDailyMove) -> Void
    @ObservedObject private var store = RemoveAdsStore.shared
    @ObservedObject private var wallet = HintWallet.shared
    @State private var offering = false
    @State private var message: String?
    @State private var watching: Task<Void, Never>?

    var body: some View {
        if PanchaAds.enabled {
            Button(action: ask) {
                Label(title, systemImage: "lightbulb")
                    .labelStyle(.titleAndIcon)
                    .font(.subheadline.weight(.medium))
                    .monospacedDigit()
            }
                // Ownership must be known, or a buyer could be charged.
                .disabled(watching != nil || store.status == .unknown)
                .accessibilityLabel(store.status == .owned ? "Hint" : "Hint, \(wallet.bank.stored) Leaves left")
                .confirmationDialog("Out of Leaves", isPresented: $offering, titleVisibility: .visible) {
                    Button("Watch video for \(HintBank.perVideo) Leaves", action: watch)
                    Button("Not now", role: .cancel) {}
                } message: {
                    Text("A hint uses \(HintBank.perHint) Leaf. One also grows back every hour, up to \(HintBank.capacity).")
                }
                .alert(message ?? "", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                    Button("OK", role: .cancel) {}
                }
                .onAppear { wallet.settle() }
                .onDisappear { watching?.cancel() }
        }
    }

    private var title: String {
        if watching != nil { return "Loading…" }
        return store.status == .owned ? "Hint" : "Hint · \(wallet.bank.stored)"
    }

    private func ask() {
        // Never charge, or offer a video, when there is no hint to give.
        guard next() != nil else {
            message = "No hint from here. Undo your last move and try again."
            return
        }
        if store.status == .owned || wallet.spend() { give() } else { offering = true }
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
            case true?:
                // The video's Leaves pay for the hint that was asked for.
                wallet.earnVideo()
                if next() != nil, wallet.spend() { give() }
            case false?: break
            case nil: message = "No video is available right now. Try again later."
            }
        }
    }

    private func give() {
        if let move = next() {
            PanchaFeel.play(.hint)
            apply(move)
        }
    }
}
