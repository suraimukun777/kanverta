import WidgetKit
import SwiftUI

// MARK: - Provider

struct FavoritesProvider: TimelineProvider {
    func placeholder(in context: Context) -> FavoritesEntry {
        FavoritesEntry(date: Date(), conversions: FavoritesEntry.sampleConversions)
    }

    func getSnapshot(in context: Context, completion: @escaping (FavoritesEntry) -> Void) {
        completion(entryFromService())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FavoritesEntry>) -> Void) {
        let entry = entryFromService()
        let nextUpdate = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        let timeline = Timeline(entries: [entry], policy: .after(nextUpdate))
        completion(timeline)
    }

    private func entryFromService() -> FavoritesEntry {
        // No favorites → no rows, and the view shows a hint. (It used to fall
        // back to sample data: a fixed "152.00 JPY" and leftover km/kg/°C rows
        // that looked like real values.)
        let conversions = WidgetFavoritesContent.rows(for: WidgetDataService.loadFavorites()).map { row in
            FavoritesEntry.WidgetConversion(
                fromUnit: row.from,
                toUnit: row.to,
                fromValue: "1",
                toValue: row.value,
                icon: "arrow.triangle.2.circlepath"
            )
        }
        return FavoritesEntry(date: Date(), conversions: conversions)
    }
}

// MARK: - Entry

struct FavoritesEntry: TimelineEntry {
    let date: Date
    let conversions: [WidgetConversion]

    struct WidgetConversion: Identifiable {
        let id = UUID()
        let fromUnit: String
        let toUnit: String
        let fromValue: String
        let toValue: String
        let icon: String
    }

    /// Only for the widget gallery's placeholder, never for real content.
    static let sampleConversions: [WidgetConversion] = [
        .init(fromUnit: "USD", toUnit: "JPY", fromValue: "1", toValue: "152.00", icon: "dollarsign.circle"),
        .init(fromUnit: "EUR", toUnit: "USD", fromValue: "1", toValue: "1.09", icon: "eurosign.circle"),
        .init(fromUnit: "GBP", toUnit: "USD", fromValue: "1", toValue: "1.27", icon: "sterlingsign.circle"),
        .init(fromUnit: "USD", toUnit: "CNY", fromValue: "1", toValue: "7.20", icon: "dollarsign.circle"),
    ]
}

// MARK: - View

struct FavoritesEntryView: View {
    let entry: FavoritesEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Kanverta")
                    .font(.caption2.bold())
                    .foregroundStyle(kanvertaOrange)
                Spacer()
                Text(entry.date, style: .time)
                    .font(.system(size: 9))
                    .foregroundStyle(.tertiary)
            }

            if entry.conversions.isEmpty {
                Spacer(minLength: 0)
                Text("widget.favorites.empty")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .multilineTextAlignment(.center)
            }

            ForEach(entry.conversions.prefix(4)) { conversion in
                HStack(spacing: 6) {
                    Image(systemName: conversion.icon)
                        .font(.system(size: 10))
                        .foregroundStyle(kanvertaOrange)
                        .frame(width: 14)

                    Text("\(conversion.fromValue) \(conversion.fromUnit)")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(.secondary)

                    Image(systemName: "arrow.right")
                        .font(.system(size: 8))
                        .foregroundStyle(.quaternary)

                    Text("\(conversion.toValue) \(conversion.toUnit)")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(.primary)

                    Spacer()
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
    }
}

// MARK: - Widget

struct FavoritesWidget: Widget {
    let kind: String = "FavoritesWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FavoritesProvider()) { entry in
            FavoritesEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Favorites")
        .description("See your favorite conversions at a glance.")
        .supportedFamilies([.systemMedium])
    }
}
