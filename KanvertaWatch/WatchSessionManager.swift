import WatchConnectivity

// MARK: - WatchSessionManager

/// Manages WatchConnectivity communication between the Watch app and the iPhone app.
/// Receives currency pair updates from the iPhone and publishes them for use in Watch views.
@MainActor
final class WatchSessionManager: NSObject, ObservableObject {
    static let shared = WatchSessionManager()

    @Published var fromCurrency: String = "USD"
    @Published var toCurrency: String = "JPY"

    private let session: WCSession

    private override init() {
        session = WCSession.default
        super.init()
    }

    /// Activates the WCSession. Call once on app launch.
    func activate() {
        guard WCSession.isSupported() else { return }
        session.delegate = self
        session.activate()
    }

    /// Sends the current currency pair to the paired iPhone.
    func sendCurrencyUpdate(from: String, to: String) {
        guard session.isReachable else { return }
        let message: [String: Any] = ["fromCurrency": from, "toCurrency": to]
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }
}

// MARK: - WCSessionDelegate

extension WatchSessionManager: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        // Activation completed
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any]
    ) {
        Task { @MainActor in
            if let from = message["fromCurrency"] as? String {
                self.fromCurrency = from
            }
            if let to = message["toCurrency"] as? String {
                self.toCurrency = to
            }
        }
    }
}
