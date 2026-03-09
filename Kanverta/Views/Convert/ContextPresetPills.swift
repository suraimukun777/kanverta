import SwiftUI

struct ContextPresetPills: View {
    @Binding var inputAmount: String
    let currency: String

    private var presets: [Int] {
        let highValueCurrencies = ["JPY", "KRW", "VND", "IDR", "HUF", "CLP", "COP"]
        if highValueCurrencies.contains(currency) {
            return [100, 1000, 5000, 10000, 50000]
        } else {
            return [1, 10, 50, 100, 500, 1000]
        }
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.self) { amount in
                    Button {
                        if isSelected(amount) {
                            inputAmount = ""
                        } else {
                            inputAmount = "\(amount)"
                        }
                    } label: {
                        Text(formatPreset(amount))
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(
                                Capsule()
                                    .fill(isSelected(amount) ? Color.kanvertaAccent : Color(.systemGray5))
                            )
                            .foregroundStyle(isSelected(amount) ? .white : .primary)
                            .overlay(
                                isSelected(amount)
                                    ? Capsule().strokeBorder(Color.kanvertaAccent, lineWidth: 2)
                                    : nil
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(amount) \(currency)")
                    .accessibilityAddTraits(isSelected(amount) ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private func isSelected(_ amount: Int) -> Bool {
        inputAmount == "\(amount)"
    }

    private func formatPreset(_ amount: Int) -> String {
        if amount >= 10000 {
            return "\(amount / 1000)K"
        } else if amount >= 1000 {
            let formatted = NumberFormatter.localizedString(from: NSNumber(value: amount), number: .decimal)
            return formatted
        }
        return "\(amount)"
    }
}
