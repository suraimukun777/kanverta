import SwiftUI
import SwiftData

struct ConvertScreen: View {
    @Environment(\.modelContext) private var modelContext
    @State private var viewModel: ConvertViewModel?
    @State private var locationService: LocationService?
    /// Pair from a tapped widget, held until the view model exists (a tap
    /// that launches the app arrives before it is made).
    @State private var widgetPair: (from: String, to: String)?

    var body: some View {
        Group {
            if let viewModel {
                ConvertContent(viewModel: viewModel, locationService: locationService)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task {
            if viewModel == nil {
                let vm = ConvertViewModel(modelContainer: modelContext.container)
                vm.modelContext = modelContext
                viewModel = vm

                let locService = DIContainer.shared.resolveOptional(LocationServiceProtocol.self) as? LocationService
                    ?? LocationService()
                locationService = locService
                locService.requestLocationDetection()

                await vm.fetchInitialRate()
                applyWidgetPair()
            }
        }
        .onOpenURL { url in
            guard let pair = WidgetDeepLink.pair(from: url) else { return }
            widgetPair = pair
            applyWidgetPair()
        }
    }

    private func applyWidgetPair() {
        guard let viewModel, let pair = widgetPair else { return }
        widgetPair = nil
        if pair.from != viewModel.fromCurrency || pair.to != viewModel.toCurrency {
            viewModel.batchUpdate(from: pair.from, to: pair.to)
        }
    }
}

// MARK: - Content

private struct ConvertContent: View {
    @Bindable var viewModel: ConvertViewModel
    var locationService: LocationService?
    @Environment(\.modelContext) private var modelContext
    @Query private var favoriteConversions: [FavoriteConversion]

    @State private var showFromPicker = false
    @State private var showToPicker = false
    @State private var showSettings = false
    @State private var showHistory = false
    @State private var showChart = false
    @State private var showFavorites = false
    @State private var showCamera = false
    @State private var resultScale: CGFloat = 1.0
    @State private var longPressFired = false
    @State private var favoriteToast: FavoriteToast?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private var layout: ConvertLayout { ConvertLayout(isRegularWidth: horizontalSizeClass == .regular) }
    @State private var cardsBottom: CGFloat = 0
    @State private var rateBlockHeight: CGFloat = 0
    private static let contentSpace = "convertContent"

    /// Height the keypad has to leave room for: the two cards and the swap
    /// button, plus room for the rate and "updated" lines.
    ///
    /// Deliberately not the content's actual height. The multi-currency row
    /// appears on the first digit typed, and the rate/error lines come and go
    /// while loading — sizing the keys from those made them change size
    /// mid-typing. Those rows scroll instead; the keys stay put.
    private var stableContentHeight: CGFloat {
        guard cardsBottom > 0 else { return 0 }
        return 4 + cardsBottom + 10 + rateBlockHeight
    }

    /// Invisible stand-in for the rate and "updated" lines, measured for
    /// `stableContentHeight` whether or not the rate has loaded yet.
    private var rateTemplate: some View {
        VStack(spacing: 8) {
            Text(verbatim: "1 USD = 0").font(.subheadline.weight(.medium))
            Text(verbatim: "0").font(.caption2)
        }
        .fixedSize()
        .hidden()
        .accessibilityHidden(true)
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                let density = ConvertLayout.cardStackDensity(availableHeight: geo.size.height)
                // The keypad is pinned; only the information above it scrolls.
                //
                // At default text sizes nothing scrolls — the content fits and
                // this lays out exactly as a plain VStack would. At accessibility
                // sizes the cards and rate line outgrow the screen, and without a
                // scroll region they pushed the keypad's bottom row (0 / . / ⌫)
                // out of reach entirely on an iPhone SE.
                //
                // Scrolling the keypad along with the content was the obvious
                // alternative and is the wrong trade: a keypad is a spatial
                // target, and a digit that moves is worse than one that is
                // merely small. iOS's own Calculator pins its keypad too.
                ZStack(alignment: .top) {
                    VStack(spacing: 0) {
                        ScrollView {
                            VStack(spacing: ConvertLayout.cardSpacing(density)) {
                                fromCard
                                // On short screens (iPhone SE, especially with the
                                // ad banner) the swap button straddles the two
                                // cards instead of taking its own row, so the
                                // result card and rate line stay clear of the keypad.
                                swapButton
                                    .padding(.vertical, ConvertLayout.swapButtonPadding(density))
                                    .zIndex(2)  // above toCard, which itself sits at zIndex 1
                                toCard
                                    // The keypad sizes itself to what the cards leave
                                    // (see stableContentHeight). Measured inside the
                                    // ScrollView, so it is the content's own position
                                    // and not the keypad-dependent scroll frame.
                                    .onGeometryChange(for: CGFloat.self) {
                                        $0.frame(in: .named(Self.contentSpace)).maxY
                                    } action: { cardsBottom = $0 }
                                multiCurrencySection
                                rateInfoSection
                                    .background(alignment: .top) {
                                        rateTemplate
                                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: {
                                                rateBlockHeight = $0
                                            }
                                    }
                            }
                            .coordinateSpace(.named(Self.contentSpace))
                            .padding(.top, 4)
                        }
                        // Don't bounce when everything already fits, so the screen
                        // feels identical to before at default text sizes.
                        .scrollBounceBehavior(.basedOnSize)

                        numberPad(availableHeight: geo.size.height)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                    // iPad: a centered, larger column instead of edge to edge.
                    .dynamicTypeSize(layout.typeSize(for: dynamicTypeSize))
                    .frame(maxWidth: layout.maxContentWidth ?? .infinity)
                    .frame(maxWidth: .infinity)

                    // 通常フローに入れると換算カードが押し下げられて画面が
                    // 揺れるので、重ねて出す。
                    if let toast = favoriteToast {
                        ToastView(icon: toast.icon, message: toast.message)
                            .padding(.top, 8)
                            .padding(.horizontal, 12)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .allowsHitTesting(false)
                    }
                }
                .task(id: favoriteToast?.id) {
                    guard favoriteToast != nil else { return }
                    // id が変われば前のタスクは自動でキャンセルされるので、
                    // 連続タップで古いタイマーが新しい表示を消すことはない。
                    try? await Task.sleep(for: .seconds(AppConstants.Timing.favoriteToastSeconds))
                    guard !Task.isCancelled else { return }
                    withAnimation(.snappy) { favoriteToast = nil }
                }
            }
            .navigationTitle(String(localized: "nav.convert"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 12 * layout.scale) {
                        Button { showHistory = true } label: {
                            Image(systemName: "clock.arrow.circlepath")
                        }
                        .accessibilityIdentifier("historyButton")
                        .accessibilityLabel(String(localized: "nav.history"))
                        favoriteToggle
                        Button { showChart = true } label: {
                            Image(systemName: "chart.line.uptrend.xyaxis")
                        }
                        .accessibilityIdentifier("chartButton")
                        .accessibilityLabel(String(localized: "convert.chart"))
                    }
                    .font(layout.toolbarIconFont)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showCamera = true } label: {
                        Image(systemName: "camera")
                            .font(layout.toolbarIconFont)
                            .foregroundStyle(Color.kanvertaAccent)
                    }
                    .accessibilityLabel(String(localized: "accessibility.cameraOCR"))
                    Button { showSettings = true } label: {
                        Image(systemName: "gearshape")
                            .font(layout.toolbarIconFont)
                    }
                    .accessibilityIdentifier("settingsButton")
                    .accessibilityLabel(String(localized: "nav.settings"))
                }
            }
            .sheet(isPresented: $showFromPicker) {
                CurrencyPickerSheet(selectedCode: viewModel.fromCurrency) { code in
                    viewModel.fromCurrency = code
                }
            }
            .sheet(isPresented: $showToPicker) {
                CurrencyPickerSheet(selectedCode: viewModel.toCurrency) { code in
                    viewModel.toCurrency = code
                }
            }
            .onChange(of: locationService?.detectedLocation) { _, newValue in
                guard let newValue else { return }
                withAnimation(.snappy) {
                    viewModel.evaluateGPSDetection(countryCode: newValue.countryCode, currencyCode: newValue.currencyCode)
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsSheet()
            }
            .sheet(isPresented: $showHistory) {
                HistorySheet(
                    onSelect: { from, to, amount in
                        viewModel.batchUpdate(
                            from: from,
                            to: to,
                            amount: String(format: "%.2f", amount)
                        )
                    },
                    onSelectFavorite: { from, to in
                        viewModel.batchUpdate(from: from, to: to)
                    }
                )
            }
            .sheet(isPresented: $showChart) {
                RateChartView(
                    fromCurrency: viewModel.fromCurrency,
                    toCurrency: viewModel.toCurrency
                )
                .presentationDetents([.large])
            }
            .sheet(isPresented: $showFavorites) {
                HistorySheet(
                    initialTab: .favorites,
                    onSelect: { from, to, amount in
                        viewModel.batchUpdate(
                            from: from,
                            to: to,
                            amount: String(format: "%.2f", amount)
                        )
                    },
                    onSelectFavorite: { from, to in
                        viewModel.batchUpdate(from: from, to: to)
                    }
                )
            }
            .onChange(of: showFavorites) { _, isPresented in
                // 長押しでシートを出すと、指離しのタップが届かないことがある。
                // フラグが立ちっぱなしだと次の正当なタップを食うので、シートが
                // 閉じた時点で必ず戻す。タップ側のガードと二重に効かせる。
                if !isPresented { longPressFired = false }
            }
            .fullScreenCover(isPresented: $showCamera) {
                CameraFullScreenView(
                    initialFromCurrency: viewModel.fromCurrency,
                    initialToCurrency: viewModel.toCurrency
                ) { value, fromCode, toCode in
                    viewModel.applyScannedValue(value, from: fromCode, to: toCode)
                }
            }
            .onAppear {
                // Catches GPS resolution that finished before this view began
                // observing: the .onChange below only fires for changes made
                // while the view is alive, so a detection that resolved first
                // would otherwise be missed for the rest of the session.
                // evaluateGPSDetection is a no-op for a country already
                // suggested, so re-running it on every appearance is safe.
                if let location = locationService?.detectedLocation {
                    withAnimation(.snappy) {
                        viewModel.evaluateGPSDetection(countryCode: location.countryCode, currencyCode: location.currencyCode)
                    }
                }
            }
            .onChange(of: viewModel.convertedAmount) { _, newValue in
                if newValue != nil {
                    HapticManager.play(.light)
                    withAnimation(.spring(duration: 0.25)) {
                        resultScale = 1.08
                    }
                    withAnimation(.spring(duration: 0.2).delay(0.15)) {
                        resultScale = 1.0
                    }
                }
            }
        }
    }

    // MARK: - Favorite Toggle

    /// タップ=今のペアを登録/解除、長押し=一覧。SwiftUI のジェスチャ調停は
    /// OS バージョンで揺れるので、長押しが成立したら直後に届くタップを
    /// フラグで捨てる。素通しすると「一覧を開くついでに今のペアを黙って
    /// 解除する」というデータ変更が起きる。
    private var favoriteToggle: some View {
        let isFavorited = favoriteConversions.contains {
            $0.categoryKey == "currency" &&
            $0.fromUnitSymbol == viewModel.fromCurrency &&
            $0.toUnitSymbol == viewModel.toCurrency
        }
        return Image(systemName: isFavorited ? "star.fill" : "star")
            .foregroundStyle(Color.kanvertaAmber)
            .symbolEffect(.bounce, value: isFavorited)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture {
                guard !longPressFired else {
                    longPressFired = false
                    return
                }
                performFavoriteToggle()
            }
            .onLongPressGesture(minimumDuration: 0.4) {
                longPressFired = true
                showFavorites = true
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("favoriteToggleButton")
            .accessibilityLabel(isFavorited
                ? String(localized: "accessibility.favoriteToggle.remove")
                : String(localized: "accessibility.favoriteToggle.add"))
            .accessibilityHint(String(localized: "accessibility.favoriteToggle.hint"))
            .accessibilityAction { performFavoriteToggle() }
            .accessibilityAction(named: String(localized: "nav.favorites")) {
                showFavorites = true
            }
    }

    private func performFavoriteToggle() {
        let nowFavorited = FavoritesStore(modelContext: modelContext).toggle(
            from: viewModel.fromCurrency,
            to: viewModel.toCurrency
        )
        if nowFavorited {
            HapticManager.notification(.success)
        } else {
            HapticManager.impact(.medium)
        }
        let toast = FavoriteToast(kind: nowFavorited ? .added : .removed)
        AccessibilityNotification.Announcement(toast.message).post()
        withAnimation(.snappy) {
            favoriteToast = toast
        }
    }

    // MARK: - From Card

    private var fromCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                currencySelector(
                    code: viewModel.fromCurrency,
                    action: { showFromPicker = true }
                )
                .accessibilityIdentifier("convertFrom")

                Text(viewModel.formattedInput)
                    .font(.system(size: layout.amountFontSize, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    // No digit animation on what is being typed. With grouping
                    // commas, deleting one digit shifts every position
                    // (1,234 → 123), so the rolling transition rolled the whole
                    // number past 999 but slid out only the last digit below it,
                    // and long numbers also jumped in size. Beta feedback found
                    // that inconsistent; switching instantly, like iOS
                    // Calculator, looks the same at any length.
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                    .accessibilityIdentifier("inputDisplay")
                    .accessibilityLabel(String(localized: "accessibility.inputAmount \(viewModel.formattedInput) \(viewModel.fromCurrency)"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - To Card

    private var toCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    currencySelector(
                        code: viewModel.toCurrency,
                        action: { showToPicker = true }
                    )
                    .accessibilityIdentifier("convertTo")

                    if let location = locationService?.detectedLocation,
                       viewModel.gpsDetectedCurrency != nil {
                        gpsIndicator(countryCode: location.countryCode)
                    }
                }

                Group {
                    if viewModel.isLoading && viewModel.convertedAmount == nil {
                        loadingPlaceholder
                    } else {
                        Text(viewModel.formattedResult)
                            .foregroundStyle(
                                viewModel.convertedAmount != nil
                                    ? Color.kanvertaAccent
                                    : .secondary
                            )
                            .accessibilityIdentifier("resultDisplay")
                    }
                }
                .font(.system(size: layout.amountFontSize, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(.snappy, value: viewModel.formattedResult)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.4)
                .scaleEffect(resultScale)
                .accessibilityLabel(String(localized: "accessibility.convertedAmount \(viewModel.formattedResult) \(viewModel.toCurrency)"))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
        // The suggestion banner hangs below toCard as an overlay rather than a
        // VStack member: as a VStack member it measurably pushed the number
        // pad's bottom row off screen — iPhone SE 3rd gen, default (medium)
        // Dynamic Type, numpad.0 maxY 674.5pt vs a 667pt window, not hittable.
        // An overlay never changes toCard's reported size, so it can never
        // shove numberPad out of the visible area.
        // `.zIndex(1)` keeps it drawn above multiCurrencySection/rateInfoSection,
        // which follow toCard in the VStack and would otherwise paint over it.
        .overlay(alignment: .bottom) {
            gpsSuggestionBanner
                .alignmentGuide(.bottom) { dimensions in dimensions[.top] - 6 }
        }
        .zIndex(1)
    }

    // MARK: - Multi Currency Section

    @ViewBuilder
    private var multiCurrencySection: some View {
        let inputValue = Double(viewModel.inputAmount) ?? 0
        let targets = multiCurrencyTargets()
        if inputValue > 0, !targets.isEmpty {
            DisclosureGroup(String(localized: "convert.multiCurrency")) {
                ForEach(targets, id: \.code) { target in
                    HStack(spacing: 8) {
                        Text(target.info.flagEmoji)
                            .font(.title3)
                        Text(target.info.code)
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(NumberFormattingHelper.formatAmount(inputValue * target.rate, currencyCode: target.code))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
            .accessibilityLabel(String(localized: "accessibility.multiCurrency"))
        }
    }

    private struct MultiCurrencyTarget: Identifiable {
        let code: String
        let info: CurrencyInfo
        let rate: Double
        var id: String { code }
    }

    private func multiCurrencyTargets() -> [MultiCurrencyTarget] {
        let descriptor = FetchDescriptor<FavoriteConversion>(
            sortBy: [SortDescriptor(\.displayOrder)]
        )
        let favorites = (try? modelContext.fetch(descriptor)) ?? []
        return favorites
            .filter {
                $0.fromUnitSymbol == viewModel.fromCurrency
                && $0.toUnitSymbol != viewModel.toCurrency
                && $0.cachedRate != nil && $0.cachedRate! > 0
            }
            .prefix(5)
            .map { fav in
                MultiCurrencyTarget(
                    code: fav.toUnitSymbol,
                    info: CurrencyService.currencyInfo(for: fav.toUnitSymbol),
                    rate: fav.cachedRate!
                )
            }
    }

    // MARK: - Currency Selector

    private func currencySelector(code: String, action: @escaping () -> Void) -> some View {
        let info = CurrencyService.currencyInfo(for: code)
        return Button(action: action) {
            HStack(spacing: 8) {
                Text(info.flagEmoji)
                    .font(.title2)
                Text(info.code)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                Text(info.name)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(info.code), \(info.name)")
    }

    // MARK: - GPS Indicator

    private func gpsIndicator(countryCode: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: "location.fill")
                .font(.system(size: 9))
            Text(Locale.flagEmoji(forRegionCode: countryCode))
                .font(.caption2)
        }
        .foregroundStyle(Color.kanvertaAccent)
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.kanvertaAccent.opacity(0.12)))
        .accessibilityLabel(String(localized: "accessibility.gpsDetected"))
    }

    // MARK: - Swap

    private var swapButton: some View {
        AnimatedSwapButton {
            if viewModel.convertedAmount != nil {
                viewModel.saveToHistory(context: modelContext)
            }
            viewModel.swapCurrencies()
        }
        .accessibilityIdentifier("swapButton")
    }

    // MARK: - Rate Info

    @ViewBuilder
    private var rateInfoSection: some View {
        VStack(spacing: 8) {
            if let rateText = viewModel.rateDescription {
                Text(rateText)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(String(localized: "accessibility.exchangeRate \(rateText)"))
            }

            if viewModel.isOffline {
                offlineBanner
            } else if let updated = viewModel.lastUpdatedDescription {
                Text(String(localized: "convert.updated \(updated)"))
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }

            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Color.kanvertaError)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Offline Banner

    private var offlineBanner: some View {
        HStack(spacing: 6) {
            Image(systemName: "wifi.slash")
                .font(.caption)
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 1) {
                Text(String(localized: "offline.usingCached"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.orange)
                if let updated = viewModel.lastUpdatedDescription {
                    Text(String(localized: "offline.cachedFrom \(updated)"))
                        .font(.caption2)
                        .foregroundStyle(.orange.opacity(0.8))
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.orange.opacity(0.1))
                .strokeBorder(Color.orange.opacity(0.3), lineWidth: 0.5)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(String(localized: "accessibility.statusOffline"))
    }

    // MARK: - GPS Suggestion Banner

    @ViewBuilder
    private var gpsSuggestionBanner: some View {
        if let currency = viewModel.suggestedCurrency,
           let country = viewModel.suggestedCountryCode {
            HStack(spacing: 8) {
                Text(Locale.flagEmoji(forRegionCode: country))
                    .font(.subheadline)
                    .accessibilityHidden(true)

                Text(String(localized: "gps.suggestion \(Locale.countryName(forCode: country)) \(currency)"))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Spacer(minLength: 4)

                Button(String(localized: "gps.suggestion.switch")) {
                    withAnimation(.snappy) { viewModel.acceptSuggestion() }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.kanvertaAccent)
                .buttonStyle(.plain)
                .accessibilityIdentifier("gps.suggestion.switch")

                Button {
                    withAnimation(.snappy) { viewModel.dismissSuggestion() }
                } label: {
                    Image(systemName: "xmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("gps.suggestion.dismiss")
                .accessibilityLabel(String(localized: "gps.suggestion.dismiss"))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity)
            .background(
                // M-A: this banner is an `.overlay` on toCard (see above),
                // which draws it on top of rateInfoSection's rate line and,
                // when an amount is present, multiCurrencySection's
                // disclosure header. A filled `.background` shape still
                // takes hit-testing across its whole area, so without this
                // the banner would swallow taps meant for whatever it's
                // currently covering. `.allowsHitTesting(false)` here
                // applies only to this background shape, not to the HStack
                // above it — the flag/text/switch/dismiss controls stay
                // hittable, and taps that land in the space around them
                // (where nothing but this fill used to catch them) now pass
                // through to what's underneath. Verified by inspection
                // (allowsHitTesting has no unit-testable surface); not
                // covered by an automated test.
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.kanvertaAccent.opacity(0.1))
                    .strokeBorder(Color.kanvertaAccent.opacity(0.3), lineWidth: 0.5)
                    .allowsHitTesting(false)
            )
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    // MARK: - Formula Bar

    private var formulaBar: some View {
        FormulaBarView(
            inputAmount: viewModel.inputAmount,
            rate: viewModel.rate,
            fromCurrency: viewModel.fromCurrency,
            toCurrency: viewModel.toCurrency,
            result: viewModel.convertedAmount
        )
        .animation(.snappy, value: viewModel.convertedAmount)
    }

    // MARK: - Preset Pills

    private var presetPills: some View {
        ContextPresetPills(
            inputAmount: $viewModel.inputAmount,
            currency: viewModel.fromCurrency
        )
    }

    // MARK: - Number Pad

    /// `availableHeight` is this screen's height, already net of the ad banner
    /// (which ContentView places below the screen), so the keypad grows a
    /// little more once ads are removed. At accessibility text sizes the keys
    /// stay at the base height: the cards above need the room to scroll.
    private func numberPad(availableHeight: CGFloat) -> some View {
        NumberPadView(
            text: $viewModel.inputAmount,
            fittedHeight: dynamicTypeSize.isAccessibilitySize
                ? nil
                : NumberPadView.fittedButtonHeight(
                    availableHeight: availableHeight,
                    contentHeight: stableContentHeight,
                    maxHeight: AppConstants.Layout.numberPadMaxButtonHeight * layout.scale
                ),
            onCommit: { Task { await viewModel.commitFormula() } }
        )
            .padding(.top, 4)
            // A keypad is a spatial target, not text to read. Letting it grow
            // with Dynamic Type pushed the bottom row (0 / . / ⌫) off screen on
            // an iPhone SE at accessibility sizes — measured, with the keys
            // unreachable. iOS's own Calculator and Phone keypads don't scale
            // for the same reason: the digit you reach for has to stay where
            // your thumb expects it.
            //
            // This must sit at the call site, not inside NumberPadView's body:
            // its `@ScaledMetric buttonHeight` resolves against the environment
            // NumberPadView is *placed* in, so a modifier applied inside its own
            // body only reaches the labels and leaves the height uncapped.
            // On iPad the key labels are fixed one step larger instead, to
            // match the larger keys there.
            .dynamicTypeSize(layout.isRegularWidth
                ? DynamicTypeSize.xxxLarge...DynamicTypeSize.xxxLarge
                : DynamicTypeSize.xSmall...DynamicTypeSize.large)
    }

    // MARK: - Loading Placeholder

    private var loadingPlaceholder: some View {
        Text(String(localized: "convert.loadingPlaceholder"))
            .foregroundStyle(.secondary.opacity(0.4))
            .phaseAnimator([0.3, 0.7]) { content, phase in
                content.opacity(phase)
            } animation: { _ in
                .easeInOut(duration: 0.8)
            }
    }

}

// MARK: - Favorite Toast

/// ★タップの結果表示。`id` は発火ごとに変わるので、同じ種類を連続で
/// 出しても `.task(id:)` が張り直され、表示時間がその都度リセットされる。
private struct FavoriteToast: Identifiable {
    enum Kind {
        case added
        case removed
    }

    let id = UUID()
    let kind: Kind

    var icon: String {
        switch kind {
        case .added: "star.fill"
        case .removed: "star.slash"
        }
    }

    var message: String {
        switch kind {
        case .added: String(localized: "toast.favorite.added")
        case .removed: String(localized: "toast.favorite.removed")
        }
    }
}
