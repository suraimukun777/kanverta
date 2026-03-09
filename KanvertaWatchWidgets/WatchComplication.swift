import WidgetKit
import SwiftUI

// MARK: - Complication Data

struct WatchRateEntry: TimelineEntry {
    let date: Date
    let fromCurrency: String
    let toCurrency: String
    let rate: Double
    let previousRate: Double
    let isPlaceholder: Bool

    static let placeholder = WatchRateEntry(
        date: Date(),
        fromCurrency: "USD",
        toCurrency: "JPY",
        rate: 149.50,
        previousRate: 149.20,
        isPlaceholder: true
    )

    var rateChangeDirection: RateDirection {
        if rate > previousRate { return .up }
        if rate < previousRate { return .down }
        return .unchanged
    }

    enum RateDirection {
        case up, down, unchanged

        var arrowSymbol: String {
            switch self {
            case .up: return "arrow.up.right"
            case .down: return "arrow.down.right"
            case .unchanged: return "arrow.right"
            }
        }

        var color: Color {
            switch self {
            case .up: return .green
            case .down: return .red
            case .unchanged: return .secondary
            }
        }
    }
}

// MARK: - Timeline Provider

struct WatchRateProvider: TimelineProvider {
    func placeholder(in context: Context) -> WatchRateEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (WatchRateEntry) -> Void) {
        completion(loadEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<WatchRateEntry>) -> Void) {
        let entry = loadEntry()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func loadEntry() -> WatchRateEntry {
        guard let defaults = UserDefaults(suiteName: SharedConstants.appGroupID) else {
            return .placeholder
        }

        let from = defaults.string(forKey: SharedConstants.WidgetKey.fromCurrency) ?? "USD"
        let to = defaults.string(forKey: SharedConstants.WidgetKey.toCurrency) ?? "JPY"
        let rate = defaults.double(forKey: SharedConstants.WidgetKey.currentRate)
        let previousRate = defaults.double(forKey: SharedConstants.WidgetKey.previousRate)

        guard rate > 0 else { return .placeholder }

        return WatchRateEntry(
            date: Date(),
            fromCurrency: from,
            toCurrency: to,
            rate: rate,
            previousRate: previousRate > 0 ? previousRate : rate,
            isPlaceholder: false
        )
    }
}

// MARK: - Circular Complication

struct CircularComplicationView: View {
    let entry: WatchRateEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text(formattedRate)
                    .font(.system(.body, design: .rounded, weight: .bold))
                    .minimumScaleFactor(0.5)
                Text(entry.fromCurrency)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var formattedRate: String {
        if entry.rate >= 100 {
            return String(format: "%.0f", entry.rate)
        }
        return String(format: "%.2f", entry.rate)
    }
}

// MARK: - Rectangular Complication

struct RectangularComplicationView: View {
    let entry: WatchRateEntry

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(entry.fromCurrency)/\(entry.toCurrency)")
                    .font(.system(.headline, design: .rounded))
                Text(formattedRate)
                    .font(.system(.body, design: .rounded, weight: .semibold))
            }

            Spacer()

            Image(systemName: entry.rateChangeDirection.arrowSymbol)
                .font(.title3)
                .foregroundStyle(entry.rateChangeDirection.color)
        }
    }

    private var formattedRate: String {
        if entry.rate >= 100 {
            return String(format: "%.2f", entry.rate)
        }
        return String(format: "%.4f", entry.rate)
    }
}

// MARK: - Inline Complication

struct InlineComplicationView: View {
    let entry: WatchRateEntry

    var body: some View {
        Text("\(entry.fromCurrency)/\(entry.toCurrency): \(formattedRate)")
    }

    private var formattedRate: String {
        if entry.rate >= 100 {
            return String(format: "%.1f", entry.rate)
        }
        return String(format: "%.3f", entry.rate)
    }
}

// MARK: - Corner Complication

struct CornerComplicationView: View {
    let entry: WatchRateEntry

    var body: some View {
        Text(formattedRate)
            .font(.system(.body, design: .rounded, weight: .bold))
            .widgetLabel {
                Text("\(entry.fromCurrency)/\(entry.toCurrency)")
            }
    }

    private var formattedRate: String {
        if entry.rate >= 100 {
            return String(format: "%.0f", entry.rate)
        }
        return String(format: "%.2f", entry.rate)
    }
}

// MARK: - Entry View (Family Switch)

struct WatchComplicationEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: WatchRateEntry

    var body: some View {
        switch family {
        case .accessoryCircular:
            CircularComplicationView(entry: entry)
        case .accessoryRectangular:
            RectangularComplicationView(entry: entry)
        case .accessoryInline:
            InlineComplicationView(entry: entry)
        case .accessoryCorner:
            CornerComplicationView(entry: entry)
        default:
            CircularComplicationView(entry: entry)
        }
    }
}

// MARK: - Widget Configuration

struct WatchRateComplication: Widget {
    let kind = "WatchRateComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: WatchRateProvider()) { entry in
            WatchComplicationEntryView(entry: entry)
        }
        .configurationDisplayName("Exchange Rate")
        .description("Shows the current exchange rate on your watch face.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline,
            .accessoryCorner
        ])
    }
}

// MARK: - Widget Bundle

@main
struct KanvertaWatchWidgetsBundle: WidgetBundle {
    var body: some Widget {
        WatchRateComplication()
    }
}

// MARK: - Previews

#Preview("Circular", as: .accessoryCircular) {
    WatchRateComplication()
} timeline: {
    WatchRateEntry.placeholder
}

#Preview("Rectangular", as: .accessoryRectangular) {
    WatchRateComplication()
} timeline: {
    WatchRateEntry.placeholder
}

#Preview("Inline", as: .accessoryInline) {
    WatchRateComplication()
} timeline: {
    WatchRateEntry.placeholder
}

#Preview("Corner", as: .accessoryCorner) {
    WatchRateComplication()
} timeline: {
    WatchRateEntry.placeholder
}
