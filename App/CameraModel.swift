// SPDX-License-Identifier: GPL-3.0-or-later
import AVFoundation
import Observation
import WardrobeKit

/// Turns what the camera sees into hints and photos.
@MainActor @Observable
final class CameraModel {
    enum State { case starting, running, denied, unavailable }

    private(set) var state = State.starting
    private(set) var hint = ScanHint.findPiece
    private(set) var outline: LiveOutline?
    private(set) var count = 0
    private(set) var isCapturing = false
    var problem: String?
    var autoCapture = true

    let feed = CameraFeed()
    private let library: Library
    private var detector = SteadyDetector()

    init(library: Library) {
        self.library = library
    }

    /// Runs until the scanner closes.
    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            state = .denied
            return
        }
        do {
            try await feed.start()
        } catch {
            state = .unavailable
            return
        }
        state = .running
        var first: Double?, last = 0.0, seen = 0
        for await frame in feed.frames {
            handle(frame)
            first = first ?? frame.time
            last = frame.time
            seen += 1
        }
        if let first, last - first > 2 { ScanStats.recordOutline(framesPerSecond: Double(seen - 1) / (last - first)) }
    }

    func stop() {
        feed.stop()
    }

    func capture() async {
        guard state == .running, !isCapturing else { return }
        isCapturing = true
        defer { isCapturing = false }
        detector.captured()
        do {
            let photo = try await feed.takePhoto()
            if await library.add(photo: photo.data, light: photo.light) { count += 1 } else { problem = library.problem }
        } catch {
            problem = "Couldn\u{2019}t take that photo. Try again."
        }
    }

    private func handle(_ frame: CameraFrame) {
        outline = frame.outline
        guard !isCapturing else { return }
        hint = detector.update(FrameReading(box: frame.outline?.box, brightness: frame.brightness, time: frame.time))
        if hint == .capture, autoCapture { Task { await capture() } }
    }
}
