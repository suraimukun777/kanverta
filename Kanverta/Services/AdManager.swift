import Foundation

@MainActor
@Observable
final class AdManager {
    static let shared = AdManager()

    #if DEBUG
    var isAdFree: Bool = true
    #else
    var isAdFree: Bool = false
    #endif

    private init() {}

    func refreshStatus(isUnlocked: Bool) {
        #if DEBUG
        isAdFree = true
        #else
        isAdFree = isUnlocked
        #endif
    }
}
