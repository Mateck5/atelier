// SPDX-License-Identifier: GPL-3.0-or-later
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public struct PixelBounds: Sendable, Equatable {
    public var left: Int, top: Int, right: Int, bottom: Int
    public var width: Int { right - left + 1 }
    public var height: Int { bottom - top + 1 }
}

/// Which parts of a photo are clothing: 255 is kept, 0 is cut away. Row by row from the top left.
public struct Mask: Sendable, Equatable {
    public let width: Int
    public let height: Int
    public private(set) var alpha: [UInt8]

    public init(width: Int, height: Int, alpha: [UInt8]) {
        precondition(alpha.count == width * height)
        self.width = width
        self.height = height
        self.alpha = alpha
    }

    public var bounds: PixelBounds? {
        var found = PixelBounds(left: width, top: height, right: -1, bottom: -1)
        for y in 0..<height {
            for x in 0..<width where alpha[y * width + x] > 127 {
                found.left = min(found.left, x); found.right = max(found.right, x)
                found.top = min(found.top, y); found.bottom = y
            }
        }
        return found.right < 0 ? nil : found
    }

    /// Width of the body without sleeves, as a share of the whole piece. Used to size it in outfits.
    public var bodyWidth: Double {
        guard let bounds else { return 1 }
        let center = (bounds.left + bounds.right) / 2
        var runs: [Int] = []
        for y in (bounds.top + bounds.height / 2)...(bounds.top + (bounds.height - 1) * 3 / 4 + 1) where y < height {
            let row = y * width
            guard alpha[row + center] > 127 else { continue }
            var from = center, to = center
            while from > bounds.left, alpha[row + from - 1] > 127 { from -= 1 }
            while to < bounds.right, alpha[row + to + 1] > 127 { to += 1 }
            runs.append(to - from + 1)
        }
        guard !runs.isEmpty else { return 1 }
        return Double(runs.sorted()[runs.count / 2]) / Double(bounds.width)
    }

    /// Removes stray specks, fills pinholes and smooths jagged edges.
    public func cleaned() -> Mask {
        var solid = alpha.map { $0 > 127 }
        let pieces = areas(where: solid)
        let largest = pieces.map(\.count).max() ?? 0
        for piece in pieces where piece.count * 50 < largest { for pixel in piece { solid[pixel] = false } }
        for gap in areas(where: solid.map { !$0 }) where gap.count * 600 < largest {
            let touchesEdge = gap.contains { $0 % width == 0 || $0 % width == width - 1 || $0 < width || $0 >= width * (height - 1) }
            if !touchesEdge { for pixel in gap { solid[pixel] = true } }
        }
        let radius = max(2, max(width, height) / 1200)
        var soft = solid.map { $0 ? Float(1) : 0 }
        for _ in 0..<2 { soft = blurred(soft, radius: radius) }
        // Steepening the blurred edge keeps it crisp. Starting above the middle trims the thin rim of background.
        return Mask(width: width, height: height, alpha: soft.map { UInt8(min(1, max(0, ($0 - 0.42) / 0.3)) * 255) })
    }

    /// Takes over what the owner erased or brought back in an older version of this mask. Thin differences along the edge are not
    /// edits, and neither are holes in the middle: the 0.6 cleanup made both by mistake.
    public func keepingEdits(from old: Mask) -> Mask {
        guard old.width == width, old.height == height else { return self }
        let reach = max(6, max(width, height) / 160)
        var result = alpha
        let restored = Self.thickParts(of: zip(old.alpha, alpha).map { $0 > 127 && $1 <= 127 }, width, height, reach)
        for pixel in result.indices where restored[pixel] { result[pixel] = old.alpha[pixel] }
        let erased = Mask(width: width, height: height, alpha: Self.thickParts(of: zip(old.alpha, alpha).map { $0 <= 127 && $1 > 127 }, width, height, reach).map { $0 ? 255 : 0 })
        for area in erased.areas(where: erased.alpha.map { $0 > 0 }) {
            let reachesEdge = area.contains { pixel in
                let x = pixel % width, y = pixel / width
                return x < 2 || y < 2 || x >= width - 2 || y >= height - 2
                    || alpha[pixel - 2] <= 127 || alpha[pixel + 2] <= 127 || alpha[pixel - 2 * width] <= 127 || alpha[pixel + 2 * width] <= 127
            }
            if reachesEdge { for pixel in area { result[pixel] = old.alpha[pixel] } }
        }
        return Mask(width: width, height: height, alpha: result)
    }

    /// Drops everything narrower than about twice `reach`.
    private static func thickParts(of parts: [Bool], _ width: Int, _ height: Int, _ reach: Int) -> [Bool] {
        func sweep(_ input: [Bool], keeps test: (Int, Int) -> Bool) -> [Bool] {
            var totals = [Int32](repeating: 0, count: (width + 1) * (height + 1))
            for y in 0..<height {
                var row: Int32 = 0
                for x in 0..<width {
                    row += input[y * width + x] ? 1 : 0
                    totals[(y + 1) * (width + 1) + x + 1] = totals[y * (width + 1) + x + 1] + row
                }
            }
            var output = input
            for y in 0..<height {
                let top = max(0, y - reach), bottom = min(height, y + reach + 1)
                for x in 0..<width {
                    let left = max(0, x - reach), right = min(width, x + reach + 1)
                    let count = totals[bottom * (width + 1) + right] - totals[top * (width + 1) + right] - totals[bottom * (width + 1) + left] + totals[top * (width + 1) + left]
                    output[y * width + x] = test(Int(count), (bottom - top) * (right - left))
                }
            }
            return output
        }
        let cores = sweep(parts) { count, area in count == area }
        let grown = sweep(cores) { count, _ in count > 0 }
        return zip(grown, parts).map { $0 && $1 }
    }

    /// Erases or brings back a stroke. Points and radius are in pixels.
    public mutating func paint(along points: [CGPoint], radius: Double, visible: Bool) {
        guard let first = points.first else { return }
        var from = first
        for to in points {
            let distance = hypot(Double(to.x - from.x), Double(to.y - from.y))
            let steps = max(1, Int(distance / max(1, radius * 0.3)))
            for step in 0...steps {
                let share = Double(step) / Double(steps)
                dab(x: Double(from.x) + Double(to.x - from.x) * share, y: Double(from.y) + Double(to.y - from.y) * share, radius: radius, visible: visible)
            }
            from = to
        }
    }

    private mutating func dab(x: Double, y: Double, radius: Double, visible: Bool) {
        let top = max(0, Int(y - radius)), bottom = min(height, Int(y + radius) + 2)
        let left = max(0, Int(x - radius)), right = min(width, Int(x + radius) + 2)
        guard top < bottom, left < right else { return }
        for row in top..<bottom {
            for column in left..<right {
                // Solid to within a pixel and a half of the rim, then fading out.
                let strength = min(1, max(0, (radius - hypot(Double(column) - x, Double(row) - y)) / 1.5))
                let index = row * width + column, amount = UInt8(strength * 255)
                alpha[index] = visible ? max(alpha[index], amount) : min(alpha[index], 255 - amount)
            }
        }
    }

    private func areas(where inside: [Bool]) -> [[Int]] {
        var visited = [Bool](repeating: false, count: inside.count)
        var found: [[Int]] = [], stack: [Int] = []
        for first in 0..<inside.count where inside[first] && !visited[first] {
            var area: [Int] = []
            visited[first] = true
            stack.append(first)
            while let pixel = stack.popLast() {
                area.append(pixel)
                let x = pixel % width
                func visit(_ next: Int) {
                    guard inside[next], !visited[next] else { return }
                    visited[next] = true
                    stack.append(next)
                }
                if x > 0 { visit(pixel - 1) }
                if x < width - 1 { visit(pixel + 1) }
                if pixel >= width { visit(pixel - width) }
                if pixel < width * (height - 1) { visit(pixel + width) }
            }
            found.append(area)
        }
        return found
    }

    private func blurred(_ values: [Float], radius: Int) -> [Float] {
        func pass(_ input: [Float], length: Int, lines: Int, step: Int, lineStep: Int) -> [Float] {
            var output = input
            for line in 0..<lines {
                let start = line * lineStep
                var sum: Float = 0
                for i in -radius...radius { sum += input[start + min(length - 1, max(0, i)) * step] }
                for i in 0..<length {
                    output[start + i * step] = sum / Float(radius * 2 + 1)
                    sum += input[start + min(length - 1, i + radius + 1) * step] - input[start + max(0, i - radius) * step]
                }
            }
            return output
        }
        let across = pass(values, length: width, lines: height, step: 1, lineStep: width)
        return pass(across, length: height, lines: width, step: width, lineStep: 1)
    }
}
