import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Swap Currency Intent (iOS 17+)

struct SwapCurrencyIntent: AppIntent {
    static var title: LocalizedStringResource = "Swap Currencies"

    func perform() async throws -> some IntentResult {
        WidgetDataService.swapPair()
        return .result()
    }
}

// MARK: - Timeline Provider

struct QuickConvertProvider: TimelineProvider {
    /// Only for the widget gallery's placeholder, never for real content.
    private static let sampleEntry = QuickConvertEntry(
        date: Date(), fromValue: "100", fromUnit: "USD", toValue: "15,200", toUnit: "JPY", rate: "152.00"
    )

    func placeholder(in context: Context) -> QuickConvertEntry {
        Self.sampleEntry
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickConvertEntry) -> Void) {
        completion(entryFromService())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickConvertEntry>) -> Void) {
        // Fetch the pair's rate first when it's over an hour old, so the
        // widget stays current even if the app isn't opened.
        Task {
            await WidgetRateRefresher.refreshIfStale()
            let nextUpdate = Date().addingTimeInterval(WidgetRateRefresher.maxAge)
            completion(Timeline(entries: [entryFromService()], policy: .after(nextUpdate)))
        }
    }

    private func entryFromService() -> QuickConvertEntry {
        // No rate yet (nothing converted in the app) shows dashes for the
        // real pair, not the sample's fixed "152.00" that looked like a rate.
        let data = WidgetDataService.loadQuickConvert()
        let rate = data.rate > 0 ? WidgetRateFormat.format(data.rate) : "--"
        return QuickConvertEntry(
            date: Date(),
            fromValue: "1",
            fromUnit: data.fromCurrency,
            toValue: rate,
            toUnit: data.toCurrency,
            rate: rate
        )
    }
}

// MARK: - Entry

struct QuickConvertEntry: TimelineEntry {
    let date: Date
    let fromValue: String
    let fromUnit: String
    let toValue: String
    let toUnit: String
    let rate: String
}

// MARK: - Widget View

struct QuickConvertEntryView: View {
    let entry: QuickConvertEntry

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                Text(entry.fromUnit)
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Button(intent: SwapCurrencyIntent()) {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.caption2)
                        .foregroundStyle(kanvertaOrange)
                }
                .buttonStyle(.plain)
                Spacer()
                Text(entry.toUnit)
                    .font(.caption.bold())
                    .foregroundStyle(kanvertaOrange)
            }

            Divider()

            VStack(spacing: 2) {
                Text(entry.fromValue)
                    .font(.system(.title3, design: .rounded, weight: .medium))
                    .foregroundStyle(.primary)

                Image(systemName: "arrow.down")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Text(entry.toValue)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(kanvertaOrange)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text("Rate: \(entry.rate)")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
    }
}

// MARK: - Widget Definition

struct QuickConvertWidget: Widget {
    let kind: String = "QuickConvertWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickConvertProvider()) { entry in
            QuickConvertEntryView(entry: entry)
                .widgetURL(WidgetDeepLink.url(from: entry.fromUnit, to: entry.toUnit))
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Quick Convert")
        .description("See your latest conversion at a glance.")
        .supportedFamilies([.systemSmall])
    }
}
