// SPDX-License-Identifier: GPL-3.0-or-later
#if canImport(Vision)
import CoreGraphics
import CoreVideo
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

    /// Cuts out the clothing in an upright image. `point` (0...1 from the top left) picks a particular piece.
    public static func run(on image: CGImage, at point: CGPoint? = nil) async throws -> CutOutResult {
        let handler = VNImageRequestHandler(cgImage: image)
        let request = VNGenerateForegroundInstanceMaskRequest()
        try handler.perform([request])
        guard let found = request.results?.first else { throw CutOutError.nothingFound }
        let chosen = choose(in: found.instanceMask, at: point)
        guard !chosen.isEmpty else { throw CutOutError.nothingFound }
        return try trim(image, mask: found.generateScaledMaskForImage(forInstances: chosen, from: handler))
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

    /// Applies a mask the size of the image, then crops to the piece with a little space around it.
    public static func trim(_ image: CGImage, mask: CVPixelBuffer) throws -> CutOutResult {
        CVPixelBufferLockBaseAddress(mask, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(mask, .readOnly) }
        let width = CVPixelBufferGetWidth(mask), height = CVPixelBufferGetHeight(mask), row = CVPixelBufferGetBytesPerRow(mask)
        guard let base = CVPixelBufferGetBaseAddress(mask), width == image.width, height == image.height else { throw CutOutError.nothingFound }
        func line(_ y: Int) -> UnsafeMutablePointer<Float> { (base + y * row).assumingMemoryBound(to: Float.self) }

        var left = width, right = -1, top = height, bottom = -1
        for y in 0..<height {
            let values = line(y)
            for x in 0..<width where values[x] > 0.5 {
                left = min(left, x); right = max(right, x); top = min(top, y); bottom = y
            }
        }
        guard right >= left, bottom >= top else { throw CutOutError.nothingFound }

        let outWidth = right - left + 1 + padding * 2, outHeight = bottom - top + 1 + padding * 2
        guard let context = CGContext(data: nil, width: outWidth, height: outHeight, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let pixels = context.data?.assumingMemoryBound(to: UInt8.self) else { throw CutOutError.nothingFound }
        // Core Graphics draws from the bottom left, while the mask starts at the top left.
        context.draw(image, in: CGRect(x: padding - left, y: outHeight - padding + top - height, width: width, height: height))
        for y in 0..<outHeight {
            let source = y - padding + top
            let values = (0..<height).contains(source) ? line(source) : nil
            for x in 0..<outWidth {
                let from = x - padding + left
                let alpha = (0..<width).contains(from) ? min(1, max(0, values?[from] ?? 0)) : 0
                let at = y * context.bytesPerRow + x * 4
                for channel in 0..<4 { pixels[at + channel] = UInt8(Float(pixels[at + channel]) * alpha) }
            }
        }
        guard let result = context.makeImage() else { throw CutOutError.nothingFound }

        // The run through the middle of each row skips sleeves, which are separated by gaps.
        let center = (left + right) / 2
        var runs: [Int] = []
        for y in (top + (bottom - top) / 2)...(top + (bottom - top) * 3 / 4) {
            let values = line(y)
            guard values[center] > 0.5 else { continue }
            var from = center, to = center
            while from > left, values[from - 1] > 0.5 { from -= 1 }
            while to < right, values[to + 1] > 0.5 { to += 1 }
            runs.append(to - from + 1)
        }
        let body = runs.isEmpty ? 1 : Double(runs.sorted()[runs.count / 2]) / Double(right - left + 1)
        return CutOutResult(image: result, bodyWidth: body)
    }
}
#endif
