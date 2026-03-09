import SwiftUI
import AVFoundation

struct CameraFullScreenView: View {
    let onValueSelected: (_ value: Double, _ currencyCode: String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = CameraViewModel()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            switch viewModel.permissionStatus {
            case .authorized:
                cameraContent
            case .denied, .restricted:
                permissionDeniedView
            default:
                permissionRequestView
            }
        }
        .statusBarHidden()
    }

    // MARK: - Camera Content

    private var cameraContent: some View {
        GeometryReader { geo in
            ZStack {
                CameraPreviewLayer(session: viewModel.captureSession)
                    .ignoresSafeArea()

                OCROverlayView(
                    values: viewModel.recognizedValues,
                    geometrySize: geo.size
                ) { value in
                    viewModel.selectValue(value)
                    onValueSelected(value.numericValue, value.detectedUnit)
                    dismiss()
                }

                VStack {
                    topBar
                    Spacer()
                    bottomBar
                }
                .padding()
            }
        }
        .onAppear { viewModel.startSession() }
        .onDisappear { viewModel.stopSession() }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button { dismiss() } label: {
                Image(systemName: "xmark")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.5)))
            }
            .accessibilityLabel(String(localized: "button.cancel"))

            Spacer()

            Button { viewModel.toggleTorch() } label: {
                Image(systemName: viewModel.torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(viewModel.torchOn ? Color.kanvertaAmber : .white)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(.black.opacity(0.5)))
            }
            .accessibilityLabel(String(localized: "accessibility.torch"))
        }
        .padding(.top, 8)
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {
        VStack(spacing: 12) {
            if viewModel.isProcessing {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(0.8)
            }

            Text(viewModel.recognizedValues.isEmpty
                 ? String(localized: "camera.pointHint")
                 : String(localized: "camera.detected \(viewModel.recognizedValues.count)"))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Capsule().fill(.black.opacity(0.6)))
        }
        .padding(.bottom, 16)
    }

    // MARK: - Permission Views

    private var permissionRequestView: some View {
        VStack(spacing: 24) {
            Image(systemName: "camera.fill")
                .font(.system(size: 56))
                .foregroundStyle(Color.kanvertaAccent)

            Text(String(localized: "camera.access"))
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)

            Text(String(localized: "camera.accessDescription"))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            Button {
                viewModel.requestPermission()
            } label: {
                Text(String(localized: "camera.allow"))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.kanvertaAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .frame(maxWidth: 260)

            Button { dismiss() } label: {
                Text(String(localized: "camera.notNow"))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 24) {
            Image(systemName: "camera.slash.fill")
                .font(.system(size: 56))
                .foregroundStyle(.white.opacity(0.4))

            Text(String(localized: "camera.denied"))
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            Text(String(localized: "camera.deniedDescription"))
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text(String(localized: "camera.openSettings"))
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Color.kanvertaAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .frame(maxWidth: 260)

            Button { dismiss() } label: {
                Text(String(localized: "button.cancel"))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
    }
}
