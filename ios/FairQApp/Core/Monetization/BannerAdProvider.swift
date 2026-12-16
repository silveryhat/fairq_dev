import SwiftUI

public enum BannerAdLoadState: Equatable, Sendable {
    case hidden
    case loading
    case loaded
    case failed
}

/// Abstracts AdMob / banner ad SDKs behind a clean boundary so builds and tests succeed
/// before/after integrating the Google Mobile Ads SDK, and collapses with zero gap when unavailable.
@MainActor
public protocol BannerAdProvider: AnyObject {
    var loadState: BannerAdLoadState { get }
    func makeBannerView(adUnitID: String) -> AnyView?
}

@MainActor
public final class NoOpBannerAdProvider: BannerAdProvider {
    public let loadState: BannerAdLoadState = .hidden

    public init() {}

    public func makeBannerView(adUnitID: String) -> AnyView? {
        nil
    }
}

/// Renders a non-blocking banner slot only when `isAllowed` is true and the provider returns a loaded view;
/// otherwise collapses to zero height per the FairQ Ad Policy.
public struct BannerAdSlotView: View {
    private let provider: any BannerAdProvider
    private let adUnitID: String
    private let isAllowed: Bool

    public init(provider: any BannerAdProvider, adUnitID: String, isAllowed: Bool) {
        self.provider = provider
        self.adUnitID = adUnitID
        self.isAllowed = isAllowed
    }

    public var body: some View {
        if isAllowed, let adView = provider.makeBannerView(adUnitID: adUnitID) {
            adView
        } else {
            EmptyView()
        }
    }
}
