import SwiftUI

struct NumberPadView: View {
    @Binding var text: String
    @ScaledMetric(relativeTo: .title2) private var buttonHeight: CGFloat = AppConstants.Layout.numberPadButtonHeight

    /// Whether the keypad offers the four arithmetic operators.
    ///
    /// Off by default. The travel calculators (`TipCalculatorView`,
    /// `TaxCalculatorView`, `BillSplitView`, `FeeCalculatorView`) bind plain
    /// `@State` strings and parse with `Double(text) ?? 0`, so an operator
    /// character in their input silently collapses the parsed result to
    /// zero. Only the conversion screen — which routes input through
    /// `FormulaInputRules` and evaluates it — opts in.
    var showsOperators: Bool = false

    private var keys: [[NumberKey]] {
        Self.keyLayout(showsOperators: showsOperators)
    }

    /// The keypad layout for a given mode.
    ///
    /// Exposed as an internal static func (rather than kept as a private
    /// instance property) purely so `NumberPadViewTests` can pin both
    /// layouts without constructing or rendering the view.
    static func keyLayout(showsOperators: Bool) -> [[NumberKey]] {
        if showsOperators {
            return [
                [.digit("1"), .digit("2"), .digit("3"), .op(.divide)],
                [.digit("4"), .digit("5"), .digit("6"), .op(.multiply)],
                [.digit("7"), .digit("8"), .digit("9"), .op(.subtract)],
                [.decimal, .digit("0"), .backspace, .op(.add)],
            ]
        } else {
            return [
                [.digit("1"), .digit("2"), .digit("3")],
                [.digit("4"), .digit("5"), .digit("6")],
                [.digit("7"), .digit("8"), .digit("9")],
                [.decimal, .digit("0"), .backspace],
            ]
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            ForEach(keys, id: \.self) { row in
                HStack(spacing: 10) {
                    ForEach(row, id: \.self) { key in
                        NumberKeyButton(key: key, buttonHeight: buttonHeight, action: {
                            handleTap(key)
                        }, onLongPress: key == .backspace ? clearAll : nil)
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    private func handleTap(_ key: NumberKey) {
        HapticManager.play(.light)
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
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: AppConstants.Layout.numberPadCornerRadius)
                    .fill(Color(.systemGray6))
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
        }
    }
}

#Preview {
    NumberPadView(text: .constant("123.45"))
}
