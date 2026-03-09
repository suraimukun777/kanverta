import SwiftUI

struct FormulaBarView: View {
    let inputAmount: String
    let rate: Double?
    let fromCurrency: String
    let toCurrency: String
    let result: Double?

    var body: some View {
        if let rate, let inputValue = Double(inputAmount), inputValue > 0, let result {
            let formula = formulaText(input: inputValue, rate: rate, result: result)
            HStack(spacing: 4) {
                Image(systemName: "function")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Text(formula)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel(String(localized: "accessibility.formulaBar \(formula)"))
            .transition(.opacity.combined(with: .scale(scale: 0.95)))
        }
    }

    private func formulaText(input: Double, rate: Double, result: Double) -> String {
        let inputStr = NumberFormattingHelper.formatDecimal(input, maxDecimals: input < 1 ? 6 : 2)
        let rateStr = NumberFormattingHelper.formatRate(rate)
        let resultStr = NumberFormattingHelper.formatDecimal(result, maxDecimals: result < 1 ? 6 : 2)
        return "\(inputStr) \u{00d7} \(rateStr) = \(resultStr)"
    }
}
