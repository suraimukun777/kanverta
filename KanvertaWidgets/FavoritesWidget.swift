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
        let favorites = WidgetDataService.loadFavorites()
        guard !favorites.isEmpty else {
            return FavoritesEntry(date: Date(), conversions: FavoritesEntry.sampleConversions)
        }
        let conversions = favorites.map { fav in
            FavoritesEntry.WidgetConversion(
                fromUnit: fav.fromCurrency,
                toUnit: fav.toCurrency,
                fromValue: "1",
                toValue: fav.rate.map { String(format: "%.2f", $0) } ?? "--",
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

    static let sampleConversions: [WidgetConversion] = [
        .init(fromUnit: "USD", toUnit: "JPY", fromValue: "1", toValue: "152.00", icon: "dollarsign.circle"),
        .init(fromUnit: "km", toUnit: "mi", fromValue: "1", toValue: "0.6214", icon: "ruler"),
        .init(fromUnit: "kg", toUnit: "lb", fromValue: "1", toValue: "2.2046", icon: "scalemass"),
        .init(fromUnit: "°C", toUnit: "°F", fromValue: "20", toValue: "68", icon: "thermometer.medium"),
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
