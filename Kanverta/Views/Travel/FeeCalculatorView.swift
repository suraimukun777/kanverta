import SwiftUI

struct FeeCalculatorView: View {
    @State private var amountText = ""
    @State private var feePercent: Double = 3.0
    @State private var selectedCountryCode = Locale.current.region?.identifier ?? "US"

    private var amount: Double {
        Double(amountText) ?? 0
    }

    private var feeAmount: Double {
        amount * feePercent / 100
    }

    private var amountAfterFee: Double {
        amount - feeAmount
    }

    private var currencyCode: String {
        Locale.currencyCode(forRegionCode: selectedCountryCode)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                amountInputSection
                countrySection
                feeRateSection
                if amount > 0 {
                    resultSection
                }
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "travel.feeCalculator"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Amount Input

    private var amountInputSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "travel.fee.amount"), systemImage: "dollarsign.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(amount > 0 ? formatCurrency(amount) : zeroCurrency)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(amount > 0 ? Color.primary : Color.secondary.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: amountText)

                NumberPadView(text: $amountText)
            }
            .padding(20)
        }
    }

    // MARK: - Country Picker

    private var countrySection: some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(String(localized: "travel.fee.country"), systemImage: "globe")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Picker(String(localized: "travel.fee.country"), selection: $selectedCountryCode) {
                    Section(String(localized: "region.popular")) {
                        ForEach(Self.popularCountries, id: \.code) { country in
                            Text("\(country.flag) \(country.name)")
                                .tag(country.code)
                        }
                    }
                    Section(String(localized: "region.other")) {
                        ForEach(Self.countries, id: \.code) { country in
                            Text("\(country.flag) \(country.name)")
                                .tag(country.code)
                        }
                    }
                }
                .pickerStyle(.menu)
                .tint(Color.kanvertaAmber)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20)
        }
    }

    // MARK: - Fee Rate

    private var feeRateSection: some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(String(localized: "travel.fee.rate"), systemImage: "percent")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("\(String(format: "%.1f", feePercent))%")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.kanvertaAmber)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: feePercent)

                HStack(spacing: 8) {
                    ForEach([1.5, 2.0, 3.0, 5.0], id: \.self) { pct in
                        Button {
                            feePercent = pct
                            HapticManager.play(.light)
                        } label: {
                            Text("\(String(format: "%.1f", pct))%")
                                .font(.subheadline.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(feePercent == pct ? .white : Color.kanvertaAmber)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 10)
                                        .fill(feePercent == pct
                                              ? Color.kanvertaAmber
                                              : Color.kanvertaAmber.opacity(0.12))
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }

                Slider(value: $feePercent, in: 0...10, step: 0.1) {
                    Text(String(localized: "travel.fee.rate"))
                } minimumValueLabel: {
                    Text("0%").font(.caption2).foregroundStyle(.secondary)
                } maximumValueLabel: {
                    Text("10%").font(.caption2).foregroundStyle(.secondary)
                }
                .tint(Color.kanvertaAmber)
            }
            .padding(20)
        }
    }

    // MARK: - Result

    private var resultSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "travel.fee.summary"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.kanvertaAmber)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack {
                    Text(String(localized: "travel.fee.deducted"))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("- \(formatCurrency(feeAmount))")
                        .font(.body.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Color.kanvertaError)
                }

                Divider()

                HStack {
                    Text(String(localized: "travel.fee.result"))
                        .font(.headline)
                    Spacer()
                    Text(formatCurrency(amountAfterFee))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color.kanvertaAmber)
                }
                .contentTransition(.numericText())
                .animation(.snappy, value: amountAfterFee)
            }
            .padding(20)
        }
    }

    // MARK: - Helpers

    private func formatCurrency(_ value: Double) -> String {
        Self.currencyFormatter.currencyCode = currencyCode
        return Self.currencyFormatter.string(from: NSNumber(value: value)) ?? zeroCurrency
    }

    private var zeroCurrency: String {
        Self.currencyFormatter.currencyCode = currencyCode
        return Self.currencyFormatter.string(from: NSNumber(value: 0)) ?? "$0.00"
    }

    private static let currencyFormatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .currency
        return f
    }()

    // MARK: - Country Data

    private struct CountryItem: Identifiable {
        let code: String
        let name: String
        let flag: String
        var id: String { code }
    }

    private static let popularCodes = ["US", "JP", "GB", "EU", "CN", "KR", "AU", "CA", "CH", "TH", "TW", "SG"]

    private static let popularCountries: [CountryItem] = {
        popularCodes.compactMap { code in
            guard let name = Locale.current.localizedString(forRegionCode: code) else { return nil }
            let base: UInt32 = 127397
            let flag = code.uppercased().unicodeScalars.compactMap {
                UnicodeScalar(base + $0.value).map(String.init)
            }.joined()
            return CountryItem(code: code, name: name, flag: flag)
        }
    }()

    private static let countries: [CountryItem] = {
        let codes = Locale.Region.isoRegions.map(\.identifier)
        return codes.compactMap { code in
            guard code.count == 2,
                  let name = Locale.current.localizedString(forRegionCode: code) else { return nil }
            let base: UInt32 = 127397
            let flag = code.uppercased().unicodeScalars.compactMap {
                UnicodeScalar(base + $0.value).map(String.init)
            }.joined()
            return CountryItem(code: code, name: name, flag: flag)
        }.sorted { $0.name < $1.name }
    }()
}

#Preview {
    NavigationStack {
        FeeCalculatorView()
    }
}
