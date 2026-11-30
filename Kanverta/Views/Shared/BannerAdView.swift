import SwiftUI
import GoogleMobileAds

struct BannerAdView: UIViewRepresentable {
    @Binding var adLoaded: Bool

    init(adLoaded: Binding<Bool> = .constant(true)) {
        self._adLoaded = adLoaded
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(adLoaded: $adLoaded)
    }

    func makeUIView(context: Context) -> GADBannerView {
        let banner = GADBannerView()
        banner.adUnitID = AppConstants.Ads.bannerAdUnitID
        // Same adaptive size that sizeThatFits reports, so the ad Google serves
        // (taller on iPad) matches the space the layout gives it.
        banner.adSize = GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(UIScreen.main.bounds.width)
        banner.rootViewController = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first { $0.isKeyWindow }?
            .rootViewController
        banner.delegate = context.coordinator
        banner.load(Self.nonPersonalizedRequest())
        return banner
    }

    func updateUIView(_ uiView: GADBannerView, context: Context) {}

    /// Kanverta doesn't track: it never asks for App Tracking Transparency
    /// permission, and asks AdMob for non-personalized ads (`npa=1`) only.
    static func nonPersonalizedRequest() -> GADRequest {
        let request = GADRequest()
        let extras = GADExtras()
        extras.additionalParameters = ["npa": "1"]
        request.register(extras)
        return request
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: GADBannerView,
        context: Context
    ) -> CGSize? {
        guard adLoaded else {
            return CGSize(width: proposal.width ?? UIScreen.main.bounds.width, height: 0)
        }
        let width = proposal.width ?? UIScreen.main.bounds.width
        return CGSize(
            width: width,
            height: GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(width).size.height
        )
    }

    // MARK: - Coordinator

    class Coordinator: NSObject, GADBannerViewDelegate {
        @Binding var adLoaded: Bool

        init(adLoaded: Binding<Bool>) {
            self._adLoaded = adLoaded
        }

        func bannerViewDidReceiveAd(_ bannerView: GADBannerView) {
            withAnimation { adLoaded = true }
        }

        func bannerView(_ bannerView: GADBannerView, didFailToReceiveAdWithError error: Error) {
            withAnimation { adLoaded = false }
        }
    }
}
