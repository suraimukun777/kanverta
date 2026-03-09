import Foundation

enum SharingService {

    static func formatForShare(
        from fromUnit: String,
        to toUnit: String,
        fromValue: Double,
        toValue: Double,
        rate: Double? = nil
    ) -> String {
        let fromFormatted = NumberFormattingHelper.formatDecimal(fromValue)
        let toFormatted = NumberFormattingHelper.formatDecimal(toValue)

        var text = "\(fromFormatted) \(fromUnit) = \(toFormatted) \(toUnit)"

        if let rate {
            let rateFormatted = NumberFormattingHelper.formatRate(rate)
            text += " (\(String(localized: "share.rate \(rateFormatted)")))"
        }

        text += " — via \(AppConstants.appName)"
        return text
    }
}
