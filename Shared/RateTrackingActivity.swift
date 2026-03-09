import ActivityKit
import Foundation

struct RateTrackingAttributes: ActivityAttributes {
    let fromCurrency: String
    let toCurrency: String

    struct ContentState: Codable, Hashable {
        let currentRate: Double
        let previousRate: Double
        let lastUpdated: Date

        var changePercent: Double {
            guard previousRate != 0 else { return 0 }
            return ((currentRate - previousRate) / previousRate) * 100
        }

        var isPositive: Bool { currentRate >= previousRate }

        var trendIcon: String {
            isPositive ? "arrow.up.right" : "arrow.down.right"
        }

        var formattedRate: String {
            if currentRate >= 1 {
                return String(format: "%.2f", currentRate)
            } else if currentRate >= 0.01 {
                return String(format: "%.4f", currentRate)
            } else {
                return String(format: "%.6f", currentRate)
            }
        }

        var formattedChange: String {
            String(format: "%+.2f%%", changePercent)
        }
    }
}
