import Foundation

@MainActor
@Observable
final class AdManager {
    static let shared = AdManager()

    #if DEBUG
    /// Debug builds hide ads, except when launched with `-debugShowAds`
    /// (used to check the layout with the banner on a simulator).
    static let debugShowsAds = ProcessInfo.processInfo.arguments.contains("-debugShowAds")
    var isAdFree: Bool = !AdManager.debugShowsAds
    #else
    var isAdFree: Bool = false
    #endif

    private init() {}

    func refreshStatus(isUnlocked: Bool) {
        #if DEBUG
        isAdFree = !Self.debugShowsAds
        #else
        isAdFree = isUnlocked
        #endif
    }
}
