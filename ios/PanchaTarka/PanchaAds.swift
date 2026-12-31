import SwiftUI
import GoogleMobileAds

/// AdMob banner on the home tabs and a paced interstitial between puzzles.
/// Ads are non-personalised, so no tracking prompt is needed. Nothing starts
/// until StoreKit has confirmed that ads were not bought off.
@MainActor final class PanchaAds: NSObject, FullScreenContentDelegate {
    static let shared = PanchaAds()

    /// The dedicated public build stays free of ads and purchases until the
    /// release profile says otherwise.
#if PANCHATARKA_PUBLIC
    static let enabled = false
#else
    static let enabled = true
#endif

    private var pacing = AdPacing()
    private var interstitial: InterstitialAd?
    private var afterAd: (() -> Void)?
    private var started = false
    private var loading = false

    static func unit(_ key: String) -> String? {
        Bundle.main.object(forInfoDictionaryKey: key) as? String
    }

    static func presenter() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.first { $0.activationState == .foregroundActive }?.keyWindow?.rootViewController
        while let next = top?.presentedViewController { top = next }
        return top
    }

    private var allowed: Bool { Self.enabled && RemoveAdsStore.shared.status == .notOwned }

    func start() {
        guard allowed else { return }
        if !started {
            started = true
            let configuration = MobileAds.shared.requestConfiguration
            configuration.publisherPrivacyPersonalizationState = .disabled
            configuration.maxAdContentRating = GADMaxAdContentRating.general
            MobileAds.shared.start(completionHandler: nil)
        }
        preload()
    }

    func puzzleSolved() {
        pacing.recordSolve()
        start()
    }

    /// Runs `next` straight away, or after an ad when one is due and ready.
    func continueAfterSolve(then next: @escaping () -> Void) {
        guard afterAd == nil else { return }
        guard allowed, pacing.isDue(now: Date()), let ad = interstitial,
              let presenter = Self.presenter() else {
            start()
            next()
            return
        }
        interstitial = nil
        afterAd = next
        pacing.shown(now: Date())
        ad.present(from: presenter)
    }

    private func preload() {
        guard interstitial == nil, !loading, let unit = Self.unit("PanchaTarkaInterstitialAdUnit") else { return }
        loading = true
        Task { @MainActor in
            let ad = try? await InterstitialAd.load(with: unit, request: Request())
            loading = false
            ad?.fullScreenContentDelegate = self
            interstitial = ad
        }
    }

    private func finish() {
        let next = afterAd
        afterAd = nil
        next?()
        start()
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { finish() }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) { finish() }
}

private struct PanchaBannerView: UIViewRepresentable {
    let width: CGFloat

    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: currentOrientationAnchoredAdaptiveBanner(width: width))
        banner.adUnitID = PanchaAds.unit("PanchaTarkaBannerAdUnit")
        banner.rootViewController = PanchaAds.presenter()
        banner.load(Request())
        return banner
    }

    func updateUIView(_ banner: BannerView, context: Context) {}
}

/// Sits under a home tab's scrolling content, never on a puzzle screen.
private struct PanchaAdBanner: ViewModifier {
    @ObservedObject private var store = RemoveAdsStore.shared
    @Environment(\.colorScheme) private var scheme
    @State private var width: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if PanchaAds.enabled && store.status == .notOwned {
                    let palette = PanchaPalette(scheme)
                    VStack(spacing: 0) {
                        Divider()
                        Group {
                            if width > 0 {
                                PanchaBannerView(width: width).id(width)
                                    .frame(width: width,
                                           height: currentOrientationAnchoredAdaptiveBanner(width: width).size.height)
                            }
                        }
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity)
                    }
                    .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
                    .background(palette.surface)
                    .onAppear { PanchaAds.shared.start() }
                }
            }
            .task { await store.refresh() }
    }
}

extension View {
    func panchaAdBanner() -> some View { modifier(PanchaAdBanner()) }
}
