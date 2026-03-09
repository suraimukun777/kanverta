import Foundation
import Network
import OSLog

@MainActor
@Observable
final class NetworkMonitor {

    enum ConnectionType: String {
        case wifi
        case cellular
        case unknown
    }

    private(set) var isConnected: Bool = true
    private(set) var connectionType: ConnectionType = .wifi

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.kanverta.networkMonitor", qos: .default)

    init() {
        startMonitoring()
    }

    deinit {
        monitor.cancel()
    }

    private func startMonitoring() {
        monitor.pathUpdateHandler = { [weak self] path in
            guard let self else { return }
            let connected = path.status == .satisfied
            let type: ConnectionType = if path.usesInterfaceType(.wifi) {
                .wifi
            } else if path.usesInterfaceType(.cellular) {
                .cellular
            } else {
                .unknown
            }

            Task { @MainActor in
                self.isConnected = connected
                self.connectionType = type
                Logger.network.debug("Network status: \(connected ? "connected" : "disconnected") (\(type.rawValue))")
            }
        }
        monitor.start(queue: queue)
    }
}
