import Foundation

extension Locale {
    static func countryName(forCode code: String) -> String {
        Locale.current.localizedString(forRegionCode: code) ?? code
    }

    static func flagEmoji(forRegionCode code: String) -> String {
        let base: UInt32 = 127397
        return code.uppercased().unicodeScalars.compactMap {
            UnicodeScalar(base + $0.value).map(String.init)
        }.joined()
    }

    static let allCountryCodes: [String] = [
        "US", "JP", "GB", "CA", "AU", "DE", "FR", "IT", "ES", "KR",
        "CN", "IN", "BR", "MX", "NZ", "CH", "SE", "NO", "DK", "NL",
        "BE", "AT", "PT", "GR", "PL", "CZ", "HU", "TR", "RU", "ZA",
        "EG", "AE", "SA", "TH", "SG", "HK", "TW", "PH", "ID", "MY",
        "VN", "IL", "CL", "CO", "PE", "AR", "NG", "KE", "UA", "PK",
        "BD", "LK", "NP", "KZ", "GE", "AZ", "AM", "KG", "UZ", "MN",
        "KH", "LA", "MM", "BT", "MV", "BN", "FJ", "PG", "WS", "TO",
        "VU", "SB", "KI", "QA", "KW", "BH", "OM", "JO", "IQ", "LB",
        "SY", "YE", "IR", "AF", "TJ", "TM", "GH", "TZ", "UG", "RW",
        "ET", "DZ", "MA", "TN", "LY", "SD", "ER", "DJ", "KM", "MG",
        "MU", "SC", "MZ", "MW", "ZM", "ZW", "BW", "NA", "SZ", "LS",
        "AO", "CD", "BI", "SO", "SS", "MR", "CV", "ST", "GN", "GM",
        "SL", "LR", "SN", "ML", "BF", "NE", "TD", "CM", "GA", "CG",
        "GQ", "CF", "DM", "AG", "GD", "LC", "VC", "KN", "TT", "JM",
        "BS", "BB", "HT", "DO", "CU", "PR", "PA", "CR", "NI", "HN",
        "GT", "BZ", "SV", "GY", "SR", "BO", "PY", "UY", "VE", "EC",
        "IS", "BG", "RO", "RS", "BA", "MK", "AL", "MD", "BY", "HR",
        "SI", "SK", "EE", "LV", "LT", "CY", "MT", "LU", "IE", "FI"
    ]

    struct CountryInfo {
        let code: String
        let name: String
        let flag: String
        let currencyCode: String

        init(code: String) {
            self.code = code
            self.name = Locale.countryName(forCode: code)
            self.flag = Locale.flagEmoji(forRegionCode: code)
            self.currencyCode = Locale.currencyCode(forRegionCode: code)
        }
    }

    static func currencyCode(forRegionCode region: String) -> String {
        let map: [String: String] = [
            // Americas
            "US": "USD", "CA": "CAD", "MX": "MXN", "BR": "BRL", "AR": "ARS",
            "CL": "CLP", "CO": "COP", "PE": "PEN", "VE": "VES", "UY": "UYU",
            "PY": "PYG", "BO": "BOB", "EC": "USD", "GY": "GYD", "SR": "SRD",
            "BZ": "BZD", "GT": "GTQ", "HN": "HNL", "NI": "NIO", "CR": "CRC",
            "PA": "PAB", "SV": "USD", "PR": "USD",
            // Caribbean
            "JM": "JMD", "TT": "TTD", "BS": "BSD", "BB": "BBD", "HT": "HTG",
            "DO": "DOP", "CU": "CUP", "KY": "KYD", "BM": "BMD", "AW": "AWG",
            "CW": "ANG", "AG": "XCD", "DM": "XCD", "GD": "XCD", "LC": "XCD",
            "VC": "XCD", "KN": "XCD",
            // Europe
            "GB": "GBP", "CH": "CHF", "SE": "SEK", "NO": "NOK", "DK": "DKK",
            "PL": "PLN", "CZ": "CZK", "HU": "HUF", "TR": "TRY", "RU": "RUB",
            "UA": "UAH", "IS": "ISK", "BG": "BGN", "RO": "RON", "RS": "RSD",
            "BA": "BAM", "MK": "MKD", "AL": "ALL", "MD": "MDL", "BY": "BYN",
            "HR": "EUR", "GE": "GEL",
            // Eurozone
            "DE": "EUR", "FR": "EUR", "IT": "EUR", "ES": "EUR", "NL": "EUR",
            "BE": "EUR", "AT": "EUR", "PT": "EUR", "GR": "EUR", "IE": "EUR",
            "FI": "EUR", "SK": "EUR", "SI": "EUR", "EE": "EUR", "LV": "EUR",
            "LT": "EUR", "CY": "EUR", "MT": "EUR", "LU": "EUR",
            // Asia
            "JP": "JPY", "KR": "KRW", "CN": "CNY", "IN": "INR", "TH": "THB",
            "SG": "SGD", "HK": "HKD", "TW": "TWD", "PH": "PHP", "ID": "IDR",
            "MY": "MYR", "VN": "VND", "PK": "PKR", "BD": "BDT", "LK": "LKR",
            "NP": "NPR", "KZ": "KZT", "AZ": "AZN", "AM": "AMD", "KG": "KGS",
            "UZ": "UZS", "MN": "MNT", "KH": "KHR", "LA": "LAK", "MM": "MMK",
            "BT": "BTN", "MV": "MVR", "BN": "BND", "AF": "AFN", "TJ": "TJS",
            "TM": "TMT", "MO": "MOP",
            // Middle East
            "AE": "AED", "SA": "SAR", "QA": "QAR", "KW": "KWD", "BH": "BHD",
            "OM": "OMR", "JO": "JOD", "IQ": "IQD", "LB": "LBP", "SY": "SYP",
            "YE": "YER", "IR": "IRR", "IL": "ILS",
            // Africa
            "ZA": "ZAR", "NG": "NGN", "KE": "KES", "GH": "GHS", "TZ": "TZS",
            "UG": "UGX", "RW": "RWF", "ET": "ETB", "EG": "EGP", "DZ": "DZD",
            "MA": "MAD", "TN": "TND", "LY": "LYD", "SD": "SDG", "ER": "ERN",
            "DJ": "DJF", "KM": "KMF", "MG": "MGA", "MU": "MUR", "SC": "SCR",
            "MZ": "MZN", "MW": "MWK", "ZM": "ZMW", "ZW": "ZWG", "BW": "BWP",
            "NA": "NAD", "SZ": "SZL", "LS": "LSL", "AO": "AOA", "CD": "CDF",
            "BI": "BIF", "SO": "SOS", "SS": "SSP", "MR": "MRU", "CV": "CVE",
            "ST": "STN", "GN": "GNF", "GM": "GMD", "SL": "SLE", "LR": "LRD",
            "SN": "XOF", "ML": "XOF", "BF": "XOF", "NE": "XOF",
            "TD": "XAF", "CM": "XAF", "GA": "XAF", "CG": "XAF", "GQ": "XAF",
            "CF": "XAF",
            // Pacific
            "AU": "AUD", "NZ": "NZD", "FJ": "FJD", "PG": "PGK", "WS": "WST",
            "TO": "TOP", "VU": "VUV", "SB": "SBD", "KI": "AUD"
        ]
        return map[region] ?? "USD"
    }

    static let allCountries: [CountryInfo] = allCountryCodes.map { CountryInfo(code: $0) }.sorted { $0.name < $1.name }
}
