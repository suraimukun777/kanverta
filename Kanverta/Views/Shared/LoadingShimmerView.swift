import SwiftUI

struct LoadingShimmerView: View {
    var width: CGFloat = 200
    var height: CGFloat = 20
    var cornerRadius: CGFloat = 8

    @State private var phase: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: cornerRadius)
            .fill(Color.gray.opacity(reduceMotion ? 0.25 : 0.15))
            .frame(width: width, height: height)
            .overlay(
                Group {
                    if !reduceMotion {
                        RoundedRectangle(cornerRadius: cornerRadius)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        .clear,
                                        Color.white.opacity(0.3),
                                        .clear,
                                    ],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .offset(x: phase)
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = width + 100
                }
            }
    }
}

#Preview {
    VStack(spacing: 12) {
        LoadingShimmerView(width: 240, height: 24)
        LoadingShimmerView(width: 180, height: 16)
        LoadingShimmerView(width: 300, height: 120, cornerRadius: 16)
    }
}
