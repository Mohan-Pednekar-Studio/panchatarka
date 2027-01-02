import SwiftUI
import StoreKit

/// The one purchase in the app: a non-consumable that removes the videos and makes hints free.
/// StoreKit's entitlements are the only record; nothing is kept locally.
@MainActor final class RemoveAdsStore: ObservableObject {
    static let shared = RemoveAdsStore()
    static let productID = "com.mohanpednekar.panchatarka.removeads"

    enum Status { case unknown, notOwned, owned }

    @Published private(set) var status = Status.unknown
    @Published private(set) var product: Product?
    @Published private(set) var busy = false
    @Published private(set) var loadingProduct = false
    @Published var note: String?
    private var updates: Task<Void, Never>?

    private init() {
        updates = Task { [weak self] in
            for await result in StoreKit.Transaction.updates {
                if case .verified(let transaction) = result { await transaction.finish() }
                await self?.refresh()
            }
        }
        Task { [weak self] in await self?.refresh() }
    }

    func refresh() async {
        var owned = false
        for await result in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == Self.productID,
               transaction.revocationDate == nil {
                owned = true
            }
        }
        status = owned ? .owned : .notOwned
    }

    func loadProduct() async {
        guard product == nil, !loadingProduct else { return }
        loadingProduct = true
        defer { loadingProduct = false }
        product = try? await Product.products(for: [Self.productID]).first
    }

    func buy() async {
        guard let product, !busy else { return }
        busy = true; note = nil
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refresh()
            case .success(.unverified):
                note = "The purchase could not be verified."
            case .pending:
                note = "Waiting for approval. Videos go once it is approved."
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            note = "The purchase did not go through. Try again."
        }
    }

    func restore() async {
        guard !busy else { return }
        busy = true; note = nil
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            if status != .owned { note = "No earlier purchase was found." }
        } catch {
            note = "Could not restore. Try again."
        }
    }
}

/// Quiet entry at the foot of a home tab; gone once ads are removed.
struct PanchaRemoveAdsRow: View {
    @ObservedObject private var store = RemoveAdsStore.shared
    @State private var shown = false

    var body: some View {
        if PanchaAds.enabled && store.status == .notOwned {
            Button("Remove ads") { shown = true }
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .sheet(isPresented: $shown) { PanchaRemoveAdsSheet() }
        }
    }
}

private struct PanchaRemoveAdsSheet: View {
    @ObservedObject private var store = RemoveAdsStore.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            PracticePage {
                VStack(spacing: PanchaDesign.sectionSpacing) {
                    Text("One purchase removes ads from PanchaTarka: hints are free and unlimited. Every puzzle stays free.")
                        .multilineTextAlignment(.center)
                    if store.status == .owned {
                        Label("Ads are removed", systemImage: "checkmark.seal.fill").font(.headline)
                    } else if let product = store.product {
                        Button("Remove ads for \(product.displayPrice)") { Task { await store.buy() } }
                            .buttonStyle(.borderedProminent).controlSize(.large)
                            .disabled(store.busy)
                    } else if store.loadingProduct {
                        ProgressView("Loading the price…")
                    } else {
                        Text("The purchase isn’t available right now.").font(.subheadline)
                        Button("Try again") { Task { await store.loadProduct() } }.frame(minHeight: 44)
                    }
                    Button("Restore purchase") { Task { await store.restore() } }
                        .frame(minHeight: 44)
                        .disabled(store.busy)
                    if let note = store.note {
                        Text(note).font(.subheadline).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Remove ads")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .panchaNavigationTheme()
        .presentationDetents([.medium, .large])
        .task { store.note = nil; await store.loadProduct() }
    }
}
