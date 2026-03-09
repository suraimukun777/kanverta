import SwiftUI

struct SplashScreenView: View {
    @State private var logoScale: CGFloat = 0.6
    @State private var logoOpacity: Double = 0
    @State private var glowOpacity: Double = 0
    @State private var textOpacity: Double = 0
    @State private var isFinished = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var onFinished: () -> Void

    var body: some View {
        ZStack {
            Color(UIColor.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 24) {
                ZStack {
                    // Glow effect behind logo
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.kanvertaAccent.opacity(0.4),
                                    Color.kanvertaAccent.opacity(0)
                                ],
                                center: .center,
                                startRadius: 30,
                                endRadius: 120
                            )
                        )
                        .frame(width: 240, height: 240)
                        .opacity(glowOpacity)

                    // App icon logo
                    Image("SplashLogo")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 120, height: 120)
                        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                        .shadow(color: Color.kanvertaAccent.opacity(0.5), radius: 20, y: 5)
                }
                .scaleEffect(logoScale)
                .opacity(logoOpacity)

                // App name
                Text("Kanverta")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(Color.brandGradient())
                    .opacity(textOpacity)
            }
        }
        .onTapGesture {
            guard !isFinished else { return }
            isFinished = true
            onFinished()
        }
        .onAppear {
            startAnimation()
        }
    }

    private func startAnimation() {
        if reduceMotion {
            logoScale = 1.0
            logoOpacity = 1.0
            glowOpacity = 1.0
            textOpacity = 1.0
            dismissAfterDelay(1.0)
            return
        }

        // Phase 1: Logo scales up and fades in
        withAnimation(.easeOut(duration: 0.6)) {
            logoScale = 1.0
            logoOpacity = 1.0
        }

        // Phase 2: Glow appears
        withAnimation(.easeInOut(duration: 0.5).delay(0.4)) {
            glowOpacity = 1.0
        }

        // Phase 3: App name fades in
        withAnimation(.easeOut(duration: 0.4).delay(0.7)) {
            textOpacity = 1.0
        }

        dismissAfterDelay(3.0)
    }

    private func dismissAfterDelay(_ delay: Double) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            guard !isFinished else { return }
            isFinished = true
            onFinished()
        }
    }
}
