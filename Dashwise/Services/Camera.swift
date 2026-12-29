import AVFoundation
import DashwiseKit
import SwiftUI
import UIKit
import Vision

/// The camera for photos of the dash and for reading the car's number.
@MainActor @Observable final class Camera {
    enum Status: Equatable { case starting, ready, refused, missing }
    private(set) var status = Status.starting
    private(set) var hasTorch = false
    var torch = false { didSet { engine.setTorch(torch) } }
    @ObservationIgnored let engine = CameraEngine()

    func start() async {
        if Launch.isDenied { status = .refused; return }
        guard AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil else { status = .missing; return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: break
        case .notDetermined: guard await AVCaptureDevice.requestAccess(for: .video) else { status = .refused; return }
        default: status = .refused; return
        }
        let ok = await engine.start()
        hasTorch = ok.torch
        status = ok.running ? .ready : .missing
    }
    func stop() { engine.stop() }
    func take() async -> UIImage? { await engine.take() }
}

/// Owns the capture session on its own queue.
final class CameraEngine: NSObject, AVCapturePhotoCaptureDelegate, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "camera")
    private let photo = AVCapturePhotoOutput()
    private let video = AVCaptureVideoDataOutput()
    private var device: AVCaptureDevice?
    private var waiting: CheckedContinuation<UIImage?, Never>?
    private var lastRead = Date.distantPast
    /// Called with every text or barcode seen, about twice a second, when set.
    var onText: (@Sendable ([String]) -> Void)?

    func start() async -> (running: Bool, torch: Bool) {
        await withCheckedContinuation { done in
            queue.async {
                if self.session.inputs.isEmpty {
                    guard let d = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back), let input = try? AVCaptureDeviceInput(device: d) else { done.resume(returning: (false, false)); return }
                    self.session.beginConfiguration()
                    self.session.sessionPreset = .photo
                    if self.session.canAddInput(input) { self.session.addInput(input) }
                    if self.session.canAddOutput(self.photo) { self.session.addOutput(self.photo) }
                    if self.session.canAddOutput(self.video) { self.video.alwaysDiscardsLateVideoFrames = true; self.video.setSampleBufferDelegate(self, queue: self.queue); self.session.addOutput(self.video) }
                    self.session.commitConfiguration()
                    self.device = d
                    // Lit symbols on a dark dash: don't let the camera brighten them until they are white.
                    if (try? d.lockForConfiguration()) != nil { d.setExposureTargetBias(max(d.minExposureTargetBias, -0.7)); d.unlockForConfiguration() }
                }
                if !self.session.isRunning { self.session.startRunning() }
                done.resume(returning: (self.session.isRunning, self.device?.hasTorch ?? false))
            }
        }
    }
    func stop() { queue.async { if self.session.isRunning { self.session.stopRunning() } } }
    func setTorch(_ on: Bool) {
        queue.async {
            guard let d = self.device, d.hasTorch, (try? d.lockForConfiguration()) != nil else { return }
            d.torchMode = on ? .on : .off
            d.unlockForConfiguration()
        }
    }
    func take() async -> UIImage? {
        await withCheckedContinuation { done in
            queue.async {
                guard self.session.isRunning, self.waiting == nil else { done.resume(returning: nil); return }
                self.waiting = done
                self.photo.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
            }
        }
    }
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let image = photo.fileDataRepresentation().flatMap(UIImage.init(data:))
        queue.async { self.waiting?.resume(returning: image); self.waiting = nil }
    }
    func captureOutput(_ output: AVCaptureOutput, didOutput buffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let onText, Date.now.timeIntervalSince(lastRead) > 0.5, let pixels = CMSampleBufferGetImageBuffer(buffer) else { return }
        lastRead = .now
        let text = VNRecognizeTextRequest(), bars = VNDetectBarcodesRequest()
        text.recognitionLevel = .accurate; text.usesLanguageCorrection = false
        try? VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .right).perform([text, bars])
        let words = (text.results ?? []).compactMap { $0.topCandidates(1).first?.string } + (bars.results ?? []).compactMap(\.payloadStringValue)
        if !words.isEmpty { onText(words) }
    }
}

struct CameraPreview: UIViewRepresentable {
    final class Layered: UIView { override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self } }
    let session: AVCaptureSession
    func makeUIView(context: Context) -> Layered {
        let v = Layered()
        if let l = v.layer as? AVCaptureVideoPreviewLayer { l.session = session; l.videoGravity = .resizeAspectFill }
        return v
    }
    func updateUIView(_ v: Layered, context: Context) {}
}

/// Finds lights and words in a photo, on the phone.
enum PhotoReader {
    struct Result: Sendable { let reading: PhotoReading; let words: [String] }

    private static let finder: LightFinder? = Bundle.main.url(forResource: "finder", withExtension: "bin").flatMap { try? Data(contentsOf: $0) }.flatMap { try? LightFinder(model: $0) }

    static func read(_ image: UIImage, only: Set<String>?) async -> Result {
        await Task.detached(priority: .userInitiated) {
            guard let small = scaled(image, longest: 1600), let pixels = pixels(small) else { return Result(reading: PhotoReading(lights: [], problem: .nothingLit), words: []) }
            let reading = finder?.read(pixels, only: only) ?? PhotoReading(lights: [], problem: .nothingLit)
            return Result(reading: reading, words: words(small))
        }.value
    }
    /// Turns the photo upright and makes it a sensible size.
    static func scaled(_ image: UIImage, longest: CGFloat) -> CGImage? {
        let k = min(1, longest / max(image.size.width * image.scale, image.size.height * image.scale))
        let size = CGSize(width: (image.size.width * image.scale * k).rounded(), height: (image.size.height * image.scale * k).rounded())
        guard size.width >= 1, size.height >= 1 else { return nil }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1; format.opaque = true; format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }.cgImage
    }
    private static func pixels(_ image: CGImage) -> Pixels? {
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let ok = bytes.withUnsafeMutableBytes { b -> Bool in
            guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? Pixels(width: w, height: h, rgba: bytes) : nil
    }
    private static func words(_ image: CGImage) -> [String] {
        let r = VNRecognizeTextRequest()
        r.recognitionLevel = .accurate
        r.recognitionLanguages = ["en-US"]
        try? VNImageRequestHandler(cgImage: image).perform([r])
        return (r.results ?? []).compactMap { $0.topCandidates(1).first?.string }
    }
    /// The part of a photo around one light.
    static func crop(_ image: UIImage, _ b: Box, room: Double = 0.45) -> UIImage? {
        guard let cg = scaled(image, longest: 1600) else { return nil }
        let w = Double(cg.width), h = Double(cg.height)
        let side = max(b.width * w, b.height * h) * (1 + 2 * room)
        let r = CGRect(x: (b.x + b.width / 2) * w - side / 2, y: (b.y + b.height / 2) * h - side / 2, width: side, height: side).intersection(CGRect(x: 0, y: 0, width: w, height: h))
        return cg.cropping(to: r).map { UIImage(cgImage: $0) }
    }
}
