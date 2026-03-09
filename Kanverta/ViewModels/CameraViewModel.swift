import AVFoundation
import SwiftUI
import OSLog

@MainActor
@Observable
final class CameraViewModel: NSObject {

    // MARK: - Published State

    var recognizedValues: [ExtractedValue] = []
    var isProcessing = false
    var isCameraActive = false
    var permissionStatus: AVAuthorizationStatus = .notDetermined
    var torchOn = false
    var selectedValue: ExtractedValue?

    // MARK: - Session

    nonisolated(unsafe) let captureSession = AVCaptureSession()

    // MARK: - Private

    private let ocrService: OCRServiceProtocol
    private let _lock = NSLock()
    private nonisolated(unsafe) var _frameCounter = 0
    private let processEveryNthFrame = AppConstants.Camera.processEveryNthFrame
    private nonisolated(unsafe) let ciContext = CIContext()
    private nonisolated(unsafe) let videoOutput = AVCaptureVideoDataOutput()
    private let sessionQueue = DispatchQueue(label: "com.kanverta.camera.session")
    private let processingQueue = DispatchQueue(label: "com.kanverta.camera.processing")
    private var debounceTask: Task<Void, Never>?

    // MARK: - Init

    init(ocrService: OCRServiceProtocol = OCRService()) {
        self.ocrService = ocrService
        super.init()
        checkPermission()
    }

    deinit {
        // Stop capture session on the session queue
        let session = captureSession
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    // MARK: - Permission

    func checkPermission() {
        permissionStatus = AVCaptureDevice.authorizationStatus(for: .video)
        Logger.camera.debug("Camera permission status: \(String(describing: self.permissionStatus.rawValue))")
    }

    func requestPermission() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            Task { @MainActor in
                self?.permissionStatus = granted ? .authorized : .denied
                Logger.camera.info("Camera permission \(granted ? "granted" : "denied")")
                if granted {
                    // startSession() will call setupSession() if inputs are empty
                    self?.startSession()
                }
            }
        }
    }

    // MARK: - Session Lifecycle

    func startSession() {
        guard permissionStatus == .authorized else {
            Logger.camera.warning("Cannot start session: permission not authorized")
            return
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if !self.captureSession.isRunning {
                if self.captureSession.inputs.isEmpty {
                    self.setupSession()
                }
                self.captureSession.startRunning()
                Logger.camera.info("Camera session started")
            }

            Task { @MainActor in
                self.isCameraActive = true
            }
        }
    }

    func stopSession() {
        debounceTask?.cancel()
        sessionQueue.async { [weak self] in
            guard let self else { return }

            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
                Logger.camera.info("Camera session stopped")
            }

            Task { @MainActor in
                self.isCameraActive = false
                self.recognizedValues = []
                if self.torchOn {
                    self.toggleTorch()
                }
            }
        }
    }

    // MARK: - Torch

    func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video),
              device.hasTorch else {
            Logger.camera.warning("Torch not available")
            return
        }

        do {
            try device.lockForConfiguration()
            let newMode: AVCaptureDevice.TorchMode = torchOn ? .off : .on
            if device.isTorchModeSupported(newMode) {
                device.torchMode = newMode
                torchOn = !torchOn
                Logger.camera.debug("Torch toggled: \(self.torchOn ? "on" : "off")")
            }
            device.unlockForConfiguration()
        } catch {
            Logger.camera.error("Failed to toggle torch: \(error.localizedDescription)")
        }
    }

    // MARK: - Private Setup

    private nonisolated func setupSession() {
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .high

        // Input
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            Logger.camera.error("Failed to create camera input")
            captureSession.commitConfiguration()
            return
        }

        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }

        // Configure autofocus
        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isAutoFocusRangeRestrictionSupported {
                device.autoFocusRangeRestriction = .near
            }
            device.unlockForConfiguration()
        } catch {
            Logger.camera.warning("Could not configure autofocus: \(error.localizedDescription)")
        }

        // Output
        videoOutput.setSampleBufferDelegate(self, queue: processingQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true

        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }

        captureSession.commitConfiguration()
        Logger.camera.info("Camera session configured")
    }

    // MARK: - Frame Processing

    private nonisolated func processFrame(_ sampleBuffer: CMSampleBuffer) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }

        Task { @MainActor [weak self] in
            self?.isProcessing = true
        }

        Task {
            do {
                let results = try await ocrService.recognizeText(in: cgImage)
                let values = ocrService.extractConvertibleValues(from: results)

                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.isProcessing = false
                    self.debouncedUpdateValues(values)
                }
            } catch {
                Logger.camera.error("Frame processing error: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.isProcessing = false
                }
            }
        }
    }

    private func debouncedUpdateValues(_ values: [ExtractedValue]) {
        debounceTask?.cancel()
        // Update immediately if values detected; debounce empty results to avoid flickering
        if !values.isEmpty {
            recognizedValues = values
            HapticManager.selection()
        } else {
            debounceTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(300))
                guard !Task.isCancelled else { return }
                self?.recognizedValues = []
            }
        }
    }

    func selectValue(_ value: ExtractedValue) {
        selectedValue = value
        HapticManager.impact(.medium)
        Logger.camera.info("Selected OCR value: \(value.rawText)")
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraViewModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let shouldProcess: Bool = _lock.withLock {
            _frameCounter += 1
            return _frameCounter % processEveryNthFrame == 0
        }
        guard shouldProcess else { return }
        processFrame(sampleBuffer)
    }
}
