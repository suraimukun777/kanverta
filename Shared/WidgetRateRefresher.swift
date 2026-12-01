import Foundation

/// Lets the widgets fetch their pair's rate themselves, so they stay current
/// even when the app isn't opened. Uses the app's free sources (no key):
/// ExchangeRate-API, then Frankfurter. Pairs neither knows (crypto, metals)
/// keep the rate the app saved.
enum WidgetRateRefresher {
    /// How old the saved rate may get before a widget fetches a new one.
    static let maxAge: TimeInterval = 3600

    static func isStale(lastUpdated: Date?, now: Date = Date()) -> Bool {
        guard let lastUpdated else { return true }
        return now.timeIntervalSince(lastUpdated) > maxAge
    }

    /// The `to` rate in an ExchangeRate-API or Frankfurter "latest" response.
    static func parseRate(from data: Data, to: String) -> Double? {
        struct Response: Decodable {
            let result: String?
            let rates: [String: Double]
        }
        guard let response = try? JSONDecoder().decode(Response.self, from: data),
              response.result == nil || response.result == "success",
              let rate = response.rates[to], rate.isFinite, rate > 0 else { return nil }
        return rate
    }

    /// Fetches the widgets' pair if its rate is stale and saves it. Never
    /// throws: on any failure the widgets keep showing the saved rate.
    static func refreshIfStale(session: URLSession = .shared) async {
        guard isStale(lastUpdated: WidgetDataService.lastUpdated()) else { return }
        let pair = WidgetDataService.loadQuickConvert()
        guard let rate = await fetchRate(from: pair.fromCurrency, to: pair.toCurrency, session: session) else { return }
        WidgetDataService.applyFetchedRate(rate, from: pair.fromCurrency, to: pair.toCurrency)
    }

    private static func fetchRate(from: String, to: String, session: URLSession) async -> Double? {
        let sources = [
            "https://open.er-api.com/v6/latest/\(from)",
            "https://api.frankfurter.app/latest?from=\(from)&to=\(to)",
        ]
        for source in sources {
            guard let url = URL(string: source) else { continue }
            var request = URLRequest(url: url)
            request.timeoutInterval = 10
            guard let (data, response) = try? await session.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let rate = parseRate(from: data, to: to) else { continue }
            return rate
        }
        return nil
    }
}
