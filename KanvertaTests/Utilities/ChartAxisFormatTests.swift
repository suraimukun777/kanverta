import XCTest
@testable import Kanverta

/// レート推移グラフの日付の目盛り。期間ごとに間隔と書き方を決め、言語に合わせて書く。
final class ChartAxisFormatTests: XCTestCase {

    private let ja = Locale(identifier: "ja_JP")
    private let en = Locale(identifier: "en_US")

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    func testShortPeriodsShowMonthAndDay() {
        XCTAssertEqual(ChartPeriod.oneWeek.axisLabel(for: date(2026, 12, 8), locale: ja), "12月8日")
        XCTAssertEqual(ChartPeriod.oneMonth.axisLabel(for: date(2026, 12, 8), locale: en), "Dec 8")
    }

    func testThreeMonthsShowsMonth() {
        XCTAssertEqual(ChartPeriod.threeMonths.axisLabel(for: date(2026, 10, 1), locale: ja), "10月")
        XCTAssertEqual(ChartPeriod.threeMonths.axisLabel(for: date(2026, 10, 1), locale: en), "Oct")
    }

    /// 1年・2年は月だけだと何年か分からない。年も出す。
    func testYearPeriodsShowYearAndMonth() {
        XCTAssertEqual(ChartPeriod.oneYear.axisLabel(for: date(2026, 3, 1), locale: ja), "2026年3月")
        XCTAssertEqual(ChartPeriod.twoYears.axisLabel(for: date(2025, 7, 1), locale: en), "Jul 2025")
    }

    func testFiveYearsShowsYear() {
        XCTAssertEqual(ChartPeriod.fiveYears.axisLabel(for: date(2023, 1, 1), locale: ja), "2023年")
        XCTAssertEqual(ChartPeriod.fiveYears.axisLabel(for: date(2023, 1, 1), locale: en), "2023")
    }

    /// 目盛りは暦の区切り（月初・年初など）に置き、5個前後に収める。
    func testAxisStrides() {
        let expected: [ChartPeriod: (Calendar.Component, Int)] = [
            .oneWeek: (.day, 2), .oneMonth: (.day, 7), .threeMonths: (.month, 1),
            .oneYear: (.month, 3), .twoYears: (.month, 6), .fiveYears: (.year, 1),
        ]
        for period in ChartPeriod.allCases {
            let stride = period.axisStride
            XCTAssertEqual(stride.component, expected[period]?.0, period.rawValue)
            XCTAssertEqual(stride.count, expected[period]?.1, period.rawValue)
        }
    }

    /// グラフをなぞったときの日付は、年まで出す。
    func testPointLabelHasFullDate() {
        XCTAssertEqual(ChartPeriod.pointLabel(for: date(2025, 12, 8), locale: ja), "2025年12月8日")
        XCTAssertEqual(ChartPeriod.pointLabel(for: date(2025, 12, 8), locale: en), "Dec 8, 2025")
    }

    /// 履歴の見出し。今年なら月日、去年以前なら年も出す。
    func testDayLabelAddsYearOutsideCurrentYear() {
        let now = date(2026, 12, 8)
        XCTAssertEqual(Date.dayLabel(for: date(2026, 11, 3), now: now, locale: ja), "11月3日")
        XCTAssertEqual(Date.dayLabel(for: date(2025, 11, 3), now: now, locale: ja), "2025年11月3日")
        XCTAssertEqual(Date.dayLabel(for: date(2026, 11, 3), now: now, locale: en), "Nov 3")
    }

    /// 右端ぎりぎりの目盛りは文字がはみ出して「…」になるので、文字を出さない。
    func testNoAxisLabelRightAtTheEnd() {
        let range = date(2026, 9, 8)...date(2026, 12, 8)
        XCTAssertTrue(ChartPeriod.showsAxisLabel(at: date(2026, 11, 1), in: range))
        XCTAssertFalse(ChartPeriod.showsAxisLabel(at: date(2026, 12, 1), in: range))
        XCTAssertTrue(ChartPeriod.showsAxisLabel(at: date(2026, 10, 1), in: range))
    }
}
