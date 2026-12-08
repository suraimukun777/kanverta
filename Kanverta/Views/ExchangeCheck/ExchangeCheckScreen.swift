import SwiftUI

/// The exchange check tab: type a money changer's board rate (and what you
/// hand over, and any fee) and see whether it is a good deal.
///
/// The verdict sits at the top so it stays in view while the keyboard is up.
struct ExchangeCheckScreen: View {
    @Bindable var viewModel: ExchangeCheckViewModel

    private enum Field: Hashable { case board, amount, fee }
    private static let resultID = "result"
    /// Space under the content while typing, about a keyboard's height, so
    /// even the last field can scroll up clear of the keyboard.
    private static let keyboardRoom: CGFloat = 340

    @FocusState private var focusedField: Field?
    @State private var pickingRole: Role?
    /// The fee is optional and rarely needed, so it starts folded away
    /// unless one was already typed.
    @State private var showsFee = false

    private enum Role: Identifiable {
        case give, receive
        var id: Self { self }
    }

    var body: some View {
        NavigationStack {
            // The tab container ignores the keyboard (so the tab bar and ad
            // stay put beneath it), so this screen keeps the focused field in
            // view itself: it scrolls the field near the top and adds room
            // below for the keyboard to cover.
            ScrollViewReader { proxy in
                ScrollView {
                    // Read top to bottom: what this is, the three steps,
                    // then what comes out.
                    VStack(spacing: 16) {
                        Text(String(localized: "exchange.intro"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                            .accessibilityIdentifier("exchange.intro")
                        stepsCard
                        resultCard
                            .id(Self.resultID)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                    .padding(.bottom, focusedField == nil ? 12 : Self.keyboardRoom)
                }
                // While typing, the result card scrolls away; a one-line
                // summary stays pinned at the top so the verdict is always
                // in sight.
                .safeAreaInset(edge: .top, spacing: 0) {
                    if focusedField != nil { compactSummary }
                }
                .onChange(of: focusedField) { _, field in
                    // Back at the top once typing ends, so the full result shows.
                    withAnimation(.snappy) {
                        if let field {
                            proxy.scrollTo(field, anchor: .top)
                        } else {
                            proxy.scrollTo(Self.resultID, anchor: .top)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(String(localized: "nav.exchangeCheck"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button(String(localized: "exchange.done")) { focusedField = nil }
                }
            }
            .sheet(item: $pickingRole) { role in
                switch role {
                case .give:
                    CurrencyPickerSheet(selectedCode: viewModel.giveCurrency) { viewModel.setGiveCurrency($0) }
                case .receive:
                    CurrencyPickerSheet(selectedCode: viewModel.receiveCurrency) { viewModel.setReceiveCurrency($0) }
                }
            }
            .task(id: "\(viewModel.giveCurrency)>\(viewModel.receiveCurrency)") {
                await viewModel.refreshMidRate()
            }
            .onAppear { if !viewModel.feeText.isEmpty { showsFee = true } }
        }
    }

    // MARK: - Pair

    private var pairRow: some View {
        HStack(spacing: 8) {
            currencyButton(code: viewModel.giveCurrency, caption: String(localized: "exchange.give"), role: .give)
            Image(systemName: "arrow.right")
                .foregroundStyle(.secondary)
            currencyButton(code: viewModel.receiveCurrency, caption: String(localized: "exchange.receive"), role: .receive)
            Button {
                HapticManager.play(.selection)
                withAnimation(.snappy) { viewModel.swapRoles() }
            } label: {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.kanvertaAccent.opacity(0.15)))
            }
            .accessibilityIdentifier("exchange.swap")
            .accessibilityLabel(String(localized: "exchange.swap"))
        }
    }

    private func currencyButton(code: String, caption: String, role: Role) -> some View {
        let info = CurrencyService.currencyInfo(for: code)
        return Button { pickingRole = role } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(caption)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Text(info.flagEmoji)
                    Text(code).font(.headline)
                    Image(systemName: "chevron.down").font(.caption2).foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color(.secondarySystemBackground)))
        }
        .accessibilityIdentifier(role == .give ? "exchange.giveCurrency" : "exchange.receiveCurrency")
    }

    // MARK: - Steps

    private var stepsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 16) {
                step(1, String(localized: "exchange.step.pair")) {
                    pairRow
                }

                Divider()

                step(2, String(localized: "exchange.step.board")) {
                    TextField("0.00", text: $viewModel.boardText)
                        .keyboardType(.decimalPad)
                        .focused($focusedField, equals: .board)
                        .font(.title2.weight(.semibold).monospacedDigit())
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("exchange.boardField")
                    interpretationLine
                    boardGuide
                }
                .id(Field.board)

                Divider()

                step(3, String(localized: "exchange.step.amount")) {
                    HStack {
                        TextField("0", text: $viewModel.amountText)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .amount)
                            .font(.title3.monospacedDigit())
                            .textFieldStyle(.roundedBorder)
                            .accessibilityIdentifier("exchange.amountField")
                        Text(viewModel.giveCurrency)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    feeSection
                }
                .id(Field.amount)
            }
            .padding(16)
        }
    }

    /// A numbered step: a badge, its title, then its controls.
    private func step<Content: View>(_ number: Int, _ title: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(verbatim: "\(number)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.kanvertaAccent))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline)
            }
            content()
        }
    }

    /// A small picture of a money changer's board: two numbers for the
    /// currency handed over, with the one to type (the lower, buying rate)
    /// marked. Numbers are made up around the market rate.
    private var boardGuide: some View {
        let sample = viewModel.midRate.map { ExchangeCheck.sampleBoard(midRate: $0) }
        let buy = sample.map { NumberFormattingHelper.formatRate($0.buy) } ?? "—"
        let sell = sample.map { NumberFormattingHelper.formatRate($0.sell) } ?? "—"
        let give = viewModel.giveCurrency
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text("\(CurrencyService.currencyInfo(for: give).flagEmoji) \(give)")
                    .font(.footnote.weight(.semibold).monospaced())
                Spacer(minLength: 4)
                boardCell(String(localized: "exchange.guide.buy"), buy, picked: true)
                boardCell(String(localized: "exchange.guide.sell"), sell, picked: false)
            }
            .padding(10)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(.tertiarySystemFill)))
            Text(String(localized: "exchange.boardHint"))
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exchange.boardGuide")
    }

    private func boardCell(_ label: String, _ value: String, picked: Bool) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.caption2)
            Text(value).font(.footnote.weight(.semibold).monospacedDigit())
        }
        .foregroundStyle(picked ? Color.kanvertaAccent : .secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .stroke(picked ? Color.kanvertaAccent : .clear, lineWidth: 1.5)
        )
        .overlay(alignment: .bottom) {
            if picked {
                Text(String(localized: "exchange.guide.pick"))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5)
                    .background(Capsule().fill(Color.kanvertaAccent))
                    .offset(y: 10)
                    .fixedSize()
            }
        }
    }

    private var feeSection: some View {
        DisclosureGroup(isExpanded: $showsFee) {
            VStack(alignment: .leading, spacing: 6) {
                TextField("0", text: $viewModel.feeText)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .fee)
                    .font(.title3.monospacedDigit())
                    .textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("exchange.feeField")
                Picker(String(localized: "exchange.fee"), selection: $viewModel.feeUnit) {
                    Text(verbatim: "%").tag(ExchangeCheckViewModel.FeeUnit.percent)
                    Text(String(format: String(localized: "exchange.feeFixed %@"), viewModel.receiveCurrency))
                        .tag(ExchangeCheckViewModel.FeeUnit.fixedReceive)
                    Text(String(format: String(localized: "exchange.feeFixed %@"), viewModel.giveCurrency))
                        .tag(ExchangeCheckViewModel.FeeUnit.fixedGive)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("exchange.feeUnit")
                Text(feeHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("exchange.feeHint")
            }
            .padding(.top, 6)
            .id(Field.fee)
        } label: {
            Text(String(localized: "exchange.fee"))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .tint(Color.kanvertaAccent)
        .accessibilityIdentifier("exchange.feeDisclosure")
    }

    /// What to type for the selected fee unit, with a worked example.
    private var feeHint: String {
        switch viewModel.feeUnit {
        case .percent:
            String(localized: "exchange.feeHint.percent")
        case .fixedReceive:
            String(format: String(localized: "exchange.feeHint.fixed %@"), viewModel.receiveCurrency)
        case .fixedGive:
            String(format: String(localized: "exchange.feeHint.fixed %@"), viewModel.giveCurrency)
        }
    }

    @ViewBuilder
    private var interpretationLine: some View {
        if case .outcome(_, let interpretation) = viewModel.state,
           let x = ExchangeCheckViewModel.parseNumber(viewModel.boardText) {
            let equation = Self.equation(for: interpretation.reading, boardNumber: x,
                                         give: viewModel.giveCurrency, receive: viewModel.receiveCurrency)
            let canCycle = viewModel.interpretationCount > 1
            Button {
                HapticManager.play(.selection)
                viewModel.cycleInterpretation()
            } label: {
                HStack(spacing: 4) {
                    Text(String(format: String(localized: "exchange.interpretation %@"), equation))
                    if canCycle {
                        Image(systemName: "arrow.triangle.2.circlepath")
                    }
                }
                .font(.footnote.weight(.medium))
                .foregroundStyle(canCycle ? Color.kanvertaAccent : .secondary)
            }
            .disabled(!canCycle)
            .accessibilityIdentifier("exchange.interpretation")
            .accessibilityHint(canCycle ? String(localized: "exchange.interpretationHint") : "")
        }
    }

    /// How the board number was read, in the board's own terms
    /// ("100 JPY = 905 KRW"), so the user can match it against the board.
    static func equation(for reading: ExchangeCheck.Reading, boardNumber x: Double,
                         give: String, receive: String) -> String {
        let value = NumberFormattingHelper.formatRate(x)
        switch reading {
        case .direct: return "1 \(give) = \(value) \(receive)"
        case .inverse: return "1 \(receive) = \(value) \(give)"
        case .per100: return "100 \(give) = \(value) \(receive)"
        case .inversePer100: return "100 \(receive) = \(value) \(give)"
        case .per1000: return "1000 \(give) = \(value) \(receive)"
        case .inversePer1000: return "1000 \(receive) = \(value) \(give)"
        }
    }

    // MARK: - Compact summary (while typing)

    @ViewBuilder
    private var compactSummary: some View {
        if case .outcome(.result(let result), _) = viewModel.state {
            let style = Self.style(for: result.verdict)
            HStack(spacing: 8) {
                Image(systemName: style.icon)
                Text(style.title).fontWeight(.bold)
                Text(NumberFormattingHelper.formatDecimal(ExchangeCheck.shownMarkup(result.markupPercent), maxDecimals: 1) + "%")
                Spacer(minLength: 8)
                if let received = result.received {
                    Text(String(localized: "exchange.received") + " "
                         + NumberFormattingHelper.formatAmount(received, currencyCode: viewModel.receiveCurrency)
                         + " " + viewModel.receiveCurrency)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .font(.subheadline.monospacedDigit())
            .foregroundStyle(style.color)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("exchange.compactSummary")
        }
    }

    // MARK: - Result

    private var resultCard: some View {
        GlassCard {
            VStack(spacing: 10) {
                resultContent
                marketRateLine
            }
            .frame(maxWidth: .infinity)
            .padding(16)
        }
        .animation(.snappy, value: viewModel.state)
    }

    @ViewBuilder
    private var resultContent: some View {
        switch viewModel.state {
        case .empty:
            resultPreview
            Text(String(localized: "exchange.disclaimer"))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("exchange.disclaimer")
        case .specialCurrency:
            message(String(localized: "exchange.state.special"), icon: "bitcoinsign.circle")
        case .noMarketRate:
            if viewModel.isLoadingMidRate {
                ProgressView()
            } else {
                message(String(localized: "exchange.state.noMarketRate"), icon: "wifi.slash")
                Button(String(localized: "exchange.retry")) {
                    Task { await viewModel.refreshMidRate() }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("exchange.retry")
            }
        case .rateMismatch:
            message(String(localized: "exchange.state.mismatch"), icon: "questionmark.circle")
        case .outcome(.tooGood, _):
            message(String(localized: "exchange.state.tooGood"), icon: "arrow.left.arrow.right.circle")
        case .outcome(.feeExceedsAmount, _):
            message(String(localized: "exchange.state.feeExceeds"), icon: "exclamationmark.circle")
        case .outcome(.needsAmount, _):
            message(String(localized: "exchange.state.needsAmount"), icon: "number.circle")
        case .outcome(.result(let result), _):
            verdictView(result)
        }
    }

    /// What the result will look like, faded, before anything is typed:
    /// the three verdicts and the figures that will be filled in.
    private var resultPreview: some View {
        VStack(spacing: 10) {
            Text(String(localized: "exchange.preview.title"))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 14) {
                ForEach([ExchangeCheck.Verdict.good, .fair, .expensive], id: \.self) { verdict in
                    let style = Self.style(for: verdict)
                    Label(style.title, systemImage: style.icon)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(style.color.opacity(0.55))
                }
            }
            Divider()
            row(String(localized: "exchange.received"), "— " + viewModel.receiveCurrency, color: .secondary)
            row(String(localized: "exchange.preview.difference"), "— " + viewModel.receiveCurrency, color: .secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exchange.preview")
    }

    private func message(_ text: String, icon: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.secondary)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("exchange.message")
    }

    private func verdictView(_ result: ExchangeCheck.Result) -> some View {
        let style = Self.style(for: result.verdict)
        let receive = viewModel.receiveCurrency
        let give = viewModel.giveCurrency
        return VStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: style.icon)
                Text(style.title)
            }
            .font(.title.weight(.bold))
            .foregroundStyle(style.color)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("exchange.verdict")

            Text(String(format: String(localized: "exchange.markup %@"),
                        NumberFormattingHelper.formatDecimal(ExchangeCheck.shownMarkup(result.markupPercent), maxDecimals: 1) + "%"))
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let received = result.received,
               let market = result.marketReceived,
               let loss = result.lossInReceive,
               let lossInGive = result.lossInGive {
                Divider()
                row(String(localized: "exchange.received"),
                    NumberFormattingHelper.formatAmount(received, currencyCode: receive) + " " + receive,
                    emphasized: true)
                    .accessibilityIdentifier("exchange.received")
                row(String(localized: "exchange.marketReceived"),
                    NumberFormattingHelper.formatAmount(market, currencyCode: receive) + " " + receive)
                row(String(localized: loss >= 0 ? "exchange.loss" : "exchange.gain"),
                    NumberFormattingHelper.formatAmount(abs(loss), currencyCode: receive) + " " + receive
                        + " (≈ " + NumberFormattingHelper.formatAmount(abs(lossInGive), currencyCode: give) + " " + give + ")",
                    color: loss >= 0 ? style.color : .kanvertaSuccess)
                    .accessibilityIdentifier("exchange.loss")
            } else {
                Text(String(localized: "exchange.amountPrompt"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func row(_ label: String, _ value: String, emphasized: Bool = false, color: Color = .primary) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 8)
            Text(value)
                .font(emphasized ? .title3.weight(.semibold).monospacedDigit() : .body.monospacedDigit())
                .foregroundStyle(color)
                .multilineTextAlignment(.trailing)
                .minimumScaleFactor(0.7)
                .lineLimit(2)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var marketRateLine: some View {
        if let mid = viewModel.midRate {
            VStack(spacing: 2) {
                Text(String(format: String(localized: "exchange.marketRate %@"),
                            "1 \(viewModel.giveCurrency) = \(NumberFormattingHelper.formatRate(mid)) \(viewModel.receiveCurrency)"))
                if let updated = viewModel.lastUpdated {
                    Text(String(format: String(localized: "convert.updated %@"),
                                updated.formatted(date: .omitted, time: .shortened)))
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("exchange.marketRate")
            .accessibilityValue(ExchangeCheckViewModel.plainNumber(mid))
        }
    }

    // MARK: - Verdict style

    struct VerdictStyle {
        let title: String
        let icon: String
        let color: Color
    }

    static func style(for verdict: ExchangeCheck.Verdict) -> VerdictStyle {
        switch verdict {
        case .good:
            VerdictStyle(title: String(localized: "exchange.verdict.good"), icon: "checkmark.circle.fill", color: .kanvertaSuccess)
        case .fair:
            VerdictStyle(title: String(localized: "exchange.verdict.fair"), icon: "minus.circle.fill", color: .kanvertaWarning)
        case .expensive:
            VerdictStyle(title: String(localized: "exchange.verdict.expensive"), icon: "exclamationmark.triangle.fill", color: .kanvertaError)
        }
    }
}
