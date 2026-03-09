import Foundation

struct TipResult {
    let tipAmount: Double
    let totalAmount: Double
    let perPersonAmount: Double
    let perPersonTip: Double
}

struct TipCulture: Codable, Identifiable {
    let code: String
    let name: String
    let min: Int
    let max: Int
    let common: Int
    let notes: String
    let customary: Bool

    var id: String { code }
}

enum TipCalculatorService {
    static func calculateTip(billAmount: Double, tipPercentage: Double, splitCount: Int) -> TipResult {
        let count = max(splitCount, 1)
        let tipAmount = billAmount * (tipPercentage / 100.0)
        let totalAmount = billAmount + tipAmount
        let perPersonAmount = totalAmount / Double(count)
        let perPersonTip = tipAmount / Double(count)

        return TipResult(
            tipAmount: tipAmount,
            totalAmount: totalAmount,
            perPersonAmount: perPersonAmount,
            perPersonTip: perPersonTip
        )
    }

    private static let cachedCultures: [TipCulture] = {
        guard let url = Bundle.main.url(forResource: "TipCultureData", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let cultures = try? JSONDecoder().decode([TipCulture].self, from: data) else {
            return []
        }
        return cultures
    }()

    static func getTipCulture(forCountryCode code: String) -> TipCulture? {
        cachedCultures.first { $0.code == code.uppercased() }
    }

    static func allTipCultures() -> [TipCulture] {
        cachedCultures
    }
}
