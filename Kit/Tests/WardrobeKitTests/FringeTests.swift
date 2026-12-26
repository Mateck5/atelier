import Foundation
import Testing
@testable import WardrobeKit

private let gray: [UInt8] = [128, 126, 118, 255], floor: [UInt8] = [150, 95, 45, 255]

/// A square piece from 100 to 300 on a wood floor. The mask is `extra` pixels too big on every side.
private func scene(piece: [UInt8] = gray, background: [UInt8] = floor, extra: Int = 6, stripe: [UInt8]? = nil) -> (pixels: [UInt8], mask: Mask) {
    let size = 400
    var pixels: [UInt8] = [], alpha: [UInt8] = []
    for y in 0..<size {
        for x in 0..<size {
            let inside = (100..<300).contains(x) && (100..<300).contains(y)
            if inside, let stripe, x < 112 { pixels += stripe } else { pixels += inside ? piece : background }
            alpha.append((100 - extra..<300 + extra).contains(x) && (100 - extra..<300 + extra).contains(y) ? 255 : 0)
        }
    }
    return (pixels, Mask(width: size, height: size, alpha: alpha))
}
private func at(_ m: Mask, _ x: Int, _ y: Int) -> UInt8 { m.alpha[y * m.width + x] }

@Test func trimsALineOfFloor() {
    let (pixels, mask) = scene()
    let trimmed = mask.trimmingBackground(in: pixels)
    #expect(at(trimmed, 96, 200) == 0)
    #expect(at(trimmed, 200, 303) == 0)
    #expect(at(trimmed, 104, 200) == 255)
    #expect(at(trimmed, 200, 200) == 255)
}

@Test func leavesAGoodEdgeAlone() {
    let (pixels, mask) = scene(extra: 0)
    let trimmed = mask.trimmingBackground(in: pixels)
    #expect(trimmed.alpha.filter { $0 > 127 }.count >= 198 * 198)
}

@Test func keepsAPieceThatMatchesTheFloor() {
    // brown shoes on a brown floor: color can't tell them apart, so nothing is cut
    let (pixels, mask) = scene(piece: [140, 92, 48, 255])
    #expect(mask.trimmingBackground(in: pixels) == mask)
}

@Test func keepsAContrastingTrim() {
    // a navy band along the edge isn't floor
    let (pixels, mask) = scene(stripe: [30, 40, 80, 255])
    #expect(at(mask.trimmingBackground(in: pixels), 104, 200) == 255)
}

@Test func neverEatsFarIntoAPiece() {
    // a floor-colored patch at the edge of the piece: at most a thin line goes
    let (pixels, mask) = scene(extra: 0, stripe: floor)
    #expect(at(mask.trimmingBackground(in: pixels), 111, 200) == 255)
}

@Test func looksPastABlendedOuterEdge() {
    // the outermost two pixels are a mix that matches neither the floor nor the piece
    var (pixels, mask) = scene()
    for y in 94..<306 { for x in 94..<306 where x < 96 || x >= 304 || y < 96 || y >= 304 {
        for (channel, value) in [170, 175, 190].enumerated() { pixels[(y * 400 + x) * 4 + channel] = UInt8(value) }
    } }
    mask = mask.trimmingBackground(in: pixels)
    #expect(at(mask, 94, 200) == 0)
    #expect(at(mask, 98, 200) == 0)
    #expect(at(mask, 104, 200) == 255)
}

@Test func givesATintedEdgeItsColorBack() {
    // fabric at the edge picked up a third of the floor's color
    let (start, mask) = scene(extra: 0, stripe: [135, 116, 94, 255])
    var pixels = start
    mask.removingTint(from: &pixels)
    let i = (200 * 400 + 103) * 4, middle = (200 * 400 + 200) * 4
    #expect(Int(pixels[i]) - Int(pixels[i + 2]) < 20)
    #expect(Array(pixels[middle..<middle + 4]) == gray)
    #expect(Array(pixels[0..<4]) == floor)
}

@Test func keepsTheColorOfAContrastingTrim() {
    let navy: [UInt8] = [30, 40, 80, 255]
    let (start, mask) = scene(extra: 0, stripe: navy)
    var pixels = start
    mask.removingTint(from: &pixels)
    let i = (200 * 400 + 103) * 4
    #expect(Array(pixels[i..<i + 4]) == navy)
}
