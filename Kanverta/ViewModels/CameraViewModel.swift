import AVFoundation
import CoreMotion
import SwiftUI
import OSLog

enum CameraState {
    case preview     // Live camera, waiting for capture
    case processing  // Photo captured, running OCR
    case results     // Showing detected values on captured image
}

@MainActor
@Observable
final class CameraViewModel: NSObject {

    // MARK: - Published State

    var cameraState: CameraState = .preview
    var detectedValues: [ExtractedValue] = []
    var permissionStatus: AVAuthorizationStatus = .notDetermined
    var torchOn = false
    var capturedImage: CGImage?
    var videoFrameSize: CGSize = .zero

    // MARK: - Session

    nonisolated(unsafe) let captureSession = AVCaptureSession()

    // MARK: - Private

    private let ocrService: OCRServiceProtocol
    private let _lock = NSLock()
    private nonisolated(unsafe) var _captureRequested = false
    private nonisolated(unsafe) var _skipFrames = 0
    private nonisolated(unsafe) let ciContext = CIContext()
    private nonisolated(unsafe) let videoOutput = AVCaptureVideoDataOutput()
    private nonisolated(unsafe) let motionManager = CMMotionManager()
    private let sessionQueue = DispatchQueue(label: "com.kanverta.camera.session")
    private let processingQueue = DispatchQueue(label: "com.kanverta.camera.processing")

    // MARK: - Init

    init(ocrService: OCRServiceProtocol = OCRService()) {
        self.ocrService = ocrService
        super.init()
        checkPermission()
    }

    deinit {
        let session = captureSession
        let motion = motionManager
        sessionQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
            motion.stopAccelerometerUpdates()
        }
    }

    // MARK: - Permission

    func checkPermission() {
        permissionStatus = AVCaptureDevice.authorizationStatus(for: .video)
    }

    func requestPermission() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            Task { @MainActor in
                self?.permissionStatus = granted ? .authorized : .denied
                if granted {
                    self?.startSession()
                }
            }
        }
    }

    // MARK: - Session Lifecycle

    func startSession() {
        guard permissionStatus == .authorized else { return }

        // Start accelerometer for reliable orientation detection in portrait-locked app
        if !motionManager.isAccelerometerActive {
            motionManager.accelerometerUpdateInterval = 0.1
            motionManager.startAccelerometerUpdates()
        }

        sessionQueue.async { [weak self] in
            guard let self else { return }

            if !self.captureSession.isRunning {
                if self.captureSession.inputs.isEmpty {
                    self.setupSession()
                }
                self.captureSession.startRunning()
            }
        }
    }

    func stopSession() {
        motionManager.stopAccelerometerUpdates()
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if self.captureSession.isRunning {
                self.captureSession.stopRunning()
            }
            Task { @MainActor in
                if self.torchOn { self.toggleTorch() }
            }
        }
    }

    // MARK: - Actions

    func capturePhoto() {
        cameraState = .processing
        HapticManager.impact(.medium)

        // Determine orientation from accelerometer (reliable even in portrait-locked apps)
        let orientation = detectOrientation()

        sessionQueue.async { [weak self] in
            guard let self else { return }

            // Adjust video rotation based on physical device orientation
            if let connection = self.videoOutput.connection(with: .video) {
                let angle: CGFloat
                switch orientation {
                case .landscapeLeft:  angle = 0
                case .landscapeRight: angle = 180
                default:              angle = 90  // portrait
                }
                if connection.isVideoRotationAngleSupported(angle) {
                    connection.videoRotationAngle = angle
                }
            }

            // Skip 2 frames to ensure rotation is applied, then capture
            self._lock.withLock {
                self._skipFrames = 5
                self._captureRequested = true
            }
        }
    }

    func retake() {
        capturedImage = nil
        detectedValues = []
        cameraState = .preview

        // Reset rotation to portrait for preview
        sessionQueue.async { [weak self] in
            guard let self else { return }
            if let connection = self.videoOutput.connection(with: .video),
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }

    func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video),
              device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            let newMode: AVCaptureDevice.TorchMode = torchOn ? .off : .on
            if device.isTorchModeSupported(newMode) {
                device.torchMode = newMode
                torchOn = !torchOn
            }
            device.unlockForConfiguration()
        } catch {
            Logger.camera.error("Failed to toggle torch: \(error.localizedDescription)")
        }
    }

    // MARK: - Orientation Detection

    /// Detect device orientation from accelerometer data (works in portrait-locked apps)
    private func detectOrientation() -> UIDeviceOrientation {
        guard let data = motionManager.accelerometerData else {
            return .portrait
        }
        let x = data.acceleration.x
        let y = data.acceleration.y

        // Determine orientation from gravity vector
        if abs(x) > abs(y) {
            // Landscape: x dominant
            return x > 0 ? .landscapeRight : .landscapeLeft
        } else {
            // Portrait: y dominant
            return y > 0 ? .portraitUpsideDown : .portrait
        }
    }

    // MARK: - Private Setup

    private nonisolated func setupSession() {
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .high

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            captureSession.commitConfiguration()
            return
        }

        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }

        do {
            try device.lockForConfiguration()
            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            device.unlockForConfiguration()
        } catch {
            Logger.camera.warning("Could not configure autofocus: \(error.localizedDescription)")
        }

        videoOutput.setSampleBufferDelegate(self, queue: processingQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true

        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }

        // Default rotation to portrait
        if let connection = videoOutput.connection(with: .video),
           connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
        }

        captureSession.commitConfiguration()
    }

    // MARK: - Frame Capture & OCR

    private nonisolated func processCapture(_ sampleBuffer: CMSampleBuffer) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return }

        let frameWidth = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let frameHeight = CGFloat(CVPixelBufferGetHeight(pixelBuffer))

        Task {
            do {
                let values = try await ocrService.extractValues(from: cgImage)

                await MainActor.run { [weak self] in
                    guard let self else { return }
                    self.videoFrameSize = CGSize(width: frameWidth, height: frameHeight)
                    self.capturedImage = cgImage
                    self.detectedValues = values
                    self.cameraState = .results
                }
            } catch {
                Logger.camera.error("OCR failed: \(error.localizedDescription)")
                await MainActor.run { [weak self] in
                    self?.cameraState = .preview
                }
            }
        }
    }
}

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraViewModel: AVCaptureVideoDataOutputSampleBufferDelegate {
    nonisolated func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        let shouldCapture = _lock.withLock {
            guard _captureRequested else { return false }
            if _skipFrames > 0 {
                _skipFrames -= 1
                return false
            }
            _captureRequested = false
            return true
        }
        guard shouldCapture else { return }
        processCapture(sampleBuffer)
    }
}
