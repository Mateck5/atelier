// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// The band of pixels just inside the outer edge of a piece, and how much of each one is really background.
///
/// Each pixel's color is placed on a line from the fabric further in (0) to the background just outside (1).
/// Leftover background is a thin line with fabric right behind it. Anything background-colored that goes deeper than the band,
/// such as a gray sole on a gray floor, or that has nothing behind it, such as a strap, is part of the piece and counts as 0.
private struct Fringe {
    /// Pixels by distance from the edge, outermost first.
    let rings: [[Int]]
    let depth: [Int16]
    /// 0 fabric ... 1 background, evened out over neighboring pixels.
    private(set) var share: [Float]
    let inside: ColorMap

    init(mask: Mask, pixels: [UInt8]) {
        let width = mask.width, height = mask.height, alpha = mask.alpha
        let limit = max(8, max(width, height) / 240)

        // Only what's connected to the border of the photo is outside. Gaps within a piece are left alone.
        var isOutside = [Bool](repeating: false, count: alpha.count)
        var stack: [Int] = []
        func enter(_ pixel: Int) { if alpha[pixel] == 0, !isOutside[pixel] { isOutside[pixel] = true; stack.append(pixel) } }
        for x in 0..<width { enter(x); enter((height - 1) * width + x) }
        for y in 0..<height { enter(y * width); enter(y * width + width - 1) }
        while let pixel = stack.popLast() { Self.neighbors(pixel, width, height, enter) }

        var rings: [[Int]] = []
        var depth = [Int16](repeating: 0, count: alpha.count) // 0: outside, or further in than the band
        var ring: [Int] = []
        for pixel in alpha.indices where alpha[pixel] > 0 {
            var isEdge = false
            Self.neighbors(pixel, width, height) { if isOutside[$0] { isEdge = true } }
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
        let outside = ColorMap(pixels, width, height) { isOutside[$0] }
        let inside = ColorMap(pixels, width, height) { band[$0] == 0 && alpha[$0] > 0 }
        self.inside = inside

        var raw = [Float](repeating: 0, count: alpha.count)
        for pixel in rings.joined() { raw[pixel] = Self.share(pixels, pixel, inside.color(at: pixel), outside.color(at: pixel)) }
        let reach = max(1, limit / 6)
        var share = [Float](repeating: 0, count: alpha.count)
        for pixel in rings.joined() {
            let x = pixel % width, y = pixel / width
            var sum: Float = 0, count: Float = 0
            for row in max(0, y - reach)...min(height - 1, y + reach) {
                for column in max(0, x - reach)...min(width - 1, x + reach) where band[row * width + column] > 0 {
                    sum += raw[row * width + column]
                    count += 1
                }
            }
            share[pixel] = sum / count
        }

        // Find background-colored parts that don't end in fabric, then spread that along the edge so cuts never start or stop abruptly.
        var isPiece = [Bool](repeating: false, count: alpha.count)
        var front: [Int] = []
        for (index, ring) in rings.enumerated().reversed() {
            for pixel in ring where share[pixel] > 0.3 {
                var deeper = 0, partOfPiece = false
                Self.neighbors(pixel, width, height) {
                    if alpha[$0] > 0, band[$0] == 0 || band[$0] > index + 1 { deeper += 1 }
                    if isPiece[$0], band[$0] > index + 1 { partOfPiece = true }
                }
                if index == rings.count - 1 || deeper == 0 || partOfPiece { isPiece[pixel] = true; front.append(pixel) }
            }
        }
        for _ in 0..<limit * 3 {
            var next: [Int] = []
            for pixel in front { Self.neighbors(pixel, width, height) { if band[$0] > 0, !isPiece[$0] { isPiece[$0] = true; next.append($0) } } }
            front = next
        }
        for pixel in rings.joined() where isPiece[pixel] { share[pixel] = 0 }
        self.share = share
    }

    static func neighbors(_ pixel: Int, _ width: Int, _ height: Int, _ visit: (Int) -> Void) {
        let x = pixel % width
        if x > 0 { visit(pixel - 1) }
        if x < width - 1 { visit(pixel + 1) }
        if pixel >= width { visit(pixel - width) }
        if pixel < width * (height - 1) { visit(pixel + width) }
    }

    private static func share(_ pixels: [UInt8], _ pixel: Int, _ fabric: SIMD3<Float>?, _ background: SIMD3<Float>?) -> Float {
        guard let fabric, let background else { return 0 }
        // Brightness only counts when the two differ a lot, because folds and shadows change it too.
        let usesLight = abs(light(fabric) - light(background)) > 0.35
        let start = place(fabric, usesLight), line = place(background, usesLight) - start
        let length = (line * line).sum()
        guard length > 0.004 else { return 0 }
        let i = pixel * 4
        let offset = place(SIMD3(Float(pixels[i]), Float(pixels[i + 1]), Float(pixels[i + 2])) / 255, usesLight) - start
        let along = (offset * line).sum() / length
        let aside = offset - line * along
        return along > 0 && (aside * aside).sum() < 0.36 * length ? min(1, along) : 0
    }

    private static func light(_ color: SIMD3<Float>) -> Float { color.sum() / 3 }

    /// A color as its tint, which stays the same in shadow, and its brightness if that's wanted.
    private static func place(_ color: SIMD3<Float>, _ usesLight: Bool) -> SIMD3<Float> {
        let sum = color.sum() + 0.06
        return SIMD3(color.x / sum, color.z / sum, usesLight ? light(color) * 0.5 : 0)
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
                if fringe.share[pixel] > 0.55 || (deeper > 0 && cut == deeper) { result[pixel] = 0 }
            }
        }
        return result == alpha ? self : Mask(width: width, height: height, alpha: result)
    }

    /// Gives fabric along the edge its own color back where background light or a blurry edge has tinted it.
    func removingTint(from pixels: inout [UInt8]) {
        guard pixels.count == width * height * 4 else { return }
        let fringe = Fringe(mask: self, pixels: pixels)
        for pixel in fringe.rings.joined() where fringe.share[pixel] > 0.08 {
            let share = fringe.share[pixel]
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
}
