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
        let entry = entryFromService()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func entryFromService() -> LockScreenEntry {
        let data = WidgetDataService.loadLockScreen()
        guard data.rate != "--" else { return Self.sampleEntry }
        return LockScreenEntry(date: Date(), rate: data.rate, pair: data.pair)
    }
}

struct LockScreenEntry: TimelineEntry {
    let date: Date
    let rate: String
    let pair: String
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
        }
        .configurationDisplayName("Rate Glance")
        .description("Quick rate check on your Lock Screen.")
        .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryRectangular])
    }
}
