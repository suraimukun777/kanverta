import SwiftUI

struct TaxCalculatorView: View {
    @State private var amountText = ""
    @State private var selectedCountryCode = Locale.current.region?.identifier ?? "US"
    @State private var customRate: Double = 10
    @State private var useCustomRate = false
    @State private var isExtractMode = false

    private var taxRates: [TaxRateInfo] {
        TaxCalculatorService.allTaxRates()
    }

    private var selectedTaxInfo: TaxRateInfo? {
        taxRates.first { $0.code == selectedCountryCode }
    }

    private var activeRate: Double {
        useCustomRate ? customRate : (selectedTaxInfo?.rate ?? 0)
    }

    private var amount: Double {
        Double(amountText) ?? 0
    }

    private var result: TaxResult? {
        guard amount > 0 else { return nil }
        if isExtractMode {
            return TaxCalculatorService.removeTax(amountWithTax: amount, rate: activeRate)
        } else {
            return TaxCalculatorService.addTax(amount: amount, rate: activeRate)
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                amountInputSection
                countrySection
                modeToggleSection
                if let result {
                    resultSection(result)
                }
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "nav.taxCalculator"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedCountryCode) { _, _ in
            if let info = selectedTaxInfo {
                if !useCustomRate {
                    customRate = info.rate
                }
            } else {
                useCustomRate = true
            }
        }
    }

    // MARK: - Amount Input

    private var amountInputSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(isExtractMode ? String(localized: "tax.totalInclusive") : String(localized: "tax.amountBeforeTax"),
                      systemImage: "dollarsign.circle")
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
                HStack {
                    Label(String(localized: "tax.countryRegion"), systemImage: "globe")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Toggle(String(localized: "tip.custom"), isOn: $useCustomRate)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(Color.kanvertaTeal)
                    Text(String(localized: "tip.custom"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !useCustomRate {
                    Picker(String(localized: "tax.countryRegion"), selection: $selectedCountryCode) {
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
                    .tint(Color.kanvertaTeal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    VStack(spacing: 8) {
                        Text("\(formatRate(customRate))%")
                            .font(.system(size: 28, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Color.kanvertaTeal)

                        Slider(value: $customRate, in: 0...50, step: 0.5) {
                            Text(String(localized: "slider.rate"))
                        } minimumValueLabel: {
                            Text(String(localized: "slider.min")).font(.caption2).foregroundStyle(.secondary)
                        } maximumValueLabel: {
                            Text(String(localized: "slider.max")).font(.caption2).foregroundStyle(.secondary)
                        }
                        .tint(Color.kanvertaTeal)
                    }
                }
            }
            .padding(20)
        }
    }

    // MARK: - Mode Toggle

    private var modeToggleSection: some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(String(localized: "tax.calculationMode"), systemImage: "arrow.left.arrow.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Picker(String(localized: "tax.calculationMode"), selection: $isExtractMode) {
                    Text(String(localized: "tax.addTax")).tag(false)
                    Text(String(localized: "tax.extractTax")).tag(true)
                }
                .pickerStyle(.segmented)
            }
            .padding(20)
        }
    }

    // MARK: - Result

    private func resultSection(_ result: TaxResult) -> some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "tax.summary"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.kanvertaTeal)
                    .frame(maxWidth: .infinity, alignment: .leading)

                resultRow(label: String(localized: "tax.baseAmount"), value: result.originalAmount)
                resultRow(label: String(localized: "tax.taxRate \(formatRate(result.taxRate))%"), value: result.taxAmount)

                Divider()

                HStack {
                    Text(String(localized: "tax.total"))
                        .font(.headline)
                    Spacer()
                    Text(formatCurrency(result.totalAmount))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color.kanvertaTeal)
                }
                .contentTransition(.numericText())
                .animation(.snappy, value: result.totalAmount)
            }
            .padding(20)
        }
    }

    // MARK: - Helpers

    private func resultRow(label: String, value: Double) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(formatCurrency(value))
                .font(.body.weight(.semibold).monospacedDigit())
        }
    }

    private var currencyCode: String {
        Locale.currencyCode(forRegionCode: selectedCountryCode)
    }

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

    private func formatRate(_ rate: Double) -> String {
        rate.truncatingRemainder(dividingBy: 1) == 0
            ? String(format: "%.0f", rate)
            : String(format: "%.1f", rate)
    }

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
        TaxCalculatorView()
    }
}
