import ActivityKit
import Foundation
import SwiftData
import OSLog
import WidgetKit

@MainActor
@Observable
final class ConvertViewModel {

    // MARK: - Live Activity

    let liveActivityService = LiveActivityService()

    // MARK: - State

    var fromCurrency: String = "USD" {
        didSet {
            guard !isBatchUpdate, fromCurrency != oldValue else { return }
            persistCurrencyPair()
            scheduleConversion()
        }
    }
    var toCurrency: String = "JPY" {
        didSet {
            guard !isBatchUpdate, toCurrency != oldValue else { return }
            persistCurrencyPair()
            scheduleConversion()
        }
    }
    var inputAmount: String = "" {
        didSet {
            guard !isBatchUpdate, inputAmount != oldValue else { return }
            if !isValidInput(inputAmount) {
                inputAmount = oldValue
                return
            }
            scheduleConversion()
        }
    }

    private(set) var convertedAmount: Double?
    private(set) var rate: Double?
    var isLoading = false
    var errorMessage: String?
    var isOffline = false
    var lastUpdated: Date?

    // MARK: - GPS Detection

    private(set) var gpsDetectedCurrency: String?

    /// Currency proposed to the user, awaiting accept or dismiss.
    private(set) var suggestedCurrency: String?
    /// Country the pending suggestion came from.
    private(set) var suggestedCountryCode: String?

    // MARK: - Context (set from View layer)

    var modelContext: ModelContext?

    // MARK: - Private

    private let service: CurrencyServiceProtocol
    private let stateStore: ConversionStateStoring
    private var conversionTask: Task<Void, Never>?
    private let logger = Logger.conversion
    private var isBatchUpdate = false

    // Duplicate prevention
    private var lastSavedFrom: String = ""
    private var lastSavedTo: String = ""
    private var lastSavedAmount: Double = 0

    // MARK: - Init

    init(
        modelContainer: ModelContainer,
        stateStore: ConversionStateStoring = UserDefaultsConversionStateStore()
    ) {
        self.service = DIContainer.shared.resolveOptional(CurrencyServiceProtocol.self)
            ?? CurrencyService(modelContainer: modelContainer)
        self.stateStore = stateStore
        restoreCurrencyPair()
    }

    init(
        service: CurrencyServiceProtocol,
        stateStore: ConversionStateStoring = UserDefaultsConversionStateStore()
    ) {
        self.service = service
        self.stateStore = stateStore
        restoreCurrencyPair()
    }

    /// Restores the last-used pair, or derives a sensible default on first launch.
    ///
    /// This runs after `service`/`stateStore` are assigned, i.e. after
    /// `self` is fully initialized, so the `fromCurrency` / `toCurrency`
    /// property observers *do* fire here when the restored value differs
    /// from the compiled-in default. `isBatchUpdate` suppresses that,
    /// mirroring `batchUpdate()` below, so restoration never schedules a
    /// debounced conversion. The launch-time rate fetch is
    /// `fetchInitialRate()`, called from `ConvertScreen`.
    private func restoreCurrencyPair() {
        isBatchUpdate = true
        defer { isBatchUpdate = false }

        if let pair = stateStore.lastCurrencyPair {
            fromCurrency = pair.from
            toCurrency = pair.to
            return
        }

        // First launch: convert a foreign currency into the device's home currency.
        let region = Locale.current.region?.identifier ?? "US"
        let home = Locale.currencyCode(forRegionCode: region)
        toCurrency = home
        fromCurrency = (home == "USD") ? "EUR" : "USD"
    }

    // MARK: - Cached Formatters

    private static let relativeDateFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()

    // MARK: - Computed Properties

    var formattedResult: String {
        guard let amount = convertedAmount else { return "0" }
        return NumberFormattingHelper.formatAmount(amount, currencyCode: toCurrency)
    }

    var formattedInput: String {
        NumberFormattingHelper.formatInputDisplay(inputAmount)
    }

    var rateDescription: String? {
        guard let rate else { return nil }
        return "1 \(fromCurrency) = \(NumberFormattingHelper.formatRate(rate)) \(toCurrency)"
    }

    var lastUpdatedDescription: String? {
        guard let date = lastUpdated else { return nil }
        return Self.relativeDateFormatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - Batch Update

    /// Update multiple properties at once without triggering multiple conversions.
    func batchUpdate(from: String? = nil, to: String? = nil, amount: String? = nil) {
        isBatchUpdate = true
        if let from { fromCurrency = from }
        if let to { toCurrency = to }
        if let amount { inputAmount = amount }
        isBatchUpdate = false
        persistCurrencyPair()
        scheduleConversion()
    }

    // MARK: - Initial Rate Fetch

    /// Fetch the rate on launch without requiring user input.
    func fetchInitialRate() async {
        guard rate == nil else { return }
        if fromCurrency == toCurrency {
            rate = 1.0
            return
        }
        isLoading = true
        do {
            let rates = try await service.fetchLatestRates(base: fromCurrency)
            if let r = rates[toCurrency], r.isFinite, r > 0 {
                rate = r
                isOffline = service.isOffline
                lastUpdated = service.lastUpdated
            }
        } catch {
            logger.error("Initial rate fetch failed: \(error.localizedDescription)")
        }
        isLoading = false
    }

    // MARK: - Actions

    func convert() async {
        let text = inputAmount.trimmingCharacters(in: .whitespaces)
        guard let amount = Double(text), amount > 0 else {
            convertedAmount = nil
            rate = nil
            isLoading = false
            return
        }

        // Same currency -> identity conversion
        if fromCurrency == toCurrency {
            convertedAmount = amount
            rate = 1.0
            isLoading = false
            return
        }

        isLoading = true
        errorMessage = nil

        do {
            let previousRate = rate
            let result = try await service.convert(
                amount: amount, from: fromCurrency, to: toCurrency
            )
            convertedAmount = result.toAmount
            rate = result.rate
            isOffline = service.isOffline
            lastUpdated = service.lastUpdated
            autoSaveToHistory(amount: amount)
            WidgetDataService.saveConversion(
                from: fromCurrency,
                to: toCurrency,
                rate: result.rate,
                previousRate: previousRate
            )
            WidgetCenter.shared.reloadAllTimelines()
            if liveActivityService.isTracking {
                await liveActivityService.updateTracking(rate: result.rate, previousRate: previousRate)
            }
        } catch {
            logger.error("Conversion error: \(error.localizedDescription)")
            errorMessage = error.localizedDescription
            convertedAmount = nil
        }

        isLoading = false
    }

    func swapCurrencies() {
        conversionTask?.cancel()
        conversionTask = nil

        let prevFrom = fromCurrency
        let prevTo = toCurrency
        let prevInput = Double(inputAmount)
        let prevConverted = convertedAmount
        let prevRate = rate

        isBatchUpdate = true
        fromCurrency = prevTo
        toCurrency = prevFrom

        // Optimistic update using inverse rate
        if let prevConverted, let prevRate, prevRate > 0 {
            inputAmount = NumberFormattingHelper.formatRawAmount(prevConverted, currencyCode: prevTo)
            rate = 1.0 / prevRate
            convertedAmount = prevInput
        }

        isBatchUpdate = false
        persistCurrencyPair()
        scheduleConversion()
    }

    func saveToHistory(context: ModelContext) {
        guard let amount = Double(inputAmount),
              let converted = convertedAmount else { return }
        persistHistory(amount: amount, converted: converted, context: context)
    }

    // MARK: - GPS Currency Suggestion

    /// Evaluates a GPS reading and raises a suggestion at most once per country.
    ///
    /// The currency is never switched automatically — the user decides via
    /// `acceptSuggestion()` or `dismissSuggestion()`.
    func evaluateGPSDetection(countryCode: String, currencyCode: String) {
        gpsDetectedCurrency = currencyCode

        guard countryCode != stateStore.lastSuggestedCountryCode else { return }
        guard currencyCode != toCurrency, currencyCode != fromCurrency else { return }

        suggestedCountryCode = countryCode
        suggestedCurrency = currencyCode
    }

    /// Applies the pending suggestion and stops proposing for that country.
    func acceptSuggestion() {
        guard let currency = suggestedCurrency else { return }
        finishSuggestion()
        toCurrency = currency
    }

    /// Discards the pending suggestion and stops proposing for that country.
    func dismissSuggestion() {
        finishSuggestion()
    }

    private func finishSuggestion() {
        if let country = suggestedCountryCode {
            stateStore.lastSuggestedCountryCode = country
        }
        suggestedCurrency = nil
        suggestedCountryCode = nil
    }

    // MARK: - Input Validation

    private static let allowedInputCharacters = CharacterSet(charactersIn: "0123456789.")

    private func isValidInput(_ text: String) -> Bool {
        if text.isEmpty { return true }
        if text.count > AppConstants.Limits.maxInputLength { return false }
        guard text.unicodeScalars.allSatisfy({ Self.allowedInputCharacters.contains($0) }) else { return false }
        let dotCount = text.filter { $0 == "." }.count
        if dotCount > 1 { return false }
        return true
    }

    // MARK: - Private Helpers

    private func autoSaveToHistory(amount: Double) {
        guard let context = modelContext,
              let converted = convertedAmount else { return }

        // Skip duplicate
        if fromCurrency == lastSavedFrom &&
           toCurrency == lastSavedTo &&
           amount == lastSavedAmount { return }

        persistHistory(amount: amount, converted: converted, context: context)
        lastSavedFrom = fromCurrency
        lastSavedTo = toCurrency
        lastSavedAmount = amount
    }

    /// Persists the pair only once it is settled, never mid-update.
    private func persistCurrencyPair() {
        guard fromCurrency != toCurrency else { return }
        stateStore.lastCurrencyPair = CurrencyPair(from: fromCurrency, to: toCurrency)
    }

    private func persistHistory(amount: Double, converted: Double, context: ModelContext) {
        let entry = ConversionHistory(
            categoryKey: "currency",
            from: fromCurrency,
            to: toCurrency,
            fromValue: amount,
            toValue: converted,
            exchangeRate: rate,
            source: .manual
        )
        do {
            context.insert(entry)
            try context.save()
            logger.info("Saved: \(amount) \(self.fromCurrency) -> \(converted) \(self.toCurrency)")
        } catch {
            logger.error("Failed to save history: \(error.localizedDescription)")
        }
    }

    private func scheduleConversion() {
        conversionTask?.cancel()
        conversionTask = nil
        errorMessage = nil
        let task = Task {
            try? await Task.sleep(for: .milliseconds(AppConstants.Timing.conversionDebounceMilliseconds))
            guard !Task.isCancelled else { return }
            await convert()
        }
        conversionTask = task
    }

}
