import SwiftUI
import VisionKit
import AVFoundation

struct CameraFullScreenView: View {
    let initialFromCurrency: String
    let initialToCurrency: String
    let onValueSelected: (_ value: Double, _ fromCurrency: String, _ toCurrency: String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var fromCurrency: String
    @State private var toCurrency: String
    @State private var showFromPicker = false
    @State private var showToPicker = false

    init(
        initialFromCurrency: String,
        initialToCurrency: String,
        onValueSelected: @escaping (_ value: Double, _ fromCurrency: String, _ toCurrency: String) -> Void
    ) {
        self.initialFromCurrency = initialFromCurrency
        self.initialToCurrency = initialToCurrency
        self.onValueSelected = onValueSelected
        _fromCurrency = State(initialValue: initialFromCurrency)
        _toCurrency = State(initialValue: initialToCurrency)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                scannerContent
            } else if AVCaptureDevice.authorizationStatus(for: .video) == .denied {
                permissionDeniedView
            } else {
                unsupportedView
            }
        }
        .statusBarHidden()
    }

    // MARK: - Scanner Content

    private var scannerContent: some View {
        ZStack {
            CurrencyDataScannerRepresentable { tappedText in
                handleTappedText(tappedText)
            }
            .ignoresSafeArea()

            // UI controls overlay
            VStack {
                topBar
                Spacer()
                hintBar
            }
            .padding()
        }
    }

    // MARK: - Handle Tapped Text

    private func handleTappedText(_ text: String) {
        guard let value = parseNumber(text), value >= 0.01 else { return }
        HapticManager.impact(.medium)
        onValueSelected(value, fromCurrency, toCurrency)
        dismiss()
    }

    // MARK: - Number Parsing

    private func parseNumber(_ string: String) -> Double? {
        // Strip all non-numeric characters except digits, commas, dots, spaces
        let cleaned = string.replacingOccurrences(
            of: #"[^\d,.\s]"#, with: "", options: .regularExpression
        ).trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: " ", with: "")
        guard !cleaned.isEmpty, cleaned.contains(where: { $0.isNumber }) else { return nil }

        let lastComma = cleaned.lastIndex(of: ",")
        let lastDot = cleaned.lastIndex(of: ".")
        var normalized = cleaned

        if let lc = lastComma, let ld = lastDot {
            if lc > ld {
                // European: 1.234,56
                normalized = cleaned.replacingOccurrences(of: ".", with: "")
                    .replacingOccurrences(of: ",", with: ".")
            } else {
                // US: 1,234.56
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            }
        } else if lastComma != nil {
            let parts = cleaned.split(separator: ",")
            if parts.count == 2, parts[1].count == 3 {
                normalized = cleaned.replacingOccurrences(of: ",", with: "")
            } else {
                normalized = cleaned.replacingOccurrences(of: ",", with: ".")
            }
        }

        return Double(normalized)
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

            currencyPairSelector
        }
        .padding(.top, 50)
    }

    // MARK: - Currency Pair Selector

    private var currencyPairSelector: some View {
        HStack(spacing: 6) {
            currencyButton(code: fromCurrency) { showFromPicker = true }

            Image(systemName: "arrow.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white.opacity(0.6))

            currencyButton(code: toCurrency) { showToPicker = true }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Capsule().fill(.black.opacity(0.6)))
        .sheet(isPresented: $showFromPicker) {
            CurrencyPickerSheet(selectedCode: fromCurrency) { code in
                fromCurrency = code
            }
        }
        .sheet(isPresented: $showToPicker) {
            CurrencyPickerSheet(selectedCode: toCurrency) { code in
                toCurrency = code
            }
        }
    }

    private func currencyButton(code: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            let info = CurrencyService.currencyInfo(for: code)
            HStack(spacing: 3) {
                Text(info.flagEmoji)
                    .font(.system(size: 12))
                Text(code)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Hint Bar

    private var hintBar: some View {
        Text(String(localized: "camera.scanHint"))
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Capsule().fill(.black.opacity(0.6)))
            .padding(.bottom, 16)
    }

    // MARK: - Unsupported / Permission Views

    private var unsupportedView: some View {
        VStack(spacing: 24) {
            Image(systemName: "camera.slash.fill")
                .font(.system(size: 56))
                .foregroundStyle(.white.opacity(0.4))

            Text(String(localized: "camera.denied"))
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)

            Text("This device does not support text scanning.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)

            Button { dismiss() } label: {
                Text(String(localized: "button.cancel"))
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

// MARK: - DataScanner with .currency TextContentType

private struct CurrencyDataScannerRepresentable: UIViewControllerRepresentable {
    let onTextTapped: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [
                .text(textContentType: .currency)
            ],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isPinchToZoomEnabled: true,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {
        if !controller.isScanning {
            try? controller.startScanning()
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onTextTapped: onTextTapped)
    }

    class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onTextTapped: (String) -> Void

        init(onTextTapped: @escaping (String) -> Void) {
            self.onTextTapped = onTextTapped
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController,
            didTapOn item: RecognizedItem
        ) {
            switch item {
            case .text(let text):
                onTextTapped(text.transcript)
            default:
                break
            }
        }
    }
}
