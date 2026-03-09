import XCTest
import SwiftData
@testable import Kanverta

@MainActor
final class HistoricalRateServiceTests: XCTestCase {

    private var container: ModelContainer!
    private var service: HistoricalRateService!

    override func setUp() async throws {
        let schema = Schema([CachedExchangeRate.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        container = try ModelContainer(for: schema, configurations: [config])
        service = HistoricalRateService(modelContainer: container)
    }

    override func tearDown() async throws {
        service = nil
        container = nil
    }

    // MARK: - Helpers

    private func date(daysAgo: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -daysAgo, to: Date())!
    }

    private func makePoints(dailyForDays count: Int) -> [RateDataPoint] {
        (0..<count).map { i in
            RateDataPoint(date: date(daysAgo: count - 1 - i), rate: 1.0 + Double(i) * 0.01)
        }
    }

    // MARK: - weeklyDownsampled: 1. Empty array returns empty

    func testWeeklyDownsampledEmptyArray() {
        let result = service.weeklyDownsampled([])
        XCTAssertTrue(result.isEmpty, "Empty input should return empty output")
    }

    // MARK: - weeklyDownsampled: 2. Single point returns that point

    func testWeeklyDownsampledSinglePoint() {
        let point = RateDataPoint(date: Date(), rate: 1.5)
        let result = service.weeklyDownsampled([point])

        XCTAssertEqual(result.count, 1, "Single point should return one point")
        XCTAssertEqual(result[0].rate, 1.5, accuracy: 0.001)
    }

    // MARK: - weeklyDownsampled: 3. Two points less than 7 days apart

    func testWeeklyDownsampledTwoPointsLessThanSevenDays() {
        let points = [
            RateDataPoint(date: date(daysAgo: 3), rate: 1.0),
            RateDataPoint(date: date(daysAgo: 0), rate: 1.1),
        ]
        let result = service.weeklyDownsampled(points)

        // First point is always kept. Second is < 7 days from first so not kept by interval,
        // but it IS the last point, so the "always include last" rule applies.
        XCTAssertEqual(result.count, 2,
                       "Should keep first and last even when < 7 days apart")
        XCTAssertEqual(result[0].rate, 1.0, accuracy: 0.001)
        XCTAssertEqual(result[1].rate, 1.1, accuracy: 0.001)
    }

    // MARK: - weeklyDownsampled: 4. Points exactly 7 days apart

    func testWeeklyDownsampledPointsExactlySevenDaysApart() {
        let points = [
            RateDataPoint(date: date(daysAgo: 21), rate: 1.0),
            RateDataPoint(date: date(daysAgo: 14), rate: 1.1),
            RateDataPoint(date: date(daysAgo: 7), rate: 1.2),
            RateDataPoint(date: date(daysAgo: 0), rate: 1.3),
        ]
        let result = service.weeklyDownsampled(points)

        // All points are exactly 7 days apart, so all should be kept
        XCTAssertEqual(result.count, 4,
                       "All points spaced exactly 7 days should be kept")
    }

    // MARK: - weeklyDownsampled: 5. Daily points over 14 days

    func testWeeklyDownsampledDailyPointsOver14Days() {
        let points = makePoints(dailyForDays: 15) // days 14..0

        let result = service.weeklyDownsampled(points)

        // First point always kept. Then next kept ~7 days later. Then ~14 days later.
        // Last point always included.
        // Expected: first(day14), ~day7, day0(last) = about 3 points
        XCTAssertGreaterThanOrEqual(result.count, 2,
                                     "14 daily points should downsample to at least 2")
        XCTAssertLessThanOrEqual(result.count, 4,
                                  "14 daily points should downsample to at most 4")
    }

    // MARK: - weeklyDownsampled: 6. Last point always included

    func testWeeklyDownsampledLastPointAlwaysIncluded() throws {
        let points = [
            RateDataPoint(date: date(daysAgo: 10), rate: 1.0),
            RateDataPoint(date: date(daysAgo: 5), rate: 1.1),
            RateDataPoint(date: date(daysAgo: 2), rate: 1.2),
        ]
        let result = service.weeklyDownsampled(points)

        let lastRate = try XCTUnwrap(result.last?.rate)
        XCTAssertEqual(lastRate, 1.2, accuracy: 0.001,
                       "Last point should always be included in the result")
    }

    // MARK: - weeklyDownsampled: 7. Large dataset (30 daily points)

    func testWeeklyDownsampledLargeDataset() throws {
        let points = makePoints(dailyForDays: 30)

        let result = service.weeklyDownsampled(points)

        // 30 days / 7 days per sample ≈ 4-5 samples + possibly the last point
        XCTAssertGreaterThanOrEqual(result.count, 4,
                                     "30 daily points should produce at least 4 weekly samples")
        XCTAssertLessThanOrEqual(result.count, 7,
                                  "30 daily points should produce at most 7 weekly samples")

        // Verify first and last are preserved
        let firstResult = try XCTUnwrap(result.first)
        let lastResult = try XCTUnwrap(result.last)
        let firstPoint = try XCTUnwrap(points.first)
        let lastPoint = try XCTUnwrap(points.last)
        XCTAssertEqual(firstResult.rate, firstPoint.rate, accuracy: 0.001,
                       "First point should be preserved")
        XCTAssertEqual(lastResult.rate, lastPoint.rate, accuracy: 0.001,
                       "Last point should be preserved")
    }

    // MARK: - ChartPeriod: 8. Enum days values

    func testChartPeriodDaysValues() {
        XCTAssertEqual(ChartPeriod.oneWeek.days, 7,
                       "oneWeek should be 7 days")
        XCTAssertEqual(ChartPeriod.oneMonth.days, 30,
                       "oneMonth should be 30 days")
        XCTAssertEqual(ChartPeriod.threeMonths.days, 90,
                       "threeMonths should be 90 days")
        XCTAssertEqual(ChartPeriod.oneYear.days, 365,
                       "oneYear should be 365 days")
        XCTAssertEqual(ChartPeriod.twoYears.days, 730,
                       "twoYears should be 730 days")
        XCTAssertEqual(ChartPeriod.fiveYears.days, 1825,
                       "fiveYears should be 1825 days")
    }

    // MARK: - ChartPeriod: raw values

    func testChartPeriodRawValues() {
        XCTAssertEqual(ChartPeriod.oneWeek.rawValue, "1W")
        XCTAssertEqual(ChartPeriod.oneMonth.rawValue, "1M")
        XCTAssertEqual(ChartPeriod.threeMonths.rawValue, "3M")
        XCTAssertEqual(ChartPeriod.oneYear.rawValue, "1Y")
        XCTAssertEqual(ChartPeriod.twoYears.rawValue, "2Y")
        XCTAssertEqual(ChartPeriod.fiveYears.rawValue, "5Y")
    }

    // MARK: - ChartPeriod: CaseIterable count

    func testChartPeriodCaseCount() {
        XCTAssertEqual(ChartPeriod.allCases.count, 6,
                       "ChartPeriod should have exactly 6 cases")
    }
}
