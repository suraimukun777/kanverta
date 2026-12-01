import WidgetKit
import SwiftUI

struct LockScreenProvider: TimelineProvider {
    private static let sampleEntry = LockScreenEntry(date: Date(), rate: "152.00", pair: "USD/JPY")

    func placeholder(in context: Context) -> LockScreenEntry {
        Self.sampleEntry
    }

    func getSnapshot(in context: Context, completion: @escaping (LockScreenEntry) -> Void) {
        completion(entryFromService())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LockScreenEntry>) -> Void) {
        // Fetch the pair's rate first when it's over an hour old, so the
        // widget stays current even if the app isn't opened.
        Task {
            await WidgetRateRefresher.refreshIfStale()
            let nextUpdate = Date().addingTimeInterval(WidgetRateRefresher.maxAge)
            completion(Timeline(entries: [entryFromService()], policy: .after(nextUpdate)))
        }
    }

    private func entryFromService() -> LockScreenEntry {
        let data = WidgetDataService.loadLockScreen()
        // No rate yet shows dashes, not the sample's made-up 152.00.
        return LockScreenEntry(date: Date(), rate: data.rate, pair: data.pair)
    }
}

struct LockScreenEntry: TimelineEntry {
    let date: Date
    let rate: String
    let pair: String

    /// Opens the conversion screen with this pair ("USD/JPY").
    var deepLink: URL {
        let codes = pair.split(separator: "/").map(String.init)
        return WidgetDeepLink.url(from: codes.first ?? "USD", to: codes.last ?? "JPY")
    }
}

struct LockScreenCircularView: View {
    let entry: LockScreenEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Text(entry.pair)
                    .font(.system(size: 8, weight: .semibold))
                    .widgetAccentable()
                Text(entry.rate)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
            }
        }
    }
}

struct LockScreenInlineView: View {
    let entry: LockScreenEntry

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .widgetAccentable()
            Text("\(entry.pair): \(entry.rate)")
                .font(.system(size: 13, design: .rounded))
        }
    }
}

struct LockScreenRectangularView: View {
    let entry: LockScreenEntry

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Kanverta")
                    .font(.system(size: 10, weight: .bold))
                    .widgetAccentable()
                Text(entry.pair)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(entry.rate)
                .font(.system(size: 20, weight: .bold, design: .rounded))
        }
    }
}

// MARK: - Widget Definition

// MARK: - Corner View

struct LockScreenCornerView: View {
    let entry: LockScreenEntry

    var body: some View {
        if #available(iOSApplicationExtension 17.0, *) {
            Text(entry.rate)
                .font(.caption2)
                .widgetLabel {
                    Text(entry.pair)
                }
        }
    }
}

struct LockScreenWidgetEntryView: View {
    @Environment(\.widgetFamily) var family
    let entry: LockScreenEntry

    var body: some View {
        switch family {
        case .accessoryInline:
            LockScreenInlineView(entry: entry)
        case .accessoryRectangular:
            LockScreenRectangularView(entry: entry)
        default:
            LockScreenCircularView(entry: entry)
        }
    }
}

struct LockScreenWidget: Widget {
    let kind: String = "LockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: LockScreenProvider()) { entry in
            LockScreenWidgetEntryView(entry: entry)
                .widgetURL(entry.deepLink)
        }
        .configurationDisplayName("Rate Glance")
        .description("Quick rate check on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}
