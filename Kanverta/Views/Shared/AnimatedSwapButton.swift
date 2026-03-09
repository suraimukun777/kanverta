import SwiftUI

struct AnimatedSwapButton: View {
    let action: () -> Void

    @State private var rotation: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            if !reduceMotion {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.6)) {
                    rotation += 180
                }
            }
            HapticManager.play(.medium)
            action()
        } label: {
            Image(systemName: "arrow.up.arrow.down")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: AppConstants.Layout.swapButtonSize, height: AppConstants.Layout.swapButtonSize)
                .background(Color.brandGradient())
                .clipShape(Circle())
                .shadow(color: Color.kanvertaAccent.opacity(0.3), radius: 6, x: 0, y: 3)
                .rotationEffect(.degrees(rotation))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(String(localized: "accessibility.swapCurrencies"))
        .accessibilityHint(String(localized: "accessibility.swapCurrencies.hint"))
    }
}

#Preview {
    AnimatedSwapButton { }
}
