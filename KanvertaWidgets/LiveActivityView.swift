import ActivityKit
import SwiftUI
import WidgetKit

struct RateTrackingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RateTrackingAttributes.self) { context in
            // Lock Screen banner
            lockScreenBanner(context: context)
        } dynamicIsland: { context in
            DynamicIsland {
                // Expanded
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.fromCurrency)
                            .font(.caption2.bold())
                            .foregroundStyle(.secondary)
                        Text(context.attributes.toCurrency)
                            .font(.caption.bold())
                            .foregroundStyle(kanvertaOrange)
                    }
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(context.state.formattedRate)
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .contentTransition(.numericText())
                }

                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Image(systemName: context.state.trendIcon)
                            .font(.caption.bold())
                            .foregroundStyle(context.state.isPositive ? .green : .red)
                        Text(context.state.formattedChange)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(context.state.isPositive ? .green : .red)
                    }
                }

                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text("Last updated: \(context.state.lastUpdated, style: .relative) ago")
                            .font(.system(size: 10))
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("Kanverta")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(kanvertaOrange)
                    }
                }
            } compactLeading: {
                HStack(spacing: 2) {
                    Text("\(context.attributes.fromCurrency)/\(context.attributes.toCurrency)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(kanvertaOrange)
                }
            } compactTrailing: {
                Text(context.state.formattedRate)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
            } minimal: {
                Image(systemName: context.state.trendIcon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(context.state.isPositive ? .green : .red)
            }
        }
    }

    @ViewBuilder
    private func lockScreenBanner(context: ActivityViewContext<RateTrackingAttributes>) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(context.attributes.fromCurrency) / \(context.attributes.toCurrency)")
                    .font(.subheadline.bold())

                Text("Updated \(context.state.lastUpdated, style: .relative) ago")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(context.state.formattedRate)
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())

                HStack(spacing: 3) {
                    Image(systemName: context.state.trendIcon)
                        .font(.caption.bold())
                    Text(context.state.formattedChange)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                }
                .foregroundStyle(context.state.isPositive ? .green : .red)
            }
        }
        .padding(16)
        .activityBackgroundTint(.clear)
    }
}
