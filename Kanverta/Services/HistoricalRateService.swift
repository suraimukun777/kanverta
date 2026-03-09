import Foundation
import SwiftData
import OSLog

// MARK: - Chart Period

enum ChartPeriod: String, CaseIterable, Identifiable {
    case oneWeek = "1W"
    case oneMonth = "1M"
    case threeMonths = "3M"
    case oneYear = "1Y"
    case twoYears = "2Y"
    case fiveYears = "5Y"

    var id: String { rawValue }

    var days: Int {
        switch self {
        case .oneWeek: return 7
        case .oneMonth: return 30
        case .threeMonths: return 90
        case .oneYear: return 365
        case .twoYears: return 730
        case .fiveYears: return 1825
        }
    }

    var label: String { rawValue }
}

// MARK: - Frankfurter Response

private struct FrankfurterTimeSeriesResponse: Decodable {
    let base: String
    let start_date: String
    let end_date: String
    let rates: [String: [String: Double]]
}

// MARK: - HistoricalRateService

@MainActor
final class HistoricalRateService {
    private let session: URLSession
    private let modelContainer: ModelContainer
    private let logger = Logger.currency
    private let dateFormatter: DateFormatter

    private static let utcCalendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .gmt
        return cal
    }()

    init(modelContainer: ModelContainer) {
        self.session = URLSession.shared
        self.modelContainer = modelContainer
        self.dateFormatter = DateFormatter()
        self.dateFormatter.dateFormat = "yyyy-MM-dd"

        Task {
            cleanupOldCache()
        }
    }

    // MARK: - Fetch Historical Rates

    func fetchHistoricalRates(from: String, to: String, period: ChartPeriod) async throws -> [RateDataPoint] {
        let endDate = Date()
        guard let startDate = Self.utcCalendar.date(byAdding: .day, value: -period.days, to: endDate) else {
            throw AppError.invalidConversion("Invalid date range")
        }

        // Check cache
        let cachedPoints = (try? loadCachedPoints(from: from, to: to, start: startDate, end: endDate)) ?? []
        let expectedDays = Self.utcCalendar.dateComponents([.day], from: startDate, to: endDate).day ?? 0
        let coverageThreshold = Int(Double(expectedDays) * AppConstants.Limits.historicalCacheCoverageThreshold)

        if cachedPoints.count >= coverageThreshold {
            logger.info("Using cached historical data: \(cachedPoints.count) points")
            return cachedPoints
        }

        // Fetch from Frankfurter API (off MainActor)
        let startStr = dateFormatter.string(from: startDate)
        let endStr = dateFormatter.string(from: endDate)
        let urlString = "\(AppConstants.API.frankfurterBaseURL)/\(startStr)..\(endStr)?from=\(from)&to=\(to)"

        guard let url = URL(string: urlString) else {
            throw AppError.apiError("Invalid URL for historical rates")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = AppConstants.API.historicalRequestTimeoutSeconds

        do {
            let (data, response) = try await session.data(for: request)

            if let httpResponse = response as? HTTPURLResponse,
               !(200...299).contains(httpResponse.statusCode) {
                throw AppError.apiError("Frankfurter HTTP \(httpResponse.statusCode)")
            }

            let decoded = try JSONDecoder().decode(FrankfurterTimeSeriesResponse.self, from: data)

            var dataPoints: [RateDataPoint] = []
            for (dateString, rateMap) in decoded.rates {
                if let date = dateFormatter.date(from: dateString),
                   let rate = rateMap[to] {
                    dataPoints.append(RateDataPoint(date: date, rate: rate))
                }
            }

            dataPoints.sort { $0.date < $1.date }

            // Downsample to weekly data points for long periods
            if period == .twoYears || period == .fiveYears {
                dataPoints = weeklyDownsampled(dataPoints)
            }

            // Cache the results
            cacheHistoricalPoints(dataPoints, from: from, to: to)

            logger.info("Fetched \(dataPoints.count) historical points for \(from)/\(to) (\(period.label))")
            return dataPoints

        } catch let error as AppError {
            throw error
        } catch {
            logger.error("Historical rate fetch error: \(error.localizedDescription)")

            // Fall back to cached data
            if !cachedPoints.isEmpty {
                return cachedPoints
            }
            throw AppError.networkUnavailable
        }
    }

    // MARK: - Downsampling

    func weeklyDownsampled(_ points: [RateDataPoint]) -> [RateDataPoint] {
        guard let first = points.first else { return points }
        var result: [RateDataPoint] = [first]
        var lastKept = first.date
        for point in points.dropFirst() {
            let daysSinceLast = Self.utcCalendar.dateComponents([.day], from: lastKept, to: point.date).day ?? 0
            if daysSinceLast >= AppConstants.Timing.weeklyDownsampleDays {
                result.append(point)
                lastKept = point.date
            }
        }
        if let last = points.last, last.date != lastKept {
            result.append(last)
        }
        return result
    }

    // MARK: - Cache Management

    private func loadCachedPoints(from: String, to: String, start: Date, end: Date) throws -> [RateDataPoint] {
        let context = modelContainer.mainContext
        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == from &&
                $0.targetCurrency == to &&
                $0.isHistorical == true
            },
            sortBy: [SortDescriptor(\.historicalDate)]
        )

        let cached: [CachedExchangeRate]
        do {
            cached = try context.fetch(descriptor)
        } catch {
            logger.error("Failed to fetch cached historical points: \(error.localizedDescription)")
            cached = []
        }
        return cached.compactMap { entry -> RateDataPoint? in
            guard let date = entry.historicalDate,
                  date >= start && date <= end else { return nil }
            return RateDataPoint(date: date, rate: entry.rate)
        }
    }

    private func cacheHistoricalPoints(_ points: [RateDataPoint], from: String, to: String) {
        let context = modelContainer.mainContext

        // Fetch all existing cached entries for this base/target pair in one query
        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.baseCurrency == from &&
                $0.targetCurrency == to &&
                $0.isHistorical == true
            }
        )
        let existingEntries: [CachedExchangeRate]
        do {
            existingEntries = try context.fetch(descriptor)
        } catch {
            logger.error("Failed to fetch existing cache entries: \(error.localizedDescription)")
            existingEntries = []
        }
        let existingDates = Set(existingEntries.compactMap { $0.historicalDate })

        // Only insert points that are not already cached
        let now = Date()
        for point in points where !existingDates.contains(point.date) {
            let cached = CachedExchangeRate(
                base: from,
                target: to,
                rate: point.rate,
                fetchedAt: now,
                nextUpdateAt: nil,
                isHistorical: true,
                historicalDate: point.date
            )
            context.insert(cached)
        }

        do {
            try context.save()
        } catch {
            logger.error("Failed to save context: \(error.localizedDescription)")
        }
    }

    // MARK: - Cleanup

    func cleanupOldCache(olderThan days: Int = AppConstants.Limits.historicalCacheCleanupDays) {
        let context = modelContainer.mainContext
        guard let cutoff = Self.utcCalendar.date(byAdding: .day, value: -days, to: Date()) else { return }

        let descriptor = FetchDescriptor<CachedExchangeRate>(
            predicate: #Predicate<CachedExchangeRate> {
                $0.isHistorical == true &&
                $0.historicalDate != nil &&
                $0.historicalDate! < cutoff
            }
        )

        do {
            let old = try context.fetch(descriptor)
            for entry in old {
                context.delete(entry)
            }
            do {
                try context.save()
            } catch {
                logger.error("Failed to save context: \(error.localizedDescription)")
            }
            logger.info("Cleaned up \(old.count) old cached historical entries")
        } catch {
            logger.error("Failed to fetch old cache for cleanup: \(error.localizedDescription)")
        }
    }
}
