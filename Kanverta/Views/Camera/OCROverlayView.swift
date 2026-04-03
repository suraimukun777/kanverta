import SwiftUI

struct OCROverlayView: View {

    let values: [ExtractedValue]
    let geometrySize: CGSize
    let videoFrameSize: CGSize
    let yOffset: CGFloat
    let onTap: (ExtractedValue) -> Void

    /// Whether the captured image is landscape (displayed with .fit)
    private var isLandscapeImage: Bool {
        videoFrameSize.width > videoFrameSize.height
    }

    var body: some View {
        ForEach(values) { value in
            let rect = screenRect(for: value.boundingBox)

            // Bounding box highlight on detected text
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(badgeColor(for: value), lineWidth: 2)
                .frame(width: max(rect.width, 20), height: max(rect.height, 12))
                .position(x: rect.midX, y: rect.midY + yOffset)

            // Badge to the right of the bounding box
            Button {
                onTap(value)
            } label: {
                Text(value.rawText)
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(badgeColor(for: value))
                    )
                    .shadow(color: .black.opacity(0.4), radius: 3, y: 1)
            }
            .buttonStyle(.plain)
            .position(x: badgeX(for: rect), y: rect.midY + yOffset)
            .transition(.scale.combined(with: .opacity))
            .accessibilityLabel(String(localized: "accessibility.ocrDetectedValue \(value.rawText)"))
            .accessibilityHint(String(localized: "accessibility.ocrDetectedValue.hint"))
        }
        .animation(.easeInOut(duration: 0.3), value: values.map(\.id))
    }

    // MARK: - Badge Positioning

    /// Position badge to the right of the bounding box, with screen bounds clamping
    private func badgeX(for rect: CGRect) -> CGFloat {
        let rightPosition = rect.maxX + 24
        if rightPosition < geometrySize.width - 25 {
            return rightPosition
        }
        // Fall back to left side if no room on right
        return max(rect.minX - 24, 25)
    }

    // MARK: - Coordinate Conversion

    private func screenRect(for normalizedBox: CGRect) -> CGRect {
        let viewSize = geometrySize
        let videoSize = videoFrameSize

        guard videoSize.width > 0, videoSize.height > 0 else {
            let x = normalizedBox.origin.x * viewSize.width
            let y = (1 - normalizedBox.origin.y - normalizedBox.height) * viewSize.height
            return CGRect(x: x, y: y,
                          width: normalizedBox.width * viewSize.width,
                          height: normalizedBox.height * viewSize.height)
        }

        let scaleX = viewSize.width / videoSize.width
        let scaleY = viewSize.height / videoSize.height

        // Landscape images use .fit (min scale), portrait images use .fill (max scale)
        let scale = isLandscapeImage ? min(scaleX, scaleY) : max(scaleX, scaleY)

        let scaledVideoWidth = videoSize.width * scale
        let scaledVideoHeight = videoSize.height * scale

        let offsetX = (scaledVideoWidth - viewSize.width) / 2
        let offsetY = (scaledVideoHeight - viewSize.height) / 2

        let x = normalizedBox.origin.x * scaledVideoWidth - offsetX
        let y = (1 - normalizedBox.origin.y - normalizedBox.height) * scaledVideoHeight - offsetY
        let width = normalizedBox.width * scaledVideoWidth
        let height = normalizedBox.height * scaledVideoHeight

        return CGRect(x: x, y: y, width: width, height: height)
    }

    // MARK: - Colors

    private func badgeColor(for value: ExtractedValue) -> Color {
        .kanvertaAmber
    }
}
