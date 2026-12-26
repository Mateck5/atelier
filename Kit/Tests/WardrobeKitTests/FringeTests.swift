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

// MARK: Pieces with several colors, from the owner's 0.6 screenshots

private func paint(_ pixels: inout [UInt8], _ columns: Range<Int>, _ rows: Range<Int>, _ color: [UInt8]) {
    for y in rows { for x in columns { for c in 0..<4 { pixels[(y * 400 + x) * 4 + c] = color[c] } } }
}
private let grayFloor: [UInt8] = [150, 140, 130, 255], navy: [UInt8] = [35, 42, 55, 255]

@Test func keepsASoleTheColorOfTheFloor() {
    var (pixels, mask) = scene(piece: navy, background: grayFloor, extra: 0)
    paint(&pixels, 100..<300, 270..<300, [152, 143, 134, 255])
    #expect(mask.trimmingBackground(in: pixels) == mask)
}

@Test func keepsAThinStrapTheColorOfTheFloor() {
    var (pixels, mask) = scene(piece: [150, 105, 65, 255], background: [70, 50, 45, 255], extra: 0)
    var alpha = mask.alpha
    paint(&pixels, 300..<390, 200..<209, [66, 45, 42, 255])
    for y in 200..<209 { for x in 300..<390 { alpha[y * 400 + x] = 255 } }
    mask = Mask(width: 400, height: 400, alpha: alpha)
    let trimmed = mask.trimmingBackground(in: pixels)
    for x in 310..<390 { #expect(at(trimmed, x, 204) == 255) }
}

@Test func neverWidensAHole() {
    var (pixels, mask) = scene(piece: navy, background: grayFloor, extra: 0)
    paint(&pixels, 180..<220, 180..<220, [150, 140, 128, 255]) // a light insole with a small gap in the mask
    var alpha = mask.alpha
    for y in 197..<203 { for x in 197..<203 { alpha[y * 400 + x] = 0 } }
    mask = Mask(width: 400, height: 400, alpha: alpha)
    #expect(mask.trimmingBackground(in: pixels) == mask)
}

@Test func keepsTheColorOfASole() {
    let sole: [UInt8] = [152, 143, 134, 255]
    var (pixels, mask) = scene(piece: navy, background: grayFloor, extra: 0)
    paint(&pixels, 100..<300, 270..<300, sole)
    mask.removingTint(from: &pixels)
    let i = (297 * 400 + 200) * 4
    #expect(Array(pixels[i..<i + 4]) == sole)
}

@Test func trimsADarkLineAroundAWhiteShirt() {
    // floor and shirt are both colorless, so only brightness tells them apart
    let (pixels, mask) = scene(piece: [215, 214, 210, 255], background: [60, 58, 56, 255], extra: 4)
    let trimmed = mask.trimmingBackground(in: pixels)
    #expect(at(trimmed, 97, 200) == 0)
    #expect(at(trimmed, 103, 200) == 255)
}
