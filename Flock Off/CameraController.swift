import Foundation
import AVFoundation
import Vision
import UIKit
import CoreImage
import CryptoKit
import Combine

final class CameraController: NSObject, ObservableObject {
    @Published var session = AVCaptureSession()
    @Published var isTorchOn = false
    @Published var lastSavedURL: URL?

    private let output = AVCapturePhotoOutput()
    private let context = CIContext()
    private var speech = AVSpeechSynthesizer()

    func configure() {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            session.commitConfiguration(); return
        }
        if session.canAddInput(input) { session.addInput(input) }
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
        session.startRunning()
    }

    func toggleTorch() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            if device.torchMode == .on {
                device.torchMode = .off
                isTorchOn = false
            } else {
                try device.setTorchModeOn(level: 0.7)
                isTorchOn = true
            }
            device.unlockForConfiguration()
        } catch {
            print("torch error", error)
        }
    }

    func capturePhoto() {
        let settings = AVCapturePhotoSettings()
        if #available(iOS 16.0, *) {
            settings.maxPhotoDimensions = output.maxPhotoDimensions
        }
        output.capturePhoto(with: settings, delegate: self)
    }

    func announceCameraDetected() {
        let utterance = AVSpeechUtterance(string: "Camera detected nearby")
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        speech.speak(utterance)
    }

    private func saveImage(_ uiImage: UIImage, metadata: [String:Any]) {
        guard let data = uiImage.jpegData(compressionQuality: 0.9) else { return }
        let filename = "redacted_\(Int(Date().timeIntervalSince1970)).jpg"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url)
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            let metaURL = url.appendingPathExtension("json")
            let metaObj: [String:Any] = [
                "timestamp": ISO8601DateFormatter().string(from: Date()),
                "sha256": hash,
                "source": "CameraCapture",
                "redaction": metadata
            ]
            let metaData = try JSONSerialization.data(withJSONObject: metaObj, options: [.prettyPrinted])
            try metaData.write(to: metaURL)
            DispatchQueue.main.async {
                self.lastSavedURL = url
            }
            Task { try? await self.mirrorToCloud(url: url, meta: metaObj) }
        } catch {
            print("save error", error)
        }
    }

    private func mirrorToCloud(url: URL, meta: [String:Any]) async throws {
        let mirror = AuditCloudMirror.shared
        try await mirror.saveAuditEntryWithAsset(action: .generatedEvidenceImage, fileURL: url, details: meta)
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error { print("photo error", error); return }
        guard let data = photo.fileDataRepresentation(), let img = UIImage(data: data) else { return }
        performRedaction(on: img) { redactedImage, info in
            self.saveImage(redactedImage, metadata: info)
            self.announceCameraDetected()
        }
    }

    private func performRedaction(on image: UIImage, completion: @escaping (UIImage, [String:Any]) -> Void) {
        guard let cg = image.cgImage else { completion(image, [:]); return }
        let ciImage = CIImage(cgImage: cg)
        let handler = VNImageRequestHandler(cgImage: cg, orientation: .up, options: [:])

        let faceReq = VNDetectFaceRectanglesRequest()
        let textReq = VNRecognizeTextRequest()
        textReq.recognitionLevel = .fast
        textReq.usesLanguageCorrection = false

        do {
            try handler.perform([faceReq, textReq])
            var boxes: [CGRect] = []
            if let faces = faceReq.results { boxes += faces.map { $0.boundingBox } }
            if let results = textReq.results { boxes += results.map { $0.boundingBox } }
            let ui = blurRegions(in: ciImage, boxes: boxes, original: image)
            let info: [String:Any] = [
                "faceCount": faceReq.results?.count ?? 0,
                "textRegions": textReq.results?.count ?? 0,
                "boundingBoxes": boxes.map { ["x": $0.origin.x, "y": $0.origin.y, "w": $0.size.width, "h": $0.size.height] }
            ]
            completion(ui, info)
        } catch {
            print("vision error", error)
            completion(image, [:])
        }
    }

    private func blurRegions(in ciImage: CIImage, boxes: [CGRect], original: UIImage) -> UIImage {
        let width = ciImage.extent.width
        let height = ciImage.extent.height

        let gaussian = CIFilter.gaussianBlur()
        gaussian.radius = 12
        gaussian.inputImage = ciImage
        guard let blurred = gaussian.outputImage else { return original }

        var mask = CIImage(color: .clear).cropped(to: ciImage.extent)
        for box in boxes {
            let rect = CGRect(x: box.origin.x * width, y: box.origin.y * height, width: box.size.width * width, height: box.size.height * height)
            let color = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: 1)).cropped(to: rect)
            mask = color.composited(over: mask)
        }

        let composite = CIFilter.blendWithMask()
        composite.inputImage = blurred
        composite.backgroundImage = ciImage
        composite.maskImage = mask
        guard let output = composite.outputImage else { return original }
        let cg = context.createCGImage(output, from: output.extent)!
        return UIImage(cgImage: cg, scale: original.scale, orientation: original.imageOrientation)
    }
}
