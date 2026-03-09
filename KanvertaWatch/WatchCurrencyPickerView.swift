import SwiftUI

// MARK: - WatchCurrencyPickerView

struct WatchCurrencyPickerView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCurrency: String

    var body: some View {
        NavigationStack {
            List {
                ForEach(WatchCurrencyService.popularCurrencies) { currency in
                    Button {
                        selectedCurrency = currency.code
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            Text(currency.flagEmoji)
                                .font(.title3)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(currency.code)
                                    .font(.headline)
                                Text(currency.name)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }

                            Spacer()

                            if currency.code == selectedCurrency {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(.accentColor)
                                    .font(.caption)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Currency")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}

// MARK: - Preview

#Preview {
    WatchCurrencyPickerView(selectedCurrency: .constant("USD"))
}
