import SwiftUI

/// Sizing of the conversion screen for the current width.
///
/// On an iPad at full or wide split width (`.regular` horizontal size class)
/// the screen otherwise stretched edge to edge: small text, a wide flat keypad
/// and a large empty band. There it is centered in an iPhone-like column and
/// everything — text, amounts, keys, toolbar icons — is drawn larger. Compact
/// width (every iPhone, and narrow iPad split view) keeps the iPhone layout.
struct ConvertLayout: Equatable {
    let isRegularWidth: Bool

    /// Overall enlargement for sizes that don't follow Dynamic Type.
    var scale: CGFloat { isRegularWidth ? 1.5 : 1 }

    /// Width of the centered column, or nil to use the full width.
    var maxContentWidth: CGFloat? { isRegularWidth ? 640 : nil }

    /// Font size of the input and result amounts.
    var amountFontSize: CGFloat { 56 * scale }

    /// Amount font for a card stack density. An iPhone SE with the tab bar
    /// (and ads) is about 50pt short of fitting everything; smaller amounts
    /// there keep every row visible instead of hiding one.
    func amountFontSize(for density: CardStackDensity) -> CGFloat {
        density == .tight ? 44 * scale : amountFontSize
    }

    /// Smallest text size used on this screen, or nil to follow the user.
    var minimumTypeSize: DynamicTypeSize? { isRegularWidth ? .xxLarge : nil }

    /// The user's text size, raised to `minimumTypeSize` if it is smaller.
    func typeSize(for userSize: DynamicTypeSize) -> DynamicTypeSize {
        guard let minimumTypeSize else { return userSize }
        return max(userSize, minimumTypeSize)
    }

    /// Font of the toolbar icons (history, favorite, chart, camera, settings).
    var toolbarIconFont: Font { isRegularWidth ? .title2 : .body }

    // MARK: - Symbols

    /// The conversion icon (tab bar, help). Its name is from SF Symbols 6
    /// (iOS 18); on iOS 17 it doesn't exist and the tab would show no icon.
    static func convertSymbolName(
        isAvailable: (String) -> Bool = { UIImage(systemName: $0) != nil }
    ) -> String {
        let preferred = "coloncurrencysign.arrow.trianglehead.counterclockwise.rotate.90"
        return isAvailable(preferred) ? preferred : "dollarsign.arrow.circlepath"
    }

    // MARK: - Card stack (from card, swap button, to card)

    /// How tightly the cards and swap button are stacked, from the height the
    /// screen has (already net of the ad banner).
    enum CardStackDensity: Equatable {
        /// iPhone SE with ads (~553pt). Every point counts: the swap button
        /// straddles the cards and the cards just meet. Any more and the rate
        /// line slides under the keypad.
        case tight
        /// 6.1" iPhones with ads (~658pt). The swap button straddles the
        /// cards, which keep a gap. (They used to touch here, -4pt, and beta
        /// feedback on build 31 found it cramped.)
        case compact
        /// Everything else: the swap button has its own row.
        case regular
    }

    static func cardStackDensity(availableHeight: CGFloat) -> CardStackDensity {
        if availableHeight < 600 { return .tight }
        if availableHeight < 700 { return .compact }
        return .regular
    }

    /// Spacing of the VStack holding the cards, the swap button and the rows below.
    static func cardSpacing(_ density: CardStackDensity) -> CGFloat {
        density == .tight ? 2 : 10
    }

    /// Vertical padding on the swap button. Negative where the button
    /// straddles the two cards instead of taking its own row.
    static func swapButtonPadding(_ density: CardStackDensity) -> CGFloat {
        switch density {
        case .tight: -24
        case .compact: -27
        case .regular: 0
        }
    }

    /// Vertical padding inside the from and to cards. The SE with the tab bar
    /// and ads needs these few points for the "updated" line to clear the keypad.
    static func cardVerticalPadding(_ density: CardStackDensity) -> CGFloat {
        density == .tight ? 6 : 12
    }

    /// Gap left between the from and to cards.
    static func cardGap(_ density: CardStackDensity) -> CGFloat {
        2 * cardSpacing(density)
            + AppConstants.Layout.swapButtonSize
            + 2 * swapButtonPadding(density)
    }
}
