// SPDX-License-Identifier: GPL-3.0-or-later
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// What the camera saw in one preview frame. The box is normalized to 0...1.
public struct FrameReading: Sendable {
    public var box: CGRect?
    public var brightness: Double
    public var time: Double

    public init(box: CGRect?, brightness: Double, time: Double) {
        self.box = box
        self.brightness = brightness
        self.time = time
    }
}

public enum ScanHint: Sendable, Equatable {
    case findPiece, moveBack, moreLight, holdSteady, capture
}

/// Decides when to take the photo: one piece, fully in frame, lit well enough and held still.
public struct SteadyDetector: Sendable {
    private static let holdTime = 0.8
    private static let clearTime = 0.5
    private static let maxMovement = 0.03
    private static let edgeMargin = 0.01
    private static let minBrightness = 0.18
    private static let tolerance = 1e-6

    private var anchor: CGRect?
    private var steadySince = 0.0
    private var lastBox: CGRect?
    private var capturedBox: CGRect?
    private var clearSince: Double?

    public init() {}

    public mutating func update(_ reading: FrameReading) -> ScanHint {
        lastBox = reading.box
        if waitingForNextPiece(reading) { return .findPiece }
        guard let box = reading.box else { return restart(.findPiece) }
        if reading.brightness < Self.minBrightness { return restart(.moreLight) }
        let safe = CGRect(x: 0, y: 0, width: 1, height: 1).insetBy(dx: Self.edgeMargin, dy: Self.edgeMargin)
        guard safe.contains(box) else { return restart(.moveBack) }
        guard let anchor, Self.movement(anchor, box) <= Self.maxMovement else {
            self.anchor = box
            steadySince = reading.time
            return .holdSteady
        }
        return reading.time - steadySince >= Self.holdTime - Self.tolerance ? .capture : .holdSteady
    }

    /// Call after taking a photo, so the same piece isn't taken again.
    public mutating func captured() {
        capturedBox = lastBox
        clearSince = nil
        anchor = nil
    }

    private mutating func waitingForNextPiece(_ reading: FrameReading) -> Bool {
        guard let capturedBox else { return false }
        if let box = reading.box, Self.overlap(box, capturedBox) >= 0.5 {
            clearSince = nil
            return true
        }
        let since = clearSince ?? reading.time
        clearSince = since
        if reading.time - since < Self.clearTime - Self.tolerance { return true }
        self.capturedBox = nil
        return false
    }

    private mutating func restart(_ hint: ScanHint) -> ScanHint {
        anchor = nil
        return hint
    }

    private static func movement(_ a: CGRect, _ b: CGRect) -> Double {
        let center = hypot(a.midX - b.midX, a.midY - b.midY)
        let size = max(abs(a.width - b.width), abs(a.height - b.height)) / 2
        return Double(max(center, size))
    }

    private static func overlap(_ a: CGRect, _ b: CGRect) -> Double {
        let shared = a.intersection(b)
        guard !shared.isNull else { return 0 }
        let common = shared.width * shared.height
        return Double(common / (a.width * a.height + b.width * b.height - common))
    }
}
