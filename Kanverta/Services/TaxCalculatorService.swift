import Foundation

struct TaxResult {
    let originalAmount: Double
    let taxAmount: Double
    let totalAmount: Double
    let taxRate: Double
}

struct TaxRateInfo: Codable, Identifiable {
    let code: String
    let name: String
    let rate: Double
    let notes: String
    let type: String

    var id: String { code }
}

enum TaxCalculatorService {
    static func addTax(amount: Double, rate: Double) -> TaxResult {
        let taxAmount = amount * (rate / 100.0)
        return TaxResult(
            originalAmount: amount,
            taxAmount: taxAmount,
            totalAmount: amount + taxAmount,
            taxRate: rate
        )
    }

    static func removeTax(amountWithTax: Double, rate: Double) -> TaxResult {
        let originalAmount = amountWithTax / (1 + rate / 100.0)
        let taxAmount = amountWithTax - originalAmount
        return TaxResult(
            originalAmount: originalAmount,
            taxAmount: taxAmount,
            totalAmount: amountWithTax,
            taxRate: rate
        )
    }

    private static let cachedRates: [TaxRateInfo] = {
        guard let url = Bundle.main.url(forResource: "TaxRateData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rates = try? JSONDecoder().decode([TaxRateInfo].self, from: data) else {
            return []
        }
        return rates
    }()

    static func getDefaultTaxRate(forCountryCode code: String) -> Double? {
        cachedRates.first { $0.code == code.uppercased() }?.rate
    }

    static func allTaxRates() -> [TaxRateInfo] {
        cachedRates
    }
}
