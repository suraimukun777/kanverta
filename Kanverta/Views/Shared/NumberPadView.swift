import SwiftUI

/// Keys of the number pad: a 3×4 block of digits, plus a column of
/// operators ending in "=". The column is a
/// separate list because its five keys share the height of the four digit
/// rows instead of lining up with them.
struct KeypadLayout: Equatable {
    let digitRows: [[NumberKey]]
    let operatorColumn: [NumberKey]
}

struct NumberPadView: View {
    @Binding var text: String
    @ScaledMetric(relativeTo: .title2) private var buttonHeight: CGFloat = AppConstants.Layout.numberPadButtonHeight

    /// Overrides the key height. The conversion screen passes a height fitted
    /// to the space it has (see `fittedButtonHeight`); nil keeps the default.
    var fittedHeight: CGFloat? = nil

    private var keyHeight: CGFloat { fittedHeight ?? buttonHeight }

    /// Key height that lets the keypad use spare height on large screens.
    ///
    /// The keypad takes whatever height is left under the content above it
    /// (`contentHeight`, measured), keeping `numberPadBreathingRoom` between
    /// them. `availableHeight` is the conversion screen's height, already net
    /// of the ad banner, so removing ads gives the keys a little more. Short
    /// screens (an iPhone SE with the tab bar) shrink the keys, never below
    /// `numberPadMinButtonHeight`, and never above
    /// `maxHeight` (`numberPadMaxButtonHeight`, scaled up on iPad). Before the content is measured (0), the
    /// base height is used.
    static func fittedButtonHeight(
        availableHeight: CGFloat,
        contentHeight: CGFloat,
        maxHeight: CGFloat = AppConstants.Layout.numberPadMaxButtonHeight
    ) -> CGFloat {
        let base = AppConstants.Layout.numberPadButtonHeight
        guard contentHeight > 0 else { return base }
        let spare = availableHeight - contentHeight
            - AppConstants.Layout.numberPadBreathingRoom
            - AppConstants.Layout.convertScreenVerticalPadding
        let height = (spare - 3 * AppConstants.Layout.numberPadRowSpacing) / 4
        return min(max(height, AppConstants.Layout.numberPadMinButtonHeight), maxHeight)
    }

    /// Called when "=" is tapped. Evaluation is async and lives in the
    /// caller's view model, so the keypad only reports the tap.
    var onCommit: (() -> Void)? = nil

    private var layout: KeypadLayout {
        Self.keyLayout()
    }

    /// The keypad layout.
    ///
    /// Exposed as an internal static func (rather than kept as a private
    /// instance property) purely so `NumberPadViewTests` can pin it
    /// without constructing or rendering the view.
    static func keyLayout() -> KeypadLayout {
        KeypadLayout(
            digitRows: [
                [.digit("1"), .digit("2"), .digit("3")],
                [.digit("4"), .digit("5"), .digit("6")],
                [.digit("7"), .digit("8"), .digit("9")],
                [.decimal, .digit("0"), .backspace],
            ],
            operatorColumn: [.op(.divide), .op(.multiply), .op(.subtract), .op(.add), .equals]
        )
    }

    /// Height of one key in the operator column: five keys fit the height of
    /// the four digit rows, so adding "=" never makes the keypad taller.
    static func operatorKeyHeight(buttonHeight: CGFloat) -> CGFloat {
        let rowSpacing = AppConstants.Layout.numberPadRowSpacing
        let columnSpacing = AppConstants.Layout.operatorColumnSpacing
        return (4 * buttonHeight + 3 * rowSpacing - 4 * columnSpacing) / 5
    }

    private var digitBlockHeight: CGFloat {
        4 * keyHeight + 3 * AppConstants.Layout.numberPadRowSpacing
    }

    var body: some View {
        // The operator column is one key wide; the digits take the other
        // three columns' worth, as in the old 4×4 grid.
        GeometryReader { geo in
            let spacing = AppConstants.Layout.numberPadRowSpacing
            let keyWidth = (geo.size.width - 3 * spacing) / 4
            HStack(spacing: spacing) {
                digitRows
                operatorColumn
                    .frame(width: keyWidth)
            }
        }
        .frame(height: digitBlockHeight)
        .padding(.horizontal)
    }

    private var digitRows: some View {
        VStack(spacing: AppConstants.Layout.numberPadRowSpacing) {
            ForEach(layout.digitRows, id: \.self) { row in
                HStack(spacing: AppConstants.Layout.numberPadRowSpacing) {
                    ForEach(row, id: \.self) { key in
                        NumberKeyButton(key: key, buttonHeight: keyHeight, action: {
                            handleTap(key)
                        }, onLongPress: key == .backspace ? clearAll : nil)
                    }
                }
            }
        }
    }

    private var operatorColumn: some View {
        VStack(spacing: AppConstants.Layout.operatorColumnSpacing) {
            ForEach(layout.operatorColumn, id: \.self) { key in
                NumberKeyButton(
                    key: key,
                    buttonHeight: Self.operatorKeyHeight(buttonHeight: keyHeight),
                    action: { handleTap(key) }
                )
            }
        }
    }

    private func handleTap(_ key: NumberKey) {
        HapticManager.play(.light)
        if key == .equals {
            onCommit?()
            return
        }
        text = FormulaInputRules.apply(key, to: text)
    }

    func clearAll() {
        HapticManager.play(.medium)
        text = ""
    }
}

private struct NumberKeyButton: View {
    let key: NumberKey
    var buttonHeight: CGFloat = AppConstants.Layout.numberPadButtonHeight
    let action: () -> Void
    var onLongPress: (() -> Void)?

    @State private var isPressed = false

    var body: some View {
        Button {
            action()
        } label: {
            Group {
                switch key {
                case .digit(let d):
                    Text(d)
                        .font(.title.weight(.medium).monospacedDigit())
                case .decimal:
                    Text(".")
                        .font(.title.weight(.bold))
                        .foregroundStyle(Color.kanvertaAccent)
                case .backspace:
                    Image(systemName: "delete.backward")
                        .font(.title2)
                case .op(let op):
                    Text(FormulaInputRules.displayString(op.rawValue))
                        .font(.title.weight(.medium))
                        .foregroundStyle(Color.kanvertaAccent)
                case .equals:
                    Text("=")
                        .font(.title.weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: AppConstants.Layout.numberPadCornerRadius)
                    .fill(key == .equals ? Color.kanvertaAccent : Color(.systemGray6))
                    .opacity(isPressed ? 0.5 : 1.0)
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityIdentifierForKey)
        .accessibilityLabel(accessibilityLabelForKey)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isPressed = true }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.15)) {
                        isPressed = false
                    }
                }
        )
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.5)
                .onEnded { _ in
                    onLongPress?()
                }
        )
    }

    private var accessibilityIdentifierForKey: String {
        switch key {
        case .digit(let d):
            "numpad.\(d)"
        case .decimal:
            "numpad.dot"
        case .backspace:
            "numpad.delete"
        case .op(let op):
            switch op {
            case .add: "numpad.add"
            case .subtract: "numpad.subtract"
            case .multiply: "numpad.multiply"
            case .divide: "numpad.divide"
            }
        case .equals:
            "numpad.equals"
        }
    }

    private var accessibilityLabelForKey: Text {
        switch key {
        case .digit(let d):
            Text(d)
        case .decimal:
            Text(String(localized: "accessibility.decimal"))
        case .backspace:
            Text(String(localized: "accessibility.delete"))
        case .op(let op):
            switch op {
            case .add: Text(String(localized: "accessibility.add"))
            case .subtract: Text(String(localized: "accessibility.subtract"))
            case .multiply: Text(String(localized: "accessibility.multiply"))
            case .divide: Text(String(localized: "accessibility.divide"))
            }
        case .equals:
            Text(String(localized: "accessibility.equals"))
        }
    }
}

#Preview {
    NumberPadView(text: .constant("123.45"))
}
