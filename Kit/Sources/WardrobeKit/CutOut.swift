// SPDX-License-Identifier: GPL-3.0-or-later
#if canImport(Vision)
import CoreGraphics
import CoreVideo
import Foundation
import Vision

public struct CutOutResult: @unchecked Sendable {
    public var image: CGImage
    /// Width of the body without sleeves, as a share of the whole piece. Used to size it in outfits.
    public var bodyWidth: Double
}

public enum CutOutError: Error, Equatable {
    case nothingFound
}

public enum CutOut {
    private static let padding = 8
    /// A second piece is kept only if it is about as big as the first, like the other shoe of a pair.
    private static let pairShare = 0.35

    /// Finds the clothing in an upright image and tidies its edge. `point` (0...1 from the top left) picks a particular piece.
    public static func run(on image: CGImage, at point: CGPoint? = nil) async throws -> Mask {
        let handler = VNImageRequestHandler(cgImage: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let found = request.results?.first else { throw CutOutError.nothingFound }
        let chosen = choose(in: found.instanceMask, at: point)
        guard !chosen.isEmpty else { throw CutOutError.nothingFound }
        let mask = Mask(try found.generateScaledMaskForImage(forInstances: chosen, from: handler)).cleaned().trimmingBackground(of: image)
        guard mask.bounds != nil else { throw CutOutError.nothingFound }
        return mask
    }

    /// Reads Vision's label map (0 is background, 1 and up are separate things) and picks which to keep.
    static func choose(in labels: CVPixelBuffer, at point: CGPoint?) -> IndexSet {
        CVPixelBufferLockBaseAddress(labels, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(labels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(labels) else { return [] }
        let width = CVPixelBufferGetWidth(labels), height = CVPixelBufferGetHeight(labels), row = CVPixelBufferGetBytesPerRow(labels)
        func label(_ x: Int, _ y: Int) -> Int { Int((base + y * row).assumingMemoryBound(to: UInt8.self)[x]) }

        if let point {
            let x = min(width - 1, max(0, Int(point.x * Double(width)))), y = min(height - 1, max(0, Int(point.y * Double(height))))
            return label(x, y) > 0 ? [label(x, y)] : []
        }
        // Pixels near the middle count for more, so clutter at the edges loses to the piece being scanned.
        var weight: [Int: Double] = [:]
        for y in 0..<height {
            for x in 0..<width where label(x, y) > 0 {
                let dx = Double(x) / Double(width) - 0.5, dy = Double(y) / Double(height) - 0.5
                weight[label(x, y), default: 0] += 1 - min(0.9, (dx * dx + dy * dy).squareRoot() * 1.3)
            }
        }
        let top = weight.values.max() ?? 0
        return IndexSet(weight.filter { $0.value >= top * pairShare }.keys)
    }

    /// Finds the clothing in a camera frame, quickly enough to draw a live outline.
    public static func outline(in frame: CVPixelBuffer) throws -> LiveOutline? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        try VNImageRequestHandler(cvPixelBuffer: frame).perform([request])
        guard let labels = request.results?.first?.instanceMask else { return nil }
        let keep = Set(choose(in: labels, at: nil))
        CVPixelBufferLockBaseAddress(labels, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(labels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(labels) else { return nil }
        let width = CVPixelBufferGetWidth(labels), height = CVPixelBufferGetHeight(labels), row = CVPixelBufferGetBytesPerRow(labels)
        var bytes: [UInt8] = []
        bytes.reserveCapacity(width * height)
        for y in 0..<height { bytes.append(contentsOf: UnsafeRawBufferPointer(start: base + y * row, count: width)) }
        return LiveOutline(labels: bytes, width: width, height: height, keep: keep)
    }

    /// Average brightness of a camera frame, 0...1.
    public static func brightness(of frame: CVPixelBuffer) -> Double {
        CVPixelBufferLockBaseAddress(frame, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(frame, .readOnly) }
        guard CVPixelBufferIsPlanar(frame), let base = CVPixelBufferGetBaseAddressOfPlane(frame, 0) else { return 1 }
        let width = CVPixelBufferGetWidthOfPlane(frame, 0), height = CVPixelBufferGetHeightOfPlane(frame, 0)
        let row = CVPixelBufferGetBytesPerRowOfPlane(frame, 0), bytes = base.assumingMemoryBound(to: UInt8.self)
        var total = 0, count = 0
        for y in stride(from: 0, to: height, by: 16) {
            for x in stride(from: 0, to: width, by: 16) { total += Int(bytes[y * row + x]); count += 1 }
        }
        return count == 0 ? 1 : Double(total) / Double(count) / 255
    }

    /// Draws the kept part of a photo, cropped with a little space around it and with its light adjusted.
    public static func render(_ photo: CGImage, mask: Mask, tone: Tone = Tone()) throws -> CutOutResult {
        guard mask.width == photo.width, mask.height == photo.height, let bounds = mask.bounds else { throw CutOutError.nothingFound }
        let width = bounds.width + padding * 2, height = bounds.height + padding * 2
        guard var pixels = rgba(photo, width: width, height: height,
                                in: CGRect(x: padding - bounds.left, y: height - padding + bounds.top - photo.height, width: photo.width, height: photo.height))
        else { throw CutOutError.nothingFound }
        for y in 0..<height {
            let from = y - padding + bounds.top
            for x in 0..<width {
                let column = x - padding + bounds.left
                let inside = (0..<mask.height).contains(from) && (0..<mask.width).contains(column)
                let alpha = inside ? Int(mask.alpha[from * mask.width + column]) : 0
                let at = (y * width + x) * 4
                for channel in 0..<4 { pixels[at + channel] = UInt8(Int(pixels[at + channel]) * alpha / 255) }
            }
        }
        tone.apply(to: &pixels, width: width, height: height)
        guard let image = makeImage(pixels, width: width, height: height) else { throw CutOutError.nothingFound }
        return CutOutResult(image: image, bodyWidth: mask.bodyWidth)
    }

    /// The whole photo with the cut-away parts faded, for erasing and bringing back.
    public static func workspace(_ photo: CGImage, mask: Mask, maxPixels: Int = 1500) -> CGImage? {
        let scale = min(1, Double(maxPixels) / Double(max(photo.width, photo.height)))
        let size = CGRect(x: 0, y: 0, width: (Double(photo.width) * scale).rounded(), height: (Double(photo.height) * scale).rounded())
        guard let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gray = mask.image, let kept = photo.masking(gray) else { return nil }
        context.setFillColor(CGColor(srgbRed: 0.85, green: 0.89, blue: 0.95, alpha: 1))
        context.fill(size)
        context.setAlpha(0.25)
        context.draw(photo, in: size)
        context.setAlpha(1)
        context.draw(kept, in: size)
        return context.makeImage()
    }

    /// How bright the brightest parts of a photo are, 0...1. Tells a dim room from a dark piece.
    public static func highlight(of photo: CGImage) -> Double {
        let width = 96, height = max(1, 96 * photo.height / max(1, photo.width))
        guard let pixels = rgba(photo, width: width, height: height, in: CGRect(x: 0, y: 0, width: width, height: height)) else { return 1 }
        let levels = stride(from: 0, to: pixels.count, by: 4).map { max(pixels[$0], pixels[$0 + 1], pixels[$0 + 2]) }.sorted()
        return Double(levels[levels.count * 97 / 100]) / 255
    }

    /// The photo with fabric along the piece's edge back in its own color, where the floor had tinted it.
    public static func removingTint(from photo: CGImage, mask: Mask) -> CGImage {
        guard mask.width == photo.width, mask.height == photo.height, var pixels = pixels(of: photo) else { return photo }
        mask.removingTint(from: &pixels)
        return makeImage(pixels, width: photo.width, height: photo.height) ?? photo
    }

    static func pixels(of photo: CGImage) -> [UInt8]? {
        rgba(photo, width: photo.width, height: photo.height, in: CGRect(x: 0, y: 0, width: photo.width, height: photo.height))
    }

    /// The main colors of a finished cut-out, largest first.
    public static func mainColors(of piece: CGImage) -> [ClothingColor] {
        let scale = min(1, 200 / Double(max(piece.width, piece.height)))
        let width = max(1, Int(Double(piece.width) * scale)), height = max(1, Int(Double(piece.height) * scale))
        return ClothingColor.main(in: rgba(piece, width: width, height: height, in: CGRect(x: 0, y: 0, width: width, height: height)) ?? [])
    }

    /// The average color around a point, 0...1 from the top left.
    public static func color(in photo: CGImage, at point: CGPoint) -> ClothingColor? {
        let reach = max(2, photo.width / 150), side = reach * 2 + 1
        let spot = CGRect(x: Int(point.x * CGFloat(photo.width)) - reach, y: Int(point.y * CGFloat(photo.height)) - reach, width: side, height: side)
            .intersection(CGRect(x: 0, y: 0, width: photo.width, height: photo.height))
        guard !spot.isEmpty, let patch = photo.cropping(to: spot),
              let pixels = rgba(patch, width: patch.width, height: patch.height, in: CGRect(x: 0, y: 0, width: patch.width, height: patch.height)) else { return nil }
        func average(_ channel: Int) -> Double {
            stride(from: channel, to: pixels.count, by: 4).reduce(0.0) { $0 + Double(pixels[$1]) } / Double(pixels.count / 4) / 255
        }
        return ClothingColor(red: average(0), green: average(1), blue: average(2))
    }

    private static func rgba(_ image: CGImage, width: Int, height: Int, in rect: CGRect) -> [UInt8]? {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: rect)
            return true
        }
        return drawn ? pixels : nil
    }

    private static func makeImage(_ pixels: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let data = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

extension Mask {
    /// Cuts away a line of floor or sheet left around the piece.
    public func trimmingBackground(of photo: CGImage) -> Mask {
        guard photo.width == width, photo.height == height, let pixels = CutOut.pixels(of: photo) else { return self }
        let trimmed = trimmingBackground(in: pixels)
        return trimmed == self ? self : trimmed.cleaned()
    }

    /// Reads Vision's mask, which is 32-bit float, 0...1.
    init(_ buffer: CVPixelBuffer) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer), row = CVPixelBufferGetBytesPerRow(buffer)
        var alpha = [UInt8](repeating: 0, count: width * height)
        if let base = CVPixelBufferGetBaseAddress(buffer) {
            for y in 0..<height {
                let line = (base + y * row).assumingMemoryBound(to: Float.self)
                for x in 0..<width { alpha[y * width + x] = UInt8(min(1, max(0, line[x])) * 255) }
            }
        }
        self.init(width: width, height: height, alpha: alpha)
    }

    /// The mask as a gray picture, for saving.
    public var image: CGImage? {
        guard let data = CGDataProvider(data: Data(alpha) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue), provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }

    /// Reads a saved mask, scaled to fit the photo it belongs to.
    public init?(_ image: CGImage, width: Int, height: Int) {
        var alpha = [UInt8](repeating: 0, count: width * height)
        let drawn = alpha.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.init(width: width, height: height, alpha: alpha)
    }
}
#endif
