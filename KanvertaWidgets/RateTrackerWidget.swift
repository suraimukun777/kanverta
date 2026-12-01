import WidgetKit
import SwiftUI

// MARK: - Provider

struct RateTrackerProvider: TimelineProvider {
    func placeholder(in context: Context) -> RateTrackerEntry {
        RateTrackerEntry.sample
    }

    func getSnapshot(in context: Context, completion: @escaping (RateTrackerEntry) -> Void) {
        completion(entryFromService())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<RateTrackerEntry>) -> Void) {
        // Fetch the pair's rate first when it's over an hour old, so the
        // widget stays current even if the app isn't opened.
        Task {
            await WidgetRateRefresher.refreshIfStale()
            let nextUpdate = Date().addingTimeInterval(WidgetRateRefresher.maxAge)
            completion(Timeline(entries: [entryFromService()], policy: .after(nextUpdate)))
        }
    }

    private func entryFromService() -> RateTrackerEntry {
        // Real data only. With no rate yet the view shows dashes, and with
        // fewer than two recorded rates it draws no chart — it used to fall
        // back to the sample's fixed 152.35 and a made-up trend line.
        let data = WidgetDataService.loadRateTracker()
        return RateTrackerEntry(
            date: Date(),
            fromCurrency: data.fromCurrency,
            toCurrency: data.toCurrency,
            currentRate: data.currentRate,
            previousRate: data.previousRate,
            rateHistory: data.rateHistory
        )
    }
}

// MARK: - Entry

struct RateTrackerEntry: TimelineEntry {
    let date: Date
    let fromCurrency: String
    let toCurrency: String
    let currentRate: Double
    let previousRate: Double
    let rateHistory: [Double]

    var changePercent: Double {
        guard previousRate != 0 else { return 0 }
        return ((currentRate - previousRate) / previousRate) * 100
    }

    var isPositive: Bool { currentRate >= previousRate }

    /// Only for the widget gallery's placeholder, never for real content.
    static let sample = RateTrackerEntry(
        date: Date(),
        fromCurrency: "USD",
        toCurrency: "JPY",
        currentRate: 152.35,
        previousRate: 151.80,
        rateHistory: [150.2, 150.8, 151.1, 151.5, 151.2, 151.8, 152.0, 151.9, 152.3, 152.35]
    )
}

// MARK: - View

struct RateTrackerEntryView: View {
    let entry: RateTrackerEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(entry.fromCurrency) / \(entry.toCurrency)")
                        .font(.headline)
                    Text(entry.date, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text(entry.currentRate > 0 ? WidgetRateFormat.format(entry.currentRate) : "--")
                        .font(.system(.title2, design: .rounded, weight: .bold))

                    if entry.currentRate > 0, entry.previousRate > 0 {
                        HStack(spacing: 2) {
                            Image(systemName: entry.isPositive ? "arrow.up.right" : "arrow.down.right")
                                .font(.system(size: 10, weight: .bold))
                            Text(String(format: "%+.2f%%", entry.changePercent))
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .foregroundStyle(entry.isPositive ? .green : .red)
                    }
                }
            }

            // Mini chart
            if entry.rateHistory.count >= 2 {
                MiniChartView(data: entry.rateHistory, isPositive: entry.isPositive)
                    .frame(height: 60)
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(14)
    }
}

struct MiniChartView: View {
    let data: [Double]
    let isPositive: Bool

    var body: some View {
        GeometryReader { geo in
            let minVal = data.min() ?? 0
            let maxVal = data.max() ?? 1
            let range = maxVal - minVal
            let step = geo.size.width / CGFloat(max(data.count - 1, 1))

            ZStack {
                // Area fill
                Path { path in
                    guard data.count > 1 else { return }
                    path.move(to: CGPoint(x: 0, y: geo.size.height))
                    for (index, value) in data.enumerated() {
                        let x = CGFloat(index) * step
                        let y = range > 0 ? geo.size.height * (1 - CGFloat((value - minVal) / range)) : geo.size.height / 2
                        if index == 0 {
                            path.addLine(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                    path.addLine(to: CGPoint(x: CGFloat(data.count - 1) * step, y: geo.size.height))
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [
                            (isPositive ? Color.green : Color.red).opacity(0.3),
                            (isPositive ? Color.green : Color.red).opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                // Line
                Path { path in
                    guard data.count > 1 else { return }
                    for (index, value) in data.enumerated() {
                        let x = CGFloat(index) * step
                        let y = range > 0 ? geo.size.height * (1 - CGFloat((value - minVal) / range)) : geo.size.height / 2
                        if index == 0 {
                            path.move(to: CGPoint(x: x, y: y))
                        } else {
                            path.addLine(to: CGPoint(x: x, y: y))
                        }
                    }
                }
                .stroke(isPositive ? Color.green : Color.red, lineWidth: 1.5)
            }
        }
    }
}

// MARK: - Widget

struct RateTrackerWidget: Widget {
    let kind: String = "RateTrackerWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: RateTrackerProvider()) { entry in
            RateTrackerEntryView(entry: entry)
                .widgetURL(WidgetDeepLink.url(from: entry.fromCurrency, to: entry.toCurrency))
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Rate Tracker")
        .description("Track a currency pair with a mini chart.")
        .supportedFamilies([.systemMedium, .systemLarge])
    }
}
