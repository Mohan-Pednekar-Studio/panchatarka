import UIKit
import GoogleMobileAds

/// One AdMob rewarded video, shown only when the player asks for a hint.
/// Ads are non-personalised, so no tracking prompt is needed, and the SDK
/// does not start before the first request.
@MainActor final class PanchaAds: NSObject, FullScreenContentDelegate {
    static let shared = PanchaAds()

    /// The dedicated public build stays free of ads and purchases until the
    /// release profile says otherwise.
#if PANCHATARKA_PUBLIC
    static let enabled = false
#else
    static let enabled = true
#endif

    private var started = false
    private var busy = false
    private var earned = false
    private var showing: RewardedAd?
    private var waiting: CheckedContinuation<Bool?, Never>?

    /// True if the reward was earned, false if the video was closed early or
    /// the player left, nil if there was no video to show.
    func watchRewarded() async -> Bool? {
        guard Self.enabled, !busy else { return false }
        busy = true
        defer { busy = false }
        start()
        guard let unit = Bundle.main.object(forInfoDictionaryKey: "PanchaTarkaRewardedAdUnit") as? String,
              let ad = try? await RewardedAd.load(with: unit, request: Request()) else {
            return Task.isCancelled ? false : nil
        }
        guard !Task.isCancelled else { return false }
        guard let presenter = Self.presenter() else { return nil }
        showing = ad
        earned = false
        ad.fullScreenContentDelegate = self
        return await withCheckedContinuation { continuation in
            waiting = continuation
            ad.present(from: presenter) { [weak self] in self?.earned = true }
        }
    }

    private func start() {
        guard !started else { return }
        started = true
        let configuration = MobileAds.shared.requestConfiguration
        configuration.publisherPrivacyPersonalizationState = .disabled
        configuration.maxAdContentRating = GADMaxAdContentRating.general
        MobileAds.shared.start(completionHandler: nil)
    }

    private static func presenter() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        var top = scenes.first { $0.activationState == .foregroundActive }?.keyWindow?.rootViewController
        while let next = top?.presentedViewController, !next.isBeingDismissed { top = next }
        return top
    }

    private func finish(_ result: Bool?) {
        waiting?.resume(returning: result)
        waiting = nil
        showing = nil
    }

    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { finish(earned) }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) { finish(nil) }
}
