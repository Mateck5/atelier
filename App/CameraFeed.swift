// SPDX-License-Identifier: GPL-3.0-or-later
import AVFoundation
import WardrobeKit

struct CameraFrame: Sendable {
    var outline: LiveOutline?
    var brightness: Double
    var time: Double
}

struct CapturedPhoto: Sendable {
    var data: Data
    /// The color temperature of the room, in kelvins.
    var light: Double?
}

enum CameraError: Error {
    case unavailable, photoFailed
}

/// Runs the camera on its own queue. Frames that arrive while one is being analyzed are dropped.
final class CameraFeed: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()
    let frames: AsyncStream<CameraFrame>

    private let output: AsyncStream<CameraFrame>.Continuation
    private let queue = DispatchQueue(label: "app.atelier.closet.camera")
    private let photos = AVCapturePhotoOutput()
    private let video = AVCaptureVideoDataOutput()
    // Used only on `queue`.
    private var isReady = false
    private var camera: AVCaptureDevice?
    private var lastAnalyzed = 0.0
    private var waiting: [Int64: CheckedContinuation<Data, any Error>] = [:]

    override init() {
        (frames, output) = AsyncStream.makeStream(bufferingPolicy: .bufferingNewest(1))
        super.init()
    }

    func start() async throws {
        try await withCheckedThrowingContinuation { (done: CheckedContinuation<Void, any Error>) in
            queue.async {
                do {
                    try self.setUp()
                    self.session.startRunning()
                    done.resume()
                } catch {
                    done.resume(throwing: error)
                }
            }
        }
    }

    func stop() {
        output.finish()
        queue.async {
            self.session.stopRunning()
            for photo in self.waiting.values { photo.resume(throwing: CameraError.photoFailed) }
            self.waiting = [:]
        }
    }

    func takePhoto() async throws -> CapturedPhoto {
        let light = await roomLight()
        let data = try await withCheckedThrowingContinuation { (photo: CheckedContinuation<Data, any Error>) in
            queue.async {
                guard self.session.isRunning, self.photos.connection(with: .video)?.isActive == true else {
                    photo.resume(throwing: CameraError.photoFailed)
                    return
                }
                let settings = AVCapturePhotoSettings()
                settings.maxPhotoDimensions = self.photos.maxPhotoDimensions
                self.waiting[settings.uniqueID] = photo
                self.photos.capturePhoto(with: settings, delegate: self)
            }
        }
        return CapturedPhoto(data: data, light: light)
    }

    /// What the camera's automatic white balance settled on.
    private func roomLight() async -> Double? {
        await withCheckedContinuation { reading in
            queue.async {
                guard let camera = self.camera else { return reading.resume(returning: nil) }
                var gains = camera.deviceWhiteBalanceGains
                let limit = camera.maxWhiteBalanceGain
                gains.redGain = min(limit, max(1, gains.redGain))
                gains.greenGain = min(limit, max(1, gains.greenGain))
                gains.blueGain = min(limit, max(1, gains.blueGain))
                reading.resume(returning: Double(camera.temperatureAndTintValues(for: gains).temperature))
            }
        }
    }

    private func setUp() throws {
        guard !isReady else { return }
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: camera) else { throw CameraError.unavailable }
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        video.alwaysDiscardsLateVideoFrames = true
        video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
        video.setSampleBufferDelegate(self, queue: queue)
        guard session.canAddInput(input), session.canAddOutput(photos), session.canAddOutput(video) else { throw CameraError.unavailable }
        session.addInput(input)
        session.addOutput(photos)
        session.addOutput(video)
        for connection in [photos.connection(with: .video), video.connection(with: .video)] {
            if let connection, connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
        }
        self.camera = camera
        isReady = true
    }
}

extension CameraFeed: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard time - lastAnalyzed >= 0.12, let frame = CMSampleBufferGetImageBuffer(sample) else { return }
        lastAnalyzed = time
        self.output.yield(CameraFrame(outline: try? CutOut.outline(in: frame), brightness: CutOut.brightness(of: frame), time: time))
    }
}

extension CameraFeed: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: (any Error)?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        let id = photo.resolvedSettings.uniqueID
        queue.async {
            guard let request = self.waiting.removeValue(forKey: id) else { return }
            if let data { request.resume(returning: data) } else { request.resume(throwing: CameraError.photoFailed) }
        }
    }
}
