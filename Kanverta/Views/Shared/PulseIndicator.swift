import SwiftUI

struct PulseIndicator: View {
    let isLive: Bool

    @State private var isPulsing = false

    private var color: Color {
        isLive ? .green : .gray
    }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .scaleEffect(isPulsing ? 1.3 : 1.0)
            .opacity(isPulsing ? 0.6 : 1.0)
            .animation(
                isLive
                    ? .easeInOut(duration: 2.0).repeatForever(autoreverses: true)
                    : .default,
                value: isPulsing
            )
            .onAppear {
                if isLive { isPulsing = true }
            }
            .onChange(of: isLive) { _, live in
                isPulsing = live
            }
            .accessibilityLabel(String(localized: isLive ? "accessibility.statusLive" : "accessibility.statusOffline"))
    }
}

#Preview {
    HStack(spacing: 20) {
        PulseIndicator(isLive: true)
        PulseIndicator(isLive: false)
    }
}
