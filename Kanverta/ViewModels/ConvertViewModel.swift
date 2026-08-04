import Foundation
import SwiftData
import OSLog
import WidgetKit

@MainActor
@Observable
final class ConvertViewModel {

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
    /// The value a formula evaluates to. nil when the input is a plain number
    /// or the expression is still unfinished.
    private(set) var formulaSubtotal: Double?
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

    /// Restores the last-used pair, or derives a sensible default on first
    /// launch or when the saved pair no longer resolves.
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

        // A3 (M9): don't trust the stored pair blindly. If either code was
        // later removed from CurrencyData.json, restoring it would strand
        // the user on an unresolvable pair every launch with no way out.
        if let pair = stateStore.lastCurrencyPair,
           CurrencyService.currencyByCode[pair.from] != nil,
           CurrencyService.currencyByCode[pair.to] != nil {
            fromCurrency = pair.from
            toCurrency = pair.to
            return
        }

        // First launch, or a stored pair that no longer resolves: convert a
        // foreign currency into the device's home currency.
        let region = Locale.current.region?.identifier ?? "US"
        let fallback = Self.regionFallbackPair(region: region)
        fromCurrency = fallback.from
        toCurrency = fallback.to
    }

    /// Derives a first-launch/fallback currency pair from a region code.
    ///
    /// Takes `region` explicitly rather than reading `Locale.current`
    /// inline (A5/M2) so tests can verify both branches — home currency
    /// JPY, home currency USD — deterministically, without depending on
    /// the simulator's locale.
    static func regionFallbackPair(region: String) -> CurrencyPair {
        let home = Locale.currencyCode(forRegionCode: region)
        let from = (home == "USD") ? "EUR" : "USD"
        return CurrencyPair(from: from, to: home)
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
        // With a formula the big slot shows what it evaluates to; the raw
        // expression appears on its own line above.
        if let subtotal = formulaSubtotal {
            return NumberFormattingHelper.formatAmount(subtotal, currencyCode: fromCurrency)
        }
        return NumberFormattingHelper.formatInputDisplay(inputAmount)
    }

    /// The expression as typed, rewritten for display (`*` becomes `×`).
    /// nil when the input is a plain number, so the formula line stays hidden
    /// during ordinary use.
    var formulaExpression: String? {
        guard FormulaInputRules.containsOperator(inputAmount) else { return nil }
        return FormulaInputRules.displayString(inputAmount)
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

    // MARK: - Rate Fetch

    /// Fetches the rate for the current pair without requiring an input amount.
    ///
    /// Changing the pair with an empty amount must still show the new
    /// pair's rate (A1/I1) — clearing it would blank the rate line until
    /// the user types something. Called both on launch (via
    /// `fetchInitialRate()`) and from `convert()`'s early-return when there
    /// is no valid amount to actually convert.
    ///
    /// C1: the invariant this maintains is that `rate` never holds a value
    /// that was not fetched for the pair currently on screen (the one
    /// derived exception is `swapCurrencies()`'s optimistic `1 / prevRate`,
    /// which is a value computed *from* the just-displayed pair's own
    /// fetch, not a different pair's stale value). The pair is captured at
    /// entry; every path that doesn't end in a confirmed-fresh rate for
    /// *that* pair — a thrown error, a non-finite/non-positive rate, or the
    /// pair having changed underneath this call while it awaited — clears
    /// `rate` rather than leaving whatever was there before mislabeled
    /// under whatever pair is now displayed.
    ///
    /// I-1 (3rd review): that's only half the invariant. The other half —
    /// an overtaken call must not touch state that no longer belongs to
    /// it — was being violated: the pair-mismatch branch and the `catch`
    /// both wrote `rate`/`isOffline`/`lastUpdated` unconditionally, so a
    /// call that lost the race still reached in and erased whatever a
    /// newer, still-relevant call had just written. Concretely,
    /// `fetchInitialRate()`'s `.task` is never cancelled by anything in the
    /// repo, so a slow launch fetch for the restored pair can return
    /// *after* the user already switched pairs and got a correct, fast
    /// rate for the new one — and silently wipe it, seconds later, with no
    /// error shown (the old `errorMessage` guard was pair-checked, but
    /// nothing else was). `isCurrentPair` below is the single guard every
    /// exit now goes through instead of each field getting its own
    /// ad-hoc check.
    ///
    /// `Task.isCancelled` is restored alongside it rather than replaced by
    /// it: this function has two entry points, and only one of them
    /// (`fetchInitialRate()`) is truly cancellation-blind. The other is
    /// `convert()`'s early-return, which runs inside `conversionTask` and
    /// *is* cancellable (by `scheduleConversion()` or `swapCurrencies()`).
    /// Without this guard, cancelling that call mid-flight surfaces its
    /// `URLError.cancelled` as a user-visible error message for a pair
    /// that never actually changed — e.g. typing a digit while the initial
    /// fetch for the same pair is still in flight.
    ///
    /// Also routes through `service.convert(amount: 1, ...)` instead of
    /// calling `fetchLatestRates` directly (I-B): `fetchLatestRates` only
    /// understands fiat, so a pair involving `CurrencyService.specialCodes`
    /// (crypto/metals) silently produced no rate here even though
    /// `convert` already knows how to route those to CoinGecko. `convert`'s
    /// result also carries the pair it was actually computed for, the same
    /// reason `convert()` below uses `result.fromCurrency`/`toCurrency`
    /// instead of re-reading the instance properties.
    func refreshRate() async {
        let capturedFrom = fromCurrency
        let capturedTo = toCurrency

        if capturedFrom == capturedTo {
            rate = 1.0
            isLoading = false
            return
        }

        isLoading = true
        // Only clear the spinner if this call's pair is still the one on
        // screen — an overtaken call's defer must not switch off a spinner
        // a newer, still-relevant call just turned on for a different pair.
        defer { if isCurrentPair(capturedFrom, capturedTo) { isLoading = false } }

        do {
            let result = try await service.convert(amount: 1, from: capturedFrom, to: capturedTo)
            guard !Task.isCancelled else { return }
            guard isCurrentPair(capturedFrom, capturedTo) else {
                // The pair moved on while this awaited. This result belongs
                // to a pair that's no longer displayed — write nothing.
                return
            }
            guard result.rate.isFinite, result.rate > 0 else {
                // This is a bad result, but it *is* for the current pair,
                // so clearing is this call's own state to clear, not
                // someone else's.
                rate = nil
                isOffline = false
                lastUpdated = nil
                return
            }
            rate = result.rate
            isOffline = service.isOffline
            lastUpdated = service.lastUpdated
        } catch {
            logger.error("Rate refresh failed: \(error.localizedDescription)")
            guard !Task.isCancelled else { return }
            // Only attribute the error — and clear rate/isOffline/lastUpdated
            // — if this fetch was actually for the pair still on screen. An
            // abandoned request for a pair the user has since left must
            // leave every one of these fields alone; none of them are its
            // to write anymore.
            guard isCurrentPair(capturedFrom, capturedTo) else { return }
            rate = nil
            isOffline = false
            lastUpdated = nil
            errorMessage = error.localizedDescription
        }
    }

    /// Single guard every exit of `refreshRate()` funnels through (I-1):
    /// one predicate instead of each field getting its own ad-hoc pair
    /// check, so a future edit can't repeat the mistake of applying it to
    /// some fields and forgetting others.
    private func isCurrentPair(_ from: String, _ to: String) -> Bool {
        from == fromCurrency && to == toCurrency
    }

    /// Fetches the rate on launch without requiring user input.
    func fetchInitialRate() async {
        guard rate == nil else { return }
        await refreshRate()
    }

    // MARK: - Actions

    func convert() async {
        let text = inputAmount.trimmingCharacters(in: .whitespaces)
        let amountOrNil = await resolveAmount(text)
        // A2 (Task 4 review): resolveAmount() may have suspended. A task
        // cancelled during that await must not fall through to the
        // early-return below — it would wipe `convertedAmount` and refetch
        // the rate for whatever input the user has since moved past.
        guard !Task.isCancelled else { return }
        guard let amount = amountOrNil, amount > 0 else {
            // A1 (I1): no amount to convert, but the pair's rate should
            // still be visible — refreshRate() fetches it instead of
            // wiping it. Changing currencies with an empty amount (e.g.
            // via the GPS suggestion banner) must not blank the rate line.
            convertedAmount = nil
            await refreshRate()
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
        defer { isLoading = false }

        do {
            let previousRate = rate
            let result = try await service.convert(
                amount: amount, from: fromCurrency, to: toCurrency
            )
            // A2 (I2): if the user changed the pair while this await was in
            // flight, `scheduleConversion()` cancelled the task this is
            // running in. Bail out rather than let a stale result overwrite
            // state for the pair the user is now looking at.
            guard !Task.isCancelled else { return }
            convertedAmount = result.toAmount
            rate = result.rate
            isOffline = service.isOffline
            lastUpdated = service.lastUpdated
            // Use the result's own currency codes, not the (possibly
            // already-changed) instance properties, so an in-flight pair
            // change can never mislabel the recorded history/widget data
            // with a pair that wasn't actually converted.
            autoSaveToHistory(amount: amount, from: result.fromCurrency, to: result.toCurrency)
            WidgetDataService.saveConversion(
                from: result.fromCurrency,
                to: result.toCurrency,
                rate: result.rate,
                previousRate: previousRate
            )
            WidgetCenter.shared.reloadAllTimelines()
        } catch {
            logger.error("Conversion error: \(error.localizedDescription)")
            // Same guard as the success path above, for the same reason: a
            // cancelled/superseded task must not touch state for whatever
            // pair the user has since moved to.
            guard !Task.isCancelled else { return }
            // C1: this failed to produce a rate for the pair just
            // requested, so — same invariant `refreshRate()` enforces —
            // `rate` must not keep showing whatever the previous pair's
            // value was under this pair's label. Before this fix only
            // `convertedAmount` was cleared here, which left the rate line
            // as confidently wrong as the bug `refreshRate()` had.
            errorMessage = error.localizedDescription
            convertedAmount = nil
            rate = nil
        }
    }

    /// Resolves the input to a number, running the formula pipeline only when
    /// the input actually contains an operator.
    ///
    /// A failure here usually means the expression is unfinished ("120+"), which
    /// is not an error worth showing — the user is mid-keystroke. Division by
    /// zero is the exception: the keypad cannot prevent it, the syntax is valid,
    /// and it only fails at evaluation, so it gets a message.
    private func resolveAmount(_ text: String) async -> Double? {
        formulaSubtotal = nil
        guard !text.isEmpty else { return nil }
        guard FormulaInputRules.containsOperator(text) else { return Double(text) }

        do {
            let value = try await FormulaEvaluator.evaluate(text)
            // A2 (Task 4 review): `scheduleConversion()` cancels this task
            // on the next keystroke and clears `errorMessage`. Writes after
            // the await must honor that, or a superseded evaluation
            // resurrects state the user has already typed past.
            guard !Task.isCancelled else { return nil }
            formulaSubtotal = value
            return value
        } catch FormulaError.divisionByZero {
            guard !Task.isCancelled else { return nil }
            // FormulaError.errorDescription is an English literal for logs;
            // the user-facing message must go through the 8-language
            // `error.division.zero` key that AppError already maps.
            errorMessage = AppError.divisionByZero.errorDescription
            return nil
        } catch {
            return nil
        }
    }

    func swapCurrencies() {
        conversionTask?.cancel()
        conversionTask = nil

        let prevFrom = fromCurrency
        let prevTo = toCurrency
        // Formula input can't be parsed as Double, but its evaluated value
        // is exactly what the optimistic update needs (Task 4 review).
        let prevInput = formulaSubtotal ?? Double(inputAmount)
        let prevConverted = convertedAmount
        let prevRate = rate

        isBatchUpdate = true
        fromCurrency = prevTo
        toCurrency = prevFrom

        // Optimistic update using inverse rate. I-2 (3rd review): when
        // there's nothing to invert (empty input at swap time — e.g. the
        // very first swap after launch), this branch used to be skipped
        // with no `else`, leaving `rate` holding the pre-swap pair's value
        // now mislabeled under the swapped from/to. `1 / prevRate` is
        // derived from the pair just displayed, so it's within the
        // invariant refreshRate()'s doc comment describes; the previous
        // pair's raw rate under new labels is not, so it's cleared like
        // every other case where a value isn't confirmed fresh for the
        // pair on screen.
        if let prevConverted, let prevRate, prevRate > 0 {
            inputAmount = NumberFormattingHelper.formatRawAmount(prevConverted, currencyCode: prevTo)
            // The line above rewrote the input to a plain number; a subtotal
            // left standing would keep `formattedInput` showing the old
            // formula's value in the new from-currency until the debounced
            // convert() lands (Task 4 review).
            formulaSubtotal = nil
            rate = 1.0 / prevRate
            convertedAmount = prevInput
        } else {
            // `lastUpdated` and `isOffline` describe the fetch that produced
            // `rate`, and ConvertScreen renders them independently of it.
            // Clearing only `rate` would leave "updated N minutes ago" — or
            // the offline banner — floating where the rate line used to be,
            // describing a value no longer on screen.
            rate = nil
            lastUpdated = nil
            isOffline = false
        }

        isBatchUpdate = false
        persistCurrencyPair()
        scheduleConversion()
    }

    func saveToHistory(context: ModelContext) {
        // Same rule as swapCurrencies(): a formula's evaluated value stands
        // in for the unparseable expression, so manual save doesn't silently
        // no-op where autoSave succeeds (Task 4 review).
        guard let amount = formulaSubtotal ?? Double(inputAmount),
              let converted = convertedAmount else { return }
        persistHistory(amount: amount, converted: converted, from: fromCurrency, to: toCurrency, context: context)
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

    private func isValidInput(_ text: String) -> Bool {
        FormulaInputRules.isValidExpression(text)
    }

    // MARK: - Private Helpers

    private func autoSaveToHistory(amount: Double, from: String, to: String) {
        guard let context = modelContext,
              let converted = convertedAmount else { return }

        // Skip duplicate
        if from == lastSavedFrom &&
           to == lastSavedTo &&
           amount == lastSavedAmount { return }

        persistHistory(amount: amount, converted: converted, from: from, to: to, context: context)
        lastSavedFrom = from
        lastSavedTo = to
        lastSavedAmount = amount
    }

    /// Persists the pair only once it is settled, never mid-update.
    private func persistCurrencyPair() {
        guard fromCurrency != toCurrency else {
            // A4 (M4): a same-currency pair (e.g. USD→USD identity
            // conversion) is a valid session state but not a useful "last
            // pair" to restore on next launch —
            // UserDefaultsConversionStateStore's getter already rejects
            // equal pairs on read, so writing one here would just be
            // silently discarded later. Log it rather than staying silent.
            logger.debug("Not persisting same-currency pair: \(self.fromCurrency)")
            return
        }
        stateStore.lastCurrencyPair = CurrencyPair(from: fromCurrency, to: toCurrency)
    }

    private func persistHistory(amount: Double, converted: Double, from: String, to: String, context: ModelContext) {
        let entry = ConversionHistory(
            categoryKey: "currency",
            from: from,
            to: to,
            fromValue: amount,
            toValue: converted,
            exchangeRate: rate,
            source: .manual
        )
        do {
            context.insert(entry)
            try context.save()
            logger.info("Saved: \(amount) \(from) -> \(converted) \(to)")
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
