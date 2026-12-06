import AVFoundation
import SwiftUI
import UIKit

/// Native AVFoundation camera session controller with flash toggle, photo capture, and safe Simulator fallback.
@MainActor
final class CameraManager: NSObject, ObservableObject {
    enum AuthorizationState {
        case unknown
        case authorized
        case denied
        case unavailable
    }

    @Published private(set) var authState: AuthorizationState = .unknown
    @Published private(set) var isSessionRunning: Bool = false
    @Published var isFlashEnabled: Bool = false
    @Published private(set) var isFlashSupported: Bool = false
    @Published private(set) var capturedImage: UIImage?
    @Published private(set) var errorMessage: String?

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "com.nutriai.camera.session")
    private var isConfigured = false

    func checkPermissionsAndConfigure() {
        #if targetEnvironment(simulator)
        authState = .unavailable
        return
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authState = .authorized
            configureAndStartSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    guard let self else { return }
                    self.authState = granted ? .authorized : .denied
                    if granted {
                        self.configureAndStartSession()
                    }
                }
            }
        case .denied, .restricted:
            authState = .denied
        @unknown default:
            authState = .unavailable
        }
        #endif
    }

    private func configureAndStartSession() {
        let captureSession = self.session
        let output = self.photoOutput
        let alreadyConfigured = self.isConfigured

        sessionQueue.async { [weak self] in
            if !alreadyConfigured {
                captureSession.beginConfiguration()
                captureSession.sessionPreset = .photo

                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                      let input = try? AVCaptureDeviceInput(device: device),
                      captureSession.canAddInput(input) else {
                    captureSession.commitConfiguration()
                    Task { @MainActor in
                        self?.authState = .unavailable
                        self?.errorMessage = "Rear camera is unavailable on this device."
                    }
                    return
                }

                captureSession.addInput(input)

                if captureSession.canAddOutput(output) {
                    captureSession.addOutput(output)
                }

                captureSession.commitConfiguration()

                let hasFlash = device.hasFlash
                Task { @MainActor in
                    self?.isConfigured = true
                    self?.isFlashSupported = hasFlash
                }
            }

            if !captureSession.isRunning {
                captureSession.startRunning()
            }
            Task { @MainActor in
                self?.isSessionRunning = captureSession.isRunning
            }
        }
    }

    func stopSession() {
        let captureSession = self.session
        sessionQueue.async { [weak self] in
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
            Task { @MainActor in
                self?.isSessionRunning = false
            }
        }
    }

    func capturePhoto() {
        guard authState == .authorized else { return }
        let settings = AVCapturePhotoSettings()
        if isFlashSupported && photoOutput.supportedFlashModes.contains(.on) {
            settings.flashMode = isFlashEnabled ? .on : .off
        }
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func retake() {
        capturedImage = nil
        errorMessage = nil
        if authState == .authorized && !session.isRunning {
            configureAndStartSession()
        }
    }

    func setImportedImage(_ image: UIImage) {
        capturedImage = image
        errorMessage = nil
    }
}

extension CameraManager: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            Task { @MainActor in
                self.errorMessage = "Photo capture failed: \(error.localizedDescription)"
            }
            return
        }
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            Task { @MainActor in
                self.errorMessage = "Unable to decode captured photograph."
            }
            return
        }
        Task { @MainActor in
            self.capturedImage = image
        }
    }
}

// MARK: - SwiftUI Camera Preview Representable

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }
}
