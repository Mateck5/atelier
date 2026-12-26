// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public struct ClothingColor: Codable, Sendable, Equatable {
    public var red: Double, green: Double, blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// An everyday name, such as Navy.
    public var name: String {
        let high = max(red, green, blue), low = min(red, green, blue), spread = high - low
        if high < 0.1 || (high < 0.24 && spread < 0.06) { return "Black" }
        let strength = spread / high
        if strength < 0.11 { return high > 0.88 ? "White" : "Gray" }
        var hue = if high == red { (green - blue) / spread } else if high == green { (blue - red) / spread + 2 } else { (red - green) / spread + 4 }
        hue = (hue < 0 ? hue + 6 : hue) * 60

        switch hue {
        case 15..<50:
            if strength < 0.25, high > 0.8 { return "Cream" }
            if high < 0.62 { return hue < 45 ? "Brown" : "Olive" }
            if strength > 0.65 { return hue < 38 ? "Orange" : "Yellow" }
            return "Tan"
        case 50..<95:
            if high < 0.65 { return "Olive" }
            if strength < 0.25 { return "Cream" }
            return hue < 70 ? "Yellow" : "Green"
        case 95..<165: return "Green"
        case 165..<195: return "Teal"
        case 195..<255: return high < 0.4 ? "Navy" : low > 0.55 ? "Light Blue" : "Blue"
        case 255..<310: return "Purple"
        case 310..<335: return "Pink"
        default: return low > 0.5 ? "Pink" : high < 0.55 ? "Burgundy" : "Red"
        }
    }

    /// Whether a spot this color can stand in for white or gray. A blown-out, very dark or strongly colored one can't.
    public var canSetWhite: Bool {
        let high = max(red, green, blue), low = min(red, green, blue)
        return high > 0.2 && high < 0.99 && (high - low) / high < 0.5
    }

    /// Up to three colors that cover a good part of a cut-out, largest first. Takes RGBA pixels.
    public static func main(in pixels: [UInt8]) -> [ClothingColor] {
        var sums: [String: (red: Double, green: Double, blue: Double, count: Double)] = [:]
        var total = 0.0
        let step = max(1, pixels.count / 4 / 20_000) * 4
        for i in stride(from: 0, to: pixels.count - 3, by: step) where pixels[i + 3] > 200 {
            let red = Double(pixels[i]) / 255, green = Double(pixels[i + 1]) / 255, blue = Double(pixels[i + 2]) / 255
            let name = ClothingColor(red: red, green: green, blue: blue).name
            let sum = sums[name] ?? (0, 0, 0, 0)
            sums[name] = (sum.red + red, sum.green + green, sum.blue + blue, sum.count + 1)
            total += 1
        }
        // White in shade measures gray. If the lit part of the same piece is white, it's all white.
        if let gray = sums["Gray"], let white = sums["White"], gray.red + gray.green + gray.blue > gray.count * 3 * 0.68, white.count >= total * 0.08 {
            sums["Gray"] = nil
            sums["White"] = (white.red * gray.count / white.count + white.red, white.green * gray.count / white.count + white.green,
                             white.blue * gray.count / white.count + white.blue, white.count + gray.count)
        }
        return sums.sorted { ($0.value.count, $1.key) > ($1.value.count, $0.key) }
            .filter { $0.value.count >= total * 0.15 }
            .prefix(3)
            .map { ClothingColor(red: $0.value.red / $0.value.count, green: $0.value.green / $0.value.count, blue: $0.value.blue / $0.value.count) }
    }
}
