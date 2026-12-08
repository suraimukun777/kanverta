import SwiftUI
import Charts
import SwiftData

struct RateChartView: View {
    let fromCurrency: String
    let toCurrency: String

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var selectedPeriod: ChartPeriod = .oneMonth
    @State private var dataPoints: [RateDataPoint] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var selectedPoint: RateDataPoint?
    @State private var historicalService: HistoricalRateService?

    // MARK: - Computed

    private var currentRate: Double? {
        dataPoints.last?.rate
    }

    private var previousRate: Double? {
        dataPoints.first?.rate
    }

    private var rateChange: Double? {
        guard let current = currentRate, let previous = previousRate else { return nil }
        return current - previous
    }

    private var rateChangePercent: Double? {
        guard let change = rateChange, let previous = previousRate, previous != 0 else { return nil }
        return (change / previous) * 100
    }

    private var isPositive: Bool {
        (rateChange ?? 0) >= 0
    }

    private var rateBounds: (min: Double, max: Double) {
        guard !dataPoints.isEmpty else { return (0, 1) }
        var lo = Double.greatestFiniteMagnitude
        var hi = -Double.greatestFiniteMagnitude
        for point in dataPoints {
            if point.rate < lo { lo = point.rate }
            if point.rate > hi { hi = point.rate }
        }
        return (lo, hi)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    rateHeaderCard
                    periodSelector
                    chartCard
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("\(fromCurrency)/\(toCurrency)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(String(localized: "button.done")) { dismiss() }
                        .fontWeight(.medium)
                }
            }
        }
        .task {
                if historicalService == nil {
                    historicalService = HistoricalRateService(modelContainer: modelContext.container)
                }
                await loadData()
            }
        .onChange(of: selectedPeriod) { _, _ in
            Task { await loadData() }
        }
    }

    // MARK: - Rate Header

    private var rateHeaderCard: some View {
        GlassCard {
            VStack(spacing: 8) {
                if isLoading {
                    LoadingShimmerView(width: 180, height: 32)
                    LoadingShimmerView(width: 120, height: 18)
                } else if let rate = currentRate {
                    Text(formatRate(rate))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .contentTransition(.numericText())

                    if let change = rateChange, let percent = rateChangePercent {
                        HStack(spacing: 4) {
                            Image(systemName: isPositive ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption.weight(.bold))

                            Text("\(change >= 0 ? "+" : "")\(formatRate(change))")
                                .font(.subheadline.weight(.medium))

                            Text("(\(percent >= 0 ? "+" : "")\(String(format: "%.2f", percent))%)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .foregroundStyle(isPositive ? Color.kanvertaSuccess : Color.kanvertaError)
                    }

                    Text(String(localized: "chart.change \(selectedPeriod.label)"))
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                } else if let error = errorMessage {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .padding(.horizontal)
        }
    }

    // MARK: - Period Selector

    private var periodSelector: some View {
        HStack(spacing: 0) {
            ForEach(ChartPeriod.allCases) { period in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedPeriod = period
                    }
                } label: {
                    Text(period.label)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            selectedPeriod == period
                                ? Color.kanvertaAccent
                                : Color.clear
                        )
                        .foregroundStyle(
                            selectedPeriod == period
                                ? .white
                                : .secondary
                        )
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(.ultraThinMaterial)
        )
    }

    // MARK: - Chart

    private var chartCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                if isLoading {
                    LoadingShimmerView(width: 300, height: 220, cornerRadius: 12)
                        .frame(maxWidth: .infinity)
                } else if dataPoints.isEmpty {
                    EmptyStateView(
                        icon: "chart.line.downtrend.xyaxis",
                        title: String(localized: "chart.noData.title"),
                        description: String(localized: "chart.noData.description")
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 220)
                } else {
                    let bounds = rateBounds

                    // Selected point overlay
                    if let point = selectedPoint {
                        HStack {
                            Text(ChartPeriod.pointLabel(for: point.date))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(formatRate(point.rate))
                                .font(.caption.weight(.semibold))
                        }
                        .padding(.horizontal, 4)
                    }

                    rateChart(minRate: bounds.min, maxRate: bounds.max)
                        .frame(height: 220)

                    // Min/Max labels
                    HStack {
                        Label(String(localized: "chart.low \(formatRate(bounds.min))"), systemImage: "arrow.down")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Label(String(localized: "chart.high \(formatRate(bounds.max))"), systemImage: "arrow.up")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
    }

    private func rateChart(minRate: Double, maxRate: Double) -> some View {
        Chart(dataPoints) { point in
            LineMark(
                x: .value("Date", point.date),
                y: .value("Rate", point.rate)
            )
            .foregroundStyle(isPositive ? Color.kanvertaSuccess : Color.kanvertaError)
            .lineStyle(StrokeStyle(lineWidth: 2))
            .interpolationMethod(.catmullRom)

            AreaMark(
                x: .value("Date", point.date),
                yStart: .value("Min", minRate),
                yEnd: .value("Rate", point.rate)
            )
            .foregroundStyle(
                isPositive
                    ? Color.chartPositiveGradient()
                    : Color.chartNegativeGradient()
            )
            .interpolationMethod(.catmullRom)

            if let selected = selectedPoint, selected.date == point.date {
                PointMark(
                    x: .value("Date", point.date),
                    y: .value("Rate", point.rate)
                )
                .foregroundStyle(Color.kanvertaAccent)
                .symbolSize(60)
            }
        }
        .chartYScale(domain: minRate * 0.999 ... maxRate * 1.001)
        .chartXAxis {
            let stride = selectedPeriod.axisStride
            AxisMarks(values: .stride(by: stride.component, count: stride.count)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.3))
                AxisValueLabel {
                    if let date = value.as(Date.self), let range = dateRange,
                       ChartPeriod.showsAxisLabel(at: date, in: range) {
                        Text(selectedPeriod.axisLabel(for: date))
                            .font(.caption2)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.3))
                AxisValueLabel {
                    if let rate = value.as(Double.self) {
                        Text(formatRate(rate))
                            .font(.caption2)
                    }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle()
                    .fill(.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                guard let plotFrame = proxy.plotFrame else { return }
                                let x = value.location.x - geo[plotFrame].origin.x
                                if let date: Date = proxy.value(atX: x) {
                                    selectedPoint = closestPoint(to: date)
                                }
                            }
                            .onEnded { _ in
                                selectedPoint = nil
                            }
                    )
            }
        }
    }

    // MARK: - Helpers

    /// First to last date of the data on screen.
    private var dateRange: ClosedRange<Date>? {
        guard let first = dataPoints.first?.date, let last = dataPoints.last?.date, first < last else { return nil }
        return first...last
    }

    private func loadData() async {
        isLoading = true
        errorMessage = nil

        guard let historicalService else { return }

        do {
            let points = try await historicalService.fetchHistoricalRates(
                from: fromCurrency,
                to: toCurrency,
                period: selectedPeriod
            )
            withAnimation(.easeInOut(duration: 0.3)) {
                dataPoints = points
                isLoading = false
            }
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    private func formatRate(_ rate: Double) -> String {
        if rate >= 100 {
            return String(format: "%.2f", rate)
        } else if rate >= 1 {
            return String(format: "%.4f", rate)
        } else {
            return String(format: "%.6f", rate)
        }
    }

    private func closestPoint(to date: Date) -> RateDataPoint? {
        dataPoints.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }
}

#Preview {
    RateChartView(fromCurrency: "USD", toCurrency: "JPY")
        .modelContainer(for: [CachedExchangeRate.self])
}
