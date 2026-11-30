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

    /// Smallest text size used on this screen, or nil to follow the user.
    var minimumTypeSize: DynamicTypeSize? { isRegularWidth ? .xxLarge : nil }

    /// The user's text size, raised to `minimumTypeSize` if it is smaller.
    func typeSize(for userSize: DynamicTypeSize) -> DynamicTypeSize {
        guard let minimumTypeSize else { return userSize }
        return max(userSize, minimumTypeSize)
    }

    /// Font of the toolbar icons (history, favorite, chart, camera, settings).
    var toolbarIconFont: Font { isRegularWidth ? .title2 : .body }
}
