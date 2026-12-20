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

/// Dedicated "Sponsors" card wrapper for banner ad units (and future AdMob integration holder).
/// Collapses to zero height when `isAllowed` is false (e.g. paid tiers or offline).
public struct SponsorsAdCardView: View {
    private let title: String
    private let placeholderText: String
    private let provider: any BannerAdProvider
    private let adUnitID: String
    private let isAllowed: Bool
    private let compact: Bool

    public init(
        title: String,
        placeholderText: String,
        provider: any BannerAdProvider,
        adUnitID: String,
        isAllowed: Bool,
        compact: Bool = false
    ) {
        self.title = title
        self.placeholderText = placeholderText
        self.provider = provider
        self.adUnitID = adUnitID
        self.isAllowed = isAllowed
        self.compact = compact
    }

    public var body: some View {
        if isAllowed {
            VStack(alignment: .leading, spacing: compact ? 6 : 8) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(compact ? .caption.bold() : .subheadline.bold())
                        .foregroundColor(FairQTheme.espresso)
                    Text("AD")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(FairQTheme.espressoSecondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(FairQTheme.chromeSurface)
                        .cornerRadius(4)
                    Spacer()
                }

                if let adView = provider.makeBannerView(adUnitID: adUnitID) {
                    adView
                        .frame(maxWidth: .infinity)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "megaphone.fill")
                            .font(.caption)
                            .foregroundColor(FairQTheme.sageTeal)
                        Text(placeholderText)
                            .font(.caption.weight(.medium))
                            .foregroundColor(FairQTheme.espressoSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, minHeight: compact ? 38 : 50)
                    .background(FairQTheme.ivoryBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(FairQTheme.borderWarm, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    )
                }
            }
            .padding(.horizontal, compact ? 12 : 14)
            .padding(.vertical, compact ? 8 : 10)
            .background(FairQTheme.cardSurface)
            .clipShape(RoundedRectangle(cornerRadius: compact ? 12 : 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: compact ? 12 : 14, style: .continuous)
                    .stroke(FairQTheme.borderWarm, lineWidth: 1)
            )
        }
    }
}
