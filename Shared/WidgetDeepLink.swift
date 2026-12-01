import Foundation

/// Link a widget opens when tapped: the conversion screen with the widget's
/// pair, e.g. `kanverta://convert?from=USD&to=JPY`.
enum WidgetDeepLink {
    static let scheme = "kanverta"
    private static let host = "convert"

    static func url(from: String, to: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.queryItems = [URLQueryItem(name: "from", value: from), URLQueryItem(name: "to", value: to)]
        return components.url ?? URL(string: "\(scheme)://\(host)")!
    }

    /// The pair in a widget link, or nil for any other or malformed URL.
    static func pair(from url: URL) -> (from: String, to: String)? {
        guard url.scheme == scheme, url.host == host,
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let from = items.first(where: { $0.name == "from" })?.value,
              let to = items.first(where: { $0.name == "to" })?.value,
              isCurrencyCode(from), isCurrencyCode(to), from != to else { return nil }
        return (from, to)
    }

    /// Upper-case letters and digits, 3 to 5 long (USD, BTC, MATIC).
    private static func isCurrencyCode(_ code: String) -> Bool {
        (3...5).contains(code.count) && code.allSatisfy { ($0.isUppercase && $0.isASCII) || $0.isNumber }
    }
}
