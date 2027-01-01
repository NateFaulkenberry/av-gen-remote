import AVFoundation
import RemoteCore
import SwiftUI

nonisolated struct DeviceCamera: Camera {
    var access: CameraAccess {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .allowed
        case .notDetermined: .notAsked
        default: .refused
        }
    }

    func ask() async -> Bool { await AVCaptureDevice.requestAccess(for: .video) }
}

/// The camera's picture. It reads QR codes and nothing else, and keeps no picture.
struct CameraPicture: UIViewRepresentable {
    let torch: Bool
    let found: (String) -> Void

    static var hasTorch: Bool { AVCaptureDevice.default(for: .video)?.hasTorch ?? false }

    func makeUIView(context: Context) -> Picture { Picture(found: found) }
    func updateUIView(_ view: Picture, context: Context) { view.setTorch(torch) }
    static func dismantleUIView(_ view: Picture, coordinator: ()) { view.stop() }

    final class Picture: UIView, AVCaptureMetadataOutputObjectsDelegate {
        override static var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

        private let capture = Capture()
        private var found: ((String) -> Void)?
        private let camera = AVCaptureDevice.default(for: .video)

        init(found: @escaping (String) -> Void) {
            self.found = found
            super.init(frame: .zero)
            isAccessibilityElement = false
            guard let layer = layer as? AVCaptureVideoPreviewLayer, let camera, let input = try? AVCaptureDeviceInput(device: camera), capture.session.canAddInput(input) else { return }
            capture.session.addInput(input)
            let codes = AVCaptureMetadataOutput()
            guard capture.session.canAddOutput(codes) else { return }
            capture.session.addOutput(codes)
            codes.setMetadataObjectsDelegate(self, queue: .main)
            if codes.availableMetadataObjectTypes.contains(.qr) { codes.metadataObjectTypes = [.qr] }
            layer.session = capture.session
            layer.videoGravity = .resizeAspectFill
            capture.start()
        }

        @available(*, unavailable) required init?(coder: NSCoder) { nil }

        func setTorch(_ on: Bool) {
            guard let camera, camera.hasTorch, (camera.torchMode == .on) != on, (try? camera.lockForConfiguration()) != nil else { return }
            camera.torchMode = on ? .on : .off
            camera.unlockForConfiguration()
        }

        func stop() {
            found = nil
            capture.stop()
        }

        nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput objects: [AVMetadataObject], from connection: AVCaptureConnection) {
            guard let text = objects.lazy.compactMap({ ($0 as? AVMetadataMachineReadableCodeObject)?.stringValue }).first else { return }
            MainActor.assumeIsolated {
                // The first one only: the camera goes on seeing the code.
                found?(text)
                found = nil
            }
        }
    }
    /// Starting and stopping take time, so they happen on a queue of their own, as Apple asks. The session is set up before
    /// the start and not changed after it, so that it is safe to hand over.
    private nonisolated final class Capture: @unchecked Sendable {
        let session = AVCaptureSession()
        private let queue = DispatchQueue(label: "com.avgen.app.camera")
        func start() { queue.async { self.session.startRunning() } }
        func stop() { queue.async { self.session.stopRunning() } }
    }
}
