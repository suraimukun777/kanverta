import SwiftUI

struct CameraFAB: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "camera.fill")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 56, height: 56)
                .background(
                    Circle()
                        .fill(Color.kanvertaAccent)
                        .shadow(color: Color.kanvertaAccent.opacity(0.4), radius: 8, x: 0, y: 4)
                )
        }
        .accessibilityLabel(String(localized: "accessibility.cameraOCR"))
    }
}

#Preview {
    ZStack {
        Color(.systemGroupedBackground).ignoresSafeArea()
        VStack {
            Spacer()
            HStack {
                Spacer()
                CameraFAB { }
                    .padding()
            }
        }
    }
}
