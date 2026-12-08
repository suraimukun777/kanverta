import Foundation

/// Dates on the rate chart and in the history list, written the way each
/// language writes them ("12月8日", "Dec 8") instead of one fixed pattern.
extension ChartPeriod {

    /// Where the x-axis marks go: on calendar boundaries (every other day,
    /// weekly, month starts, quarters, half years, year starts), about four
    /// to seven marks for each period.
    var axisStride: (component: Calendar.Component, count: Int) {
        switch self {
        case .oneWeek: (.day, 2)
        case .oneMonth: (.day, 7)
        case .threeMonths: (.month, 1)
        case .oneYear: (.month, 3)
        case .twoYears: (.month, 6)
        case .fiveYears: (.year, 1)
        }
    }

    /// The x-axis label: month and day for short periods, the month for three
    /// months, and the year as well once the chart spans more than a year.
    func axisLabel(for date: Date, locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale)
        switch self {
        case .oneWeek, .oneMonth:
            return date.formatted(style.month(.abbreviated).day())
        case .threeMonths:
            return date.formatted(style.month(.abbreviated))
        case .oneYear, .twoYears:
            return date.formatted(style.year().month(.abbreviated))
        case .fiveYears:
            return date.formatted(style.year())
        }
    }

    /// Whether a mark's label fits. Labels are centred on their mark, so one
    /// in the last tenth of the chart runs past the right edge and is cut to
    /// "…"; those marks keep their grid line but drop the label.
    static func showsAxisLabel(at date: Date, in range: ClosedRange<Date>) -> Bool {
        let span = range.upperBound.timeIntervalSince(range.lowerBound)
        return range.upperBound.timeIntervalSince(date) >= span * 0.1
    }

    /// The date of the point under the finger, with the year.
    static func pointLabel(for date: Date, locale: Locale = .current) -> String {
        date.formatted(Date.FormatStyle(locale: locale).year().month(.abbreviated).day())
    }
}

extension Date {
    /// A day heading: month and day this year, with the year before that.
    static func dayLabel(for date: Date, now: Date = Date(), locale: Locale = .current) -> String {
        let style = Date.FormatStyle(locale: locale)
        if Calendar.current.isDate(date, equalTo: now, toGranularity: .year) {
            return date.formatted(style.month(.abbreviated).day())
        }
        return date.formatted(style.year().month(.abbreviated).day())
    }
}
