import SwiftUI

struct OCROverlayView: View {

    let values: [ExtractedValue]
    let geometrySize: CGSize
    let onTap: (ExtractedValue) -> Void

    var body: some View {
        ForEach(values) { value in
            let rect = screenRect(for: value.boundingBox, in: geometrySize)

            ZStack(alignment: .top) {
                // Bounding box — line width and style based on confidence
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(
                        borderColor(for: value).opacity(Double(max(0.4, value.confidence))),
                        style: StrokeStyle(
                            lineWidth: value.confidence > 0.9 ? 3 : (value.confidence > 0.7 ? 2 : 1.5),
                            dash: value.confidence > 0.7 ? [] : [5, 3]
                        )
                    )
                    .frame(width: rect.width, height: rect.height)

                // Badge above the box
                Text(value.rawText)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        Capsule()
                            .fill(badgeColor(for: value))
                    )
                    .offset(y: -20)
            }
            .position(x: rect.midX, y: rect.midY)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(String(localized: "accessibility.ocrDetectedValue \(value.rawText)"))
            .accessibilityHint(String(localized: "accessibility.ocrDetectedValue.hint"))
            .accessibilityAddTraits(.isButton)
            .onTapGesture {
                onTap(value)
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.75), value: values.map(\.id))
    }

    // MARK: - Coordinate Conversion

    /// Converts Vision normalized coordinates (origin bottom-left, 0–1) to screen coordinates.
    private func screenRect(for normalizedBox: CGRect, in size: CGSize) -> CGRect {
        let x = normalizedBox.origin.x * size.width
        let y = (1 - normalizedBox.origin.y - normalizedBox.height) * size.height
        let width = normalizedBox.width * size.width
        let height = normalizedBox.height * size.height
        return CGRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - Colors

    private func borderColor(for value: ExtractedValue) -> Color {
        switch value.category {
        case .currency: return .kanvertaAmber
        case .unit:     return .kanvertaTeal
        case .plainNumber: return .gray
        }
    }

    private func badgeColor(for value: ExtractedValue) -> Color {
        switch value.category {
        case .currency: return .kanvertaAmber.opacity(0.9)
        case .unit:     return .kanvertaTeal.opacity(0.9)
        case .plainNumber: return .gray.opacity(0.8)
        }
    }
}
