// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Light adjustments for a cut-out. Zero leaves the picture as it was photographed.
public struct Tone: Codable, Sendable, Equatable {
    /// -1 darker, 1 brighter
    public var brightness: Double
    /// 0...1, evens out light so creases and shaded sides stand out less
    public var shadows: Double
    /// 0...1, softens reflections and hot spots
    public var shine: Double
    /// -1 cooler, 1 warmer
    public var warmth: Double

    public init(brightness: Double = 0, shadows: Double = 0, shine: Double = 0, warmth: Double = 0) {
        self.brightness = brightness
        self.shadows = shadows
        self.shine = shine
        self.warmth = warmth
    }

    /// A gentle fix for every new piece. It never dims highlights, because a white logo looks just like a reflection.
    /// - Parameters:
    ///   - photoHighlight: how bright the brightest parts of the whole photo are, 0...1. Low means a dim room, not a dark piece.
    ///   - light: the color temperature of the room, in kelvins, if the camera recorded it.
    public static func automatic(photoHighlight: Double, light: Double? = nil) -> Tone {
        Tone(brightness: min(0.6, max(0, (0.8 - photoHighlight) * 1.2)), shadows: 0.3, warmth: light.map(warmth(forLight:)) ?? 0)
    }

    private static let warmthStrength = 0.16

    /// Takes most of the yellow out of lamp light, given the color temperature the camera measured (in kelvins).
    /// Some warmth stays on purpose, so that cream doesn't turn white.
    public static func warmth(forLight temperature: Double) -> Double {
        -0.6 * min(1, max(0, (5000 - temperature) / 2300))
    }

    /// The exact correction that turns something known to be white or gray neutral.
    public static func warmth(makingNeutral color: ClothingColor) -> Double {
        let sum = color.red + color.blue
        guard sum > 0.04 else { return 0 }
        return min(1, max(-1, (color.blue - color.red) / sum / warmthStrength))
    }

    /// Adjusts premultiplied RGBA pixels in place.
    public func apply(to pixels: inout [UInt8], width: Int, height: Int) {
        guard self != Tone(), width > 0, height > 0, pixels.count >= width * height * 4 else { return }
        let light = shadows > 0 || shine > 0 ? LightMap(pixels: pixels, width: width, height: height) : nil
        let power = Float(pow(2, -brightness))
        let curve = (0...1023).map { powf(Float($0) / 1023, power) }
        let red = Float(1 + Self.warmthStrength * warmth), blue = Float(1 - Self.warmthStrength * warmth)
        let evenness = Float(shadows) * 0.6, softness = Float(shine) * 0.85

        pixels.withUnsafeMutableBufferPointer { pixel in
            for y in 0..<height {
                for x in 0..<width {
                    let i = (y * width + x) * 4
                    let alpha = Float(pixel[i + 3])
                    guard alpha > 0 else { continue }
                    var r = Float(pixel[i]) / alpha, g = Float(pixel[i + 1]) / alpha, b = Float(pixel[i + 2]) / alpha
                    if let light {
                        let level = max(0.02, light.level(x: x, y: y))
                        var gain = min(1.8, max(0.75, powf(max(0.02, light.average) / level, level < light.average ? evenness : evenness * 0.4)))
                        let ratio = (0.3 * r + 0.59 * g + 0.11 * b) / level
                        if softness > 0, ratio > 1.3 { gain *= (1.3 + (ratio - 1.3) * (1 - softness)) / ratio }
                        r *= gain; g *= gain; b *= gain
                    }
                    r *= red; b *= blue
                    pixel[i] = UInt8(curve[Int(min(1, r) * 1023)] * alpha + 0.5)
                    pixel[i + 1] = UInt8(curve[Int(min(1, g) * 1023)] * alpha + 0.5)
                    pixel[i + 2] = UInt8(curve[Int(min(1, b) * 1023)] * alpha + 0.5)
                }
            }
        }
    }
}

/// How brightly each area of the piece is lit, on a coarse grid.
private struct LightMap {
    private static let size = 32
    private var grid: [Float]
    private let width: Int, height: Int
    var average: Float

    init(pixels: [UInt8], width: Int, height: Int) {
        let n = Self.size
        self.width = width
        self.height = height
        var sum = [Float](repeating: 0, count: n * n), weight = sum
        let step = max(1, max(width, height) / 512)
        for y in stride(from: 0, to: height, by: step) {
            for x in stride(from: 0, to: width, by: step) {
                let i = (y * width + x) * 4, cell = (y * n / height) * n + x * n / width
                sum[cell] += (0.3 * Float(pixels[i]) + 0.59 * Float(pixels[i + 1]) + 0.11 * Float(pixels[i + 2])) / 255
                weight[cell] += Float(pixels[i + 3]) / 255
            }
        }
        average = sum.reduce(0, +) / max(0.001, weight.reduce(0, +))
        // Spreading brightness and coverage together keeps the empty background from counting as dark.
        for _ in 0..<3 {
            sum = Self.spread(sum)
            weight = Self.spread(weight)
        }
        let overall = average
        grid = zip(sum, weight).map { $1 > 0.001 ? $0 / $1 : overall }
    }

    func level(x: Int, y: Int) -> Float {
        let n = Self.size
        let gx = min(Float(n - 1), max(0, (Float(x) + 0.5) * Float(n) / Float(width) - 0.5))
        let gy = min(Float(n - 1), max(0, (Float(y) + 0.5) * Float(n) / Float(height) - 0.5))
        let x0 = Int(gx), y0 = Int(gy), x1 = min(n - 1, x0 + 1), y1 = min(n - 1, y0 + 1)
        let fx = gx - Float(x0), fy = gy - Float(y0)
        let top = grid[y0 * n + x0] * (1 - fx) + grid[y0 * n + x1] * fx
        let bottom = grid[y1 * n + x0] * (1 - fx) + grid[y1 * n + x1] * fx
        return top * (1 - fy) + bottom * fy
    }

    private static func spread(_ values: [Float]) -> [Float] {
        var output = values
        for y in 0..<size {
            for x in 0..<size {
                var sum: Float = 0
                for dy in -2...2 { for dx in -2...2 {
                    let row = y + dy, column = x + dx
                    if row >= 0, row < size, column >= 0, column < size { sum += values[row * size + column] }
                } }
                output[y * size + x] = sum / 25
            }
        }
        return output
    }
}
