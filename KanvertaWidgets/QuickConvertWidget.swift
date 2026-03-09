import WidgetKit
import SwiftUI
import AppIntents

// MARK: - Swap Currency Intent (iOS 17+)

struct SwapCurrencyIntent: AppIntent {
    static var title: LocalizedStringResource = "Swap Currencies"

    func perform() async throws -> some IntentResult {
        let defaults = UserDefaults(suiteName: SharedConstants.appGroupID)
        let from = defaults?.string(forKey: SharedConstants.WidgetKey.fromCurrency) ?? "USD"
        let to = defaults?.string(forKey: SharedConstants.WidgetKey.toCurrency) ?? "JPY"
        defaults?.set(to, forKey: SharedConstants.WidgetKey.fromCurrency)
        defaults?.set(from, forKey: SharedConstants.WidgetKey.toCurrency)
        return .result()
    }
}

// MARK: - Timeline Provider

struct QuickConvertProvider: TimelineProvider {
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
        let entry = entryFromService()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func entryFromService() -> QuickConvertEntry {
        let data = WidgetDataService.loadQuickConvert()
        guard data.rate > 0 else { return Self.sampleEntry }
        return QuickConvertEntry(
            date: Date(),
            fromValue: "1",
            fromUnit: data.fromCurrency,
            toValue: String(format: "%.2f", data.rate),
            toUnit: data.toCurrency,
            rate: String(format: "%.2f", data.rate)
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
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Quick Convert")
        .description("See your favorite conversion at a glance.")
        .supportedFamilies([.systemSmall])
    }
}
