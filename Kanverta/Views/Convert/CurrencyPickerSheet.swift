import SwiftUI

struct CurrencyPickerSheet: View {
    let selectedCode: String
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(filteredRegions, id: \.name) { region in
                    Section(region.name) {
                        ForEach(region.currencies) { currency in
                            Button {
                                HapticManager.play(.selection)
                                onSelect(currency.code)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Text(currency.flagEmoji)
                                        .font(.title3)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(currency.code)
                                            .font(.headline)
                                            .foregroundStyle(.primary)
                                        Text(currency.name)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }

                                    Spacer()

                                    if currency.code == selectedCode {
                                        Image(systemName: "checkmark")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(Color.kanvertaAccent)
                                    }
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: String(localized: "search.currencies"))
            .navigationTitle(String(localized: "nav.selectCurrency"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "button.cancel")) { dismiss() }
                }
            }
        }
    }

    // MARK: - Filtered Data

    private var filteredRegions: [(name: String, currencies: [CurrencyInfo])] {
        let map = CurrencyService.currencyByCode

        return CurrencyService.currencyRegions.compactMap { region in
            let currencies = region.codes.compactMap { map[$0] }
                .filter { currency in
                    guard !searchText.isEmpty else { return true }
                    if currency.code.localizedCaseInsensitiveContains(searchText)
                        || currency.name.localizedCaseInsensitiveContains(searchText) {
                        return true
                    }
                    // ロケールの言語でフォーマットされた通貨名でも検索可能にする
                    if let localizedName = Locale.current.localizedString(forCurrencyCode: currency.code),
                       localizedName.localizedCaseInsensitiveContains(searchText) {
                        return true
                    }
                    return false
                }
            return currencies.isEmpty ? nil : (region.name, currencies)
        }
    }
}
