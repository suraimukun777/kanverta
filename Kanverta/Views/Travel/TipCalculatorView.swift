import SwiftUI

struct TipCalculatorView: View {
    @State private var billText = ""
    @State private var selectedCountryCode = Locale.current.region?.identifier ?? "US"
    @State private var customTipPercent: Double = 20
    @State private var useCustomTip = false

    private var cultures: [TipCulture] {
        TipCalculatorService.allTipCultures()
    }

    private var selectedCulture: TipCulture? {
        TipCalculatorService.getTipCulture(forCountryCode: selectedCountryCode)
    }

    private var activeTipPercent: Double {
        useCustomTip ? customTipPercent : Double(selectedCulture?.common ?? 0)
    }

    private var billAmount: Double {
        Double(billText) ?? 0
    }

    private var result: TipResult {
        TipCalculatorService.calculateTip(billAmount: billAmount, tipPercentage: activeTipPercent, splitCount: 1)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                billInputSection
                countrySection
                tipSection
                if billAmount > 0 {
                    resultSection
                }
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "nav.tipCalculator"))
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: selectedCountryCode) { _, _ in
            if let culture = selectedCulture {
                if !useCustomTip {
                    customTipPercent = Double(culture.common)
                }
            } else {
                useCustomTip = true
            }
        }
    }

    // MARK: - Bill Input

    private var billInputSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "tip.billAmount"), systemImage: "dollarsign.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(billAmount > 0 ? formatCurrency(billAmount) : zeroCurrency)
                    .font(.system(size: 40, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(billAmount > 0 ? Color.primary : Color.secondary.opacity(0.4))
                    .frame(maxWidth: .infinity)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: billText)

                NumberPadView(text: $billText)
            }
            .padding(20)
        }
    }

    // MARK: - Country Picker

    private var countrySection: some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(String(localized: "tip.country"), systemImage: "globe")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Picker(String(localized: "tip.country"), selection: $selectedCountryCode) {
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
                .tint(Color.kanvertaAccent)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20)
        }
    }

    // MARK: - Tip Slider

    private var tipSection: some View {
        GlassCard {
            VStack(spacing: 12) {
                HStack {
                    Label(String(localized: "tip.tipPercentage"), systemImage: "percent")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Toggle(String(localized: "tip.custom"), isOn: $useCustomTip)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(Color.kanvertaAccent)

                    Text(String(localized: "tip.custom"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text("\(Int(activeTipPercent))%")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.kanvertaAccent)
                    .contentTransition(.numericText())
                    .animation(.snappy, value: activeTipPercent)

                if useCustomTip {
                    Slider(value: $customTipPercent, in: 0...50, step: 1) {
                        Text(String(localized: "slider.tipPercent"))
                    } minimumValueLabel: {
                        Text(String(localized: "slider.min")).font(.caption2).foregroundStyle(.secondary)
                    } maximumValueLabel: {
                        Text(String(localized: "slider.max")).font(.caption2).foregroundStyle(.secondary)
                    }
                    .tint(Color.kanvertaAccent)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Result

    private var resultSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "tip.summary"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.kanvertaAccent)
                    .frame(maxWidth: .infinity, alignment: .leading)

                resultRow(label: String(localized: "tip.tipAmount"), value: result.tipAmount)

                Divider()

                HStack {
                    Text(String(localized: "tip.total"))
                        .font(.headline)
                    Spacer()
                    Text(formatCurrency(result.totalAmount))
                        .font(.title2.weight(.bold).monospacedDigit())
                        .foregroundStyle(Color.kanvertaAccent)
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

    private var zeroCurrency: String {
        Self.currencyFormatter.currencyCode = currencyCode
        return Self.currencyFormatter.string(from: NSNumber(value: 0)) ?? "$0.00"
    }

    private func formatCurrency(_ value: Double) -> String {
        Self.currencyFormatter.currencyCode = currencyCode
        return Self.currencyFormatter.string(from: NSNumber(value: value)) ?? "$0.00"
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
        TipCalculatorView()
    }
}
