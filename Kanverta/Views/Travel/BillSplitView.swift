import SwiftUI

struct BillSplitView: View {
    @State private var billText = ""
    @State private var numberOfPeople = 2
    @State private var tipPercent: Double = 15
    @State private var includeTip = true
    @State private var selectedCountryCode = Locale.current.region?.identifier ?? "US"

    private var billAmount: Double {
        Double(billText) ?? 0
    }

    private var result: BillSplitResult {
        BillSplitService.splitBill(
            totalAmount: billAmount,
            people: numberOfPeople,
            tipPercent: includeTip ? tipPercent : 0
        )
    }

    private var currencyCode: String {
        Locale.currencyCode(forRegionCode: selectedCountryCode)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                billInputSection
                countrySection
                peopleSection
                tipSection
                if billAmount > 0 {
                    resultSection
                }
            }
            .padding(20)
        }
        .navigationTitle(String(localized: "nav.billSplit"))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Bill Input

    private var billInputSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "bill.totalBill"), systemImage: "receipt")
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
                Label(String(localized: "bill.country"), systemImage: "globe")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Picker(String(localized: "bill.country"), selection: $selectedCountryCode) {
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
                .tint(Color.kanvertaPurple)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(20)
        }
    }

    // MARK: - People

    private var peopleSection: some View {
        GlassCard {
            VStack(spacing: 12) {
                Label(String(localized: "bill.numberOfPeople"), systemImage: "person.2.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 20) {
                    Button {
                        if numberOfPeople > 2 {
                            numberOfPeople -= 1
                            HapticManager.play(.light)
                        }
                    } label: {
                        Image(systemName: "minus.circle.fill")
                            .font(.title)
                            .foregroundStyle(numberOfPeople > 2 ? Color.kanvertaPurple : Color.secondary.opacity(0.3))
                    }
                    .disabled(numberOfPeople <= 2)

                    TextField("", value: $numberOfPeople, format: .number)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 60)
                        .multilineTextAlignment(.center)
                        .keyboardType(.numberPad)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.kanvertaPurple)
                        .onChange(of: numberOfPeople) { _, newValue in
                            if newValue < 2 { numberOfPeople = 2 }
                            if newValue > 20 { numberOfPeople = 20 }
                        }

                    Button {
                        if numberOfPeople < 20 {
                            numberOfPeople += 1
                            HapticManager.play(.light)
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.title)
                            .foregroundStyle(numberOfPeople < 20 ? Color.kanvertaPurple : Color.secondary.opacity(0.3))
                    }
                    .disabled(numberOfPeople >= 20)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }

    // MARK: - Tip

    private var tipSection: some View {
        GlassCard {
            VStack(spacing: 12) {
                HStack {
                    Label(String(localized: "bill.addTip"), systemImage: "hand.thumbsup.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Spacer()

                    Toggle(String(localized: "bill.includeTip"), isOn: $includeTip)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .tint(Color.kanvertaPurple)
                }

                if includeTip {
                    Text("\(Int(tipPercent))%")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.kanvertaPurple)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: tipPercent)

                    HStack(spacing: 8) {
                        ForEach([10, 15, 18, 20], id: \.self) { pct in
                            quickTipButton(pct)
                        }
                    }

                    Slider(value: $tipPercent, in: 0...50, step: 1) {
                        Text(String(localized: "slider.tipPercent"))
                    } minimumValueLabel: {
                        Text(String(localized: "slider.min")).font(.caption2).foregroundStyle(.secondary)
                    } maximumValueLabel: {
                        Text(String(localized: "slider.max")).font(.caption2).foregroundStyle(.secondary)
                    }
                    .tint(Color.kanvertaPurple)
                }
            }
            .padding(20)
        }
    }

    // MARK: - Result

    private var resultSection: some View {
        GlassCard {
            VStack(spacing: 16) {
                Label(String(localized: "bill.splitSummary"), systemImage: "checkmark.seal.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.kanvertaPurple)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if includeTip {
                    resultRow(label: String(localized: "bill.subtotal"), value: billAmount)
                    resultRow(label: String(localized: "bill.tip \(Int(tipPercent))%"), value: result.tipTotal)

                    Divider()

                    resultRow(label: String(localized: "bill.totalWithTip"), value: result.totalWithTip)
                }

                Divider()

                VStack(spacing: 6) {
                    Text(String(localized: "bill.perPerson"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(formatCurrency(result.perPerson))
                        .font(.system(size: 36, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Color.kanvertaPurple)
                        .contentTransition(.numericText())
                        .animation(.snappy, value: result.perPerson)

                    if includeTip && result.tipPerPerson > 0 {
                        Text(String(localized: "bill.tipEach \(formatCurrency(result.tipPerPerson))"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(20)
        }
    }

    // MARK: - Helpers

    private func quickTipButton(_ percent: Int) -> some View {
        Button {
            tipPercent = Double(percent)
            HapticManager.play(.light)
        } label: {
            Text("\(percent)%")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(Int(tipPercent) == percent ? .white : Color.kanvertaPurple)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Int(tipPercent) == percent
                              ? Color.kanvertaPurple
                              : Color.kanvertaPurple.opacity(0.12))
                )
        }
        .buttonStyle(.plain)
    }

    private func resultRow(label: String, value: Double) -> some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(formatCurrency(value))
                .font(.body.weight(.semibold).monospacedDigit())
        }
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
        BillSplitView()
    }
}
