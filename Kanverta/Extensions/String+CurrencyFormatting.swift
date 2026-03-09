import Foundation

extension Double {
    func formatted(decimals: Int = 4, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = locale
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = decimals
        return formatter.string(from: NSNumber(value: self)) ?? "\(self)"
    }

    func currencyFormatted(code: String, locale: Locale = .current) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = code
        formatter.locale = locale
        return formatter.string(from: NSNumber(value: self)) ?? "\(self)"
    }

    var compactFormatted: String {
        let absValue = abs(self)
        let sign = self < 0 ? "-" : ""
        switch absValue {
        case 1_000_000_000...:
            return "\(sign)\((absValue / 1_000_000_000).formatted(decimals: 2))B"
        case 1_000_000...:
            return "\(sign)\((absValue / 1_000_000).formatted(decimals: 2))M"
        case 1_000...:
            return "\(sign)\((absValue / 1_000).formatted(decimals: 2))K"
        default:
            return self.formatted(decimals: 4)
        }
    }
}

