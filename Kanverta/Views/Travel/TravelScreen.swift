import SwiftUI

struct TravelScreen: View {
    var sharedConversion: SharedConversionState

    private let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    headerSection

                    if !sharedConversion.amount.isEmpty, let converted = sharedConversion.convertedAmount {
                        sharedConversionCard(converted: converted)
                    }

                    LazyVGrid(columns: columns, spacing: 16) {
                        NavigationLink(destination: TipCalculatorView()) {
                            toolCard(
                                title: String(localized: "travel.tipCalculator"),
                                subtitle: String(localized: "travel.tipSubtitle"),
                                icon: "fork.knife",
                                color: .kanvertaAccent
                            )
                        }
                        .accessibilityIdentifier("travelTip")

                        NavigationLink(destination: TaxCalculatorView()) {
                            toolCard(
                                title: String(localized: "travel.taxCalculator"),
                                subtitle: String(localized: "travel.taxSubtitle"),
                                icon: "percent",
                                color: .kanvertaTeal
                            )
                        }
                        .accessibilityIdentifier("travelTax")

                        NavigationLink(destination: BillSplitView()) {
                            toolCard(
                                title: String(localized: "travel.billSplit"),
                                subtitle: String(localized: "travel.billSubtitle"),
                                icon: "person.2.fill",
                                color: .kanvertaPurple
                            )
                        }
                        .accessibilityIdentifier("travelBillSplit")

                        NavigationLink(destination: FeeCalculatorView()) {
                            toolCard(
                                title: String(localized: "travel.feeCalculator"),
                                subtitle: String(localized: "travel.feeSubtitle"),
                                icon: "banknote",
                                color: .kanvertaAmber
                            )
                        }
                        .accessibilityIdentifier("travelFee")
                    }
                }
                .padding(20)
            }
            .navigationTitle(String(localized: "tab.travel"))
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(String(localized: "travel.toolkit"))
                .font(.title2.weight(.bold))
            Text(String(localized: "travel.toolkitSubtitle"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Tool Card

    private func toolCard(title: String, subtitle: String, icon: String, color: Color) -> some View {
        GlassCard {
            VStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(color.opacity(0.15))
                        .frame(width: 52, height: 52)
                    Image(systemName: icon)
                        .font(.title2)
                        .foregroundStyle(color)
                }

                VStack(spacing: 4) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 20)
            .padding(.horizontal, 12)
        }
    }
    // MARK: - Shared Conversion Card

    private func sharedConversionCard(converted: Double) -> some View {
        GlassCard {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption)
                        .foregroundStyle(Color.kanvertaAccent)
                    Text(String(localized: "travel.currentConversion"))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                HStack {
                    let fromInfo = CurrencyService.currencyInfo(for: sharedConversion.fromCurrency)
                    let toInfo = CurrencyService.currencyInfo(for: sharedConversion.toCurrency)
                    Text("\(fromInfo.flagEmoji) \(sharedConversion.amount) \(sharedConversion.fromCurrency)")
                        .font(.subheadline.weight(.semibold))
                    Image(systemName: "arrow.right")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Text("\(toInfo.flagEmoji) \(NumberFormattingHelper.formatAmount(converted, currencyCode: sharedConversion.toCurrency)) \(sharedConversion.toCurrency)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.kanvertaAccent)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }
}

#Preview {
    TravelScreen(sharedConversion: SharedConversionState())
}
