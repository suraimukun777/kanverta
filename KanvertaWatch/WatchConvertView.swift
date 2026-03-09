import SwiftUI
import Combine
import WatchKit

// MARK: - WatchConvertView

struct WatchConvertView: View {
    @EnvironmentObject private var sessionManager: WatchSessionManager
    @State private var fromCurrency = "USD"
    @State private var toCurrency = "JPY"
    @State private var amount: Double = 100.0
    @State private var rate: Double?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var crownValue: Double = 100.0

    @State private var showFromPicker = false
    @State private var showToPicker = false

    private let service = WatchCurrencyService()

    // MARK: - Zero-decimal currencies (from SharedConstants)

    private static let zeroDecimalCurrencies = SharedConstants.zeroDecimalCurrencies

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    fromSection
                    swapButton
                    toSection
                    rateLabel
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Kanverta")
            .navigationBarTitleDisplayMode(.inline)
            .task {
                await fetchRate()
            }
            .focusable()
            .digitalCrownRotation(
                $crownValue,
                from: 0,
                through: 999999,
                by: crownStep,
                sensitivity: .medium,
                isContinuous: false,
                isHapticFeedbackEnabled: true
            )
            .onChange(of: crownValue) { _, newValue in
                amount = newValue
            }
            .sheet(isPresented: $showFromPicker) {
                WatchCurrencyPickerView(selectedCurrency: $fromCurrency)
            }
            .sheet(isPresented: $showToPicker) {
                WatchCurrencyPickerView(selectedCurrency: $toCurrency)
            }
            .onChange(of: fromCurrency) { _, _ in
                Task { await fetchRate() }
            }
            .onChange(of: toCurrency) { _, _ in
                Task { await fetchRate() }
            }
            .onReceive(sessionManager.$fromCurrency) { newValue in
                if fromCurrency != newValue {
                    fromCurrency = newValue
                }
            }
            .onReceive(sessionManager.$toCurrency) { newValue in
                if toCurrency != newValue {
                    toCurrency = newValue
                }
            }
        }
    }

    // MARK: - Subviews

    private var fromSection: some View {
        VStack(spacing: 4) {
            Button {
                showFromPicker = true
            } label: {
                let info = WatchCurrencyService.currencyInfo(for: fromCurrency)
                HStack {
                    Text(info.flagEmoji)
                    Text(info.code)
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            Text(formatAmount(amount, currency: fromCurrency))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(.accentColor)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var swapButton: some View {
        Button {
            let temp = fromCurrency
            fromCurrency = toCurrency
            toCurrency = temp
            WKInterfaceDevice.current().play(.click)
            Task { await fetchRate() }
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.body)
                .foregroundStyle(.accentColor)
        }
        .buttonStyle(.plain)
        .frame(width: 36, height: 36)
        .background(.ultraThinMaterial, in: Circle())
    }

    private var toSection: some View {
        VStack(spacing: 4) {
            Button {
                showToPicker = true
            } label: {
                let info = WatchCurrencyService.currencyInfo(for: toCurrency)
                HStack {
                    Text(info.flagEmoji)
                    Text(info.code)
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)

            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .trailing)
            } else {
                Text(convertedAmountText)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(8)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
    }

    private var rateLabel: some View {
        Group {
            if let rate {
                let fromInfo = WatchCurrencyService.currencyInfo(for: fromCurrency)
                let toInfo = WatchCurrencyService.currencyInfo(for: toCurrency)
                Text("1 \(fromInfo.code) = \(formatRate(rate)) \(toInfo.code)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else if let errorMessage {
                Text(errorMessage)
                    .font(.caption2)
                    .foregroundStyle(.red)
            }
        }
    }

    // MARK: - Helpers

    private var crownStep: Double {
        if Self.zeroDecimalCurrencies.contains(fromCurrency) {
            return 100.0
        }
        return 1.0
    }

    private var convertedAmountText: String {
        guard let rate else { return "--" }
        return formatAmount(amount * rate, currency: toCurrency)
    }

    private func formatAmount(_ value: Double, currency: String) -> String {
        if Self.zeroDecimalCurrencies.contains(currency) {
            return String(format: "%.0f", value)
        }
        return String(format: "%.2f", value)
    }

    private func formatRate(_ rate: Double) -> String {
        if rate >= 100 {
            return String(format: "%.2f", rate)
        } else if rate >= 1 {
            return String(format: "%.4f", rate)
        } else {
            return String(format: "%.6f", rate)
        }
    }

    // MARK: - Network

    private func fetchRate() async {
        guard fromCurrency != toCurrency else {
            rate = 1.0
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let rates = try await service.fetchRates(base: fromCurrency)
            if let fetchedRate = rates[toCurrency] {
                rate = fetchedRate
                WKInterfaceDevice.current().play(.success)
            } else {
                errorMessage = String(localized: "watch.error.rateUnavailable")
                WKInterfaceDevice.current().play(.failure)
            }
        } catch {
            errorMessage = String(localized: "watch.error.connectionError")
            WKInterfaceDevice.current().play(.failure)
        }

        isLoading = false
    }
}

// MARK: - Preview

#Preview {
    WatchConvertView()
        .environmentObject(WatchSessionManager.shared)
}
