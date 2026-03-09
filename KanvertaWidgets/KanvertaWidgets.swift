import WidgetKit
import SwiftUI

// MARK: - Widget Constants

/// Kanverta brand color (#FF6B35) — shared across all widget views.
let kanvertaOrange = Color(red: 255/255, green: 107/255, blue: 53/255)

// MARK: - Widget Bundle

@main
struct KanvertaWidgetsBundle: WidgetBundle {
    var body: some Widget {
        QuickConvertWidget()
        FavoritesWidget()
        RateTrackerWidget()
        LockScreenWidget()
        RateTrackingLiveActivity()
    }
}
