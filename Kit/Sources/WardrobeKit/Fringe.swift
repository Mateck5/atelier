// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The band of pixels just inside the edge of a piece, and how much of each one is really background.
///
/// Each pixel's tint is placed on a line from the fabric further in (0) to the background just outside (1).
/// Where the piece and the background look alike, or a color lies off that line, such as a contrasting trim, it counts as fabric.
private struct Fringe {
    /// Pixels by distance from the edge, outermost first.
    let rings: [[Int]]
    let depth: [Int16]
    /// 0 fabric ... 1 background, evened out over neighboring pixels.
    private(set) var share: [Int: Float] = [:]
    let outside: ColorMap, inside: ColorMap
    private let width: Int, height: Int

    init(mask: Mask, pixels: [UInt8]) {
        let width = mask.width, height = mask.height, alpha = mask.alpha
        let limit = max(8, max(width, height) / 100)
        self.width = width
        self.height = height
        var rings: [[Int]] = []
        var depth = [Int16](repeating: 0, count: alpha.count) // 0: outside, or further in than the band
        var ring: [Int] = []
        for pixel in alpha.indices where alpha[pixel] > 0 {
            var isEdge = false
            Self.neighbors(pixel, width, height) { if alpha[$0] == 0 { isEdge = true } }
            if isEdge { depth[pixel] = 1; ring.append(pixel) }
        }
        while !ring.isEmpty, rings.count < limit {
            rings.append(ring)
            let level = Int16(rings.count + 1)
            var next: [Int] = []
            for pixel in ring {
                Self.neighbors(pixel, width, height) { if alpha[$0] > 0, depth[$0] == 0 { depth[$0] = level; next.append($0) } }
            }
            ring = next
        }
        for pixel in ring { depth[pixel] = 0 }
        let band = depth
        self.depth = band
        self.rings = rings
        outside = ColorMap(pixels, width, height) { alpha[$0] == 0 }
        inside = ColorMap(pixels, width, height) { band[$0] == 0 && alpha[$0] > 0 }

        let inside = inside, outside = outside
        var raw = [Float](repeating: 0, count: alpha.count)
        for pixel in rings.joined() { raw[pixel] = Self.share(Tint(pixels, pixel), inside.tint(at: pixel), outside.tint(at: pixel)) }
        let reach = max(1, limit / 6)
        share.reserveCapacity(rings.reduce(0) { $0 + $1.count })
        for pixel in rings.joined() {
            let x = pixel % width, y = pixel / width
            var sum: Float = 0, count: Float = 0
            for row in max(0, y - reach)...min(height - 1, y + reach) {
                for column in max(0, x - reach)...min(width - 1, x + reach) where depth[row * width + column] > 0 {
                    sum += raw[row * width + column]
                    count += 1
                }
            }
            share[pixel] = sum / count
        }
    }

    static func neighbors(_ pixel: Int, _ width: Int, _ height: Int, _ visit: (Int) -> Void) {
        let x = pixel % width
        if x > 0 { visit(pixel - 1) }
        if x < width - 1 { visit(pixel + 1) }
        if pixel >= width { visit(pixel - width) }
        if pixel < width * (height - 1) { visit(pixel + width) }
    }

    private static func share(_ color: Tint, _ fabric: Tint?, _ background: Tint?) -> Float {
        guard let fabric, let background else { return 0 }
        let line = (background.red - fabric.red, background.blue - fabric.blue), length = line.0 * line.0 + line.1 * line.1
        guard length > 0.004 else { return 0 }
        let offset = (color.red - fabric.red, color.blue - fabric.blue)
        let along = (offset.0 * line.0 + offset.1 * line.1) / length
        let aside = abs(offset.0 * line.1 - offset.1 * line.0) / length
        return along > 0 && aside < 0.6 ? min(1, along) : 0
    }
}

extension Mask {
    /// Cuts away a thin line of background left along the edge. Takes the photo's RGBA pixels.
    func trimmingBackground(in pixels: [UInt8]) -> Mask {
        guard pixels.count == width * height * 4 else { return self }
        let fringe = Fringe(mask: self, pixels: pixels)
        var result = alpha
        // From the inside out: whatever lies outside a cut pixel goes with it, even a blend that matches neither side.
        for (index, ring) in fringe.rings.enumerated().reversed() {
            for pixel in ring {
                var deeper = 0, cut = 0
                Fringe.neighbors(pixel, width, height) { if fringe.depth[$0] > index + 1 { deeper += 1; if result[$0] == 0 { cut += 1 } } }
                if fringe.share[pixel, default: 0] > 0.55 || (deeper > 0 && cut == deeper) { result[pixel] = 0 }
            }
        }
        return result == alpha ? self : Mask(width: width, height: height, alpha: result)
    }

    /// Gives fabric along the edge its own color back where background light or a blurry edge has tinted it.
    func removingTint(from pixels: inout [UInt8]) {
        guard pixels.count == width * height * 4 else { return }
        let fringe = Fringe(mask: self, pixels: pixels)
        for (pixel, share) in fringe.share where share > 0.08 {
            guard let fabric = fringe.inside.color(at: pixel) else { continue }
            let i = pixel * 4
            let light = 0.3 * Float(pixels[i]) + 0.59 * Float(pixels[i + 1]) + 0.11 * Float(pixels[i + 2])
            let fabricLight = max(0.02, 0.3 * fabric.x + 0.59 * fabric.y + 0.11 * fabric.z)
            let amount = min(1, share * 4)
            for channel in 0..<3 {
                let own = Float(pixels[i + channel])
                pixels[i + channel] = UInt8(min(255, max(0, own + (fabric[channel] / fabricLight * light - own) * amount)))
            }
        }
    }
}

/// A color without its brightness, so floor in shadow still counts as floor.
private struct Tint {
    var red: Float, blue: Float

    init(red: Float, green: Float, blue: Float) {
        let sum = red + green + blue + 0.06
        self.red = red / sum
        self.blue = blue / sum
    }

    init(_ pixels: [UInt8], _ pixel: Int) {
        self.init(red: Float(pixels[pixel * 4]) / 255, green: Float(pixels[pixel * 4 + 1]) / 255, blue: Float(pixels[pixel * 4 + 2]) / 255)
    }
}

/// The average color of chosen pixels in each area of a photo.
private struct ColorMap {
    private static let size = 48
    private var sums: [SIMD4<Float>]
    private let width: Int, height: Int

    init(_ pixels: [UInt8], _ width: Int, _ height: Int, where isChosen: (Int) -> Bool) {
        let n = Self.size
        self.width = width
        self.height = height
        var sums = [SIMD4<Float>](repeating: .zero, count: n * n)
        let step = max(1, max(width, height) / 800)
        for y in stride(from: 0, to: height, by: step) {
            for x in stride(from: 0, to: width, by: step) where isChosen(y * width + x) {
                let i = (y * width + x) * 4
                sums[y * n / height * n + x * n / width] += SIMD4(Float(pixels[i]) / 255, Float(pixels[i + 1]) / 255, Float(pixels[i + 2]) / 255, 1)
            }
        }
        self.sums = sums
        for y in 0..<n {
            for x in 0..<n {
                var sum = SIMD4<Float>.zero
                for row in max(0, y - 2)...min(n - 1, y + 2) { for column in max(0, x - 2)...min(n - 1, x + 2) { sum += sums[row * n + column] } }
                self.sums[y * n + x] = sum
            }
        }
    }

    func color(at pixel: Int) -> SIMD3<Float>? {
        let sum = sums[(pixel / width) * Self.size / height * Self.size + (pixel % width) * Self.size / width]
        return sum.w > 0 ? SIMD3(sum.x, sum.y, sum.z) / sum.w : nil
    }

    func tint(at pixel: Int) -> Tint? { color(at: pixel).map { Tint(red: $0.x, green: $0.y, blue: $0.z) } }
}
