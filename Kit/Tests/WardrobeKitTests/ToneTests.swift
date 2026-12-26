import Foundation
import Testing
@testable import WardrobeKit

private func flat(_ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8 = 255, count: Int = 400) -> [UInt8] {
    (0..<count).flatMap { _ in [r, g, b, a] }
}
private func applied(_ tone: Tone, _ pixels: [UInt8], width: Int = 20, height: Int = 20) -> [UInt8] {
    var copy = pixels
    tone.apply(to: &copy, width: width, height: height)
    return copy
}

@Test func noAdjustmentChangesNothing() {
    let pixels = (0..<400).flatMap { i -> [UInt8] in [UInt8(i % 256), UInt8(i / 2 % 256), 90, 255] }
    #expect(applied(Tone(), pixels) == pixels)
}

@Test func brighteningNeverClipsToWhite() {
    let result = applied(Tone(brightness: 1), flat(200, 100, 40))
    #expect(result[0] > 200 && result[0] < 255)
    #expect(result[2] > 40)
}

@Test func warmthMovesRedAndBlueApart() {
    let warm = applied(Tone(warmth: 1), flat(120, 120, 120)), cool = applied(Tone(warmth: -1), flat(120, 120, 120))
    #expect(warm[0] > 120 && warm[2] < 120)
    #expect(cool[0] < 120 && cool[2] > 120)
}

@Test func shadowsEvensOutADarkSide() {
    // left half in shadow
    let pixels = (0..<10_000).flatMap { i -> [UInt8] in i % 100 < 50 ? [60, 60, 60, 255] : [140, 140, 140, 255] }
    let result = applied(Tone(shadows: 1), pixels, width: 100, height: 100)
    let before = 140 - 60, after = Int(result[(50 * 100 + 90) * 4]) - Int(result[(50 * 100 + 10) * 4])
    #expect(after < before * 3 / 4)
}

@Test func shineSoftensAReflection() {
    var pixels = flat(40, 40, 45, count: 10_000)
    for y in 45..<55 { for x in 45..<55 { for c in 0..<3 { pixels[(y * 100 + x) * 4 + c] = 230 } } }
    let result = applied(Tone(shine: 1), pixels, width: 100, height: 100)
    #expect(result[(50 * 100 + 50) * 4] < 160)
    #expect(abs(Int(result[0]) - 40) <= 2)
}

@Test func keepsTransparentEdgesConsistent() {
    // premultiplied: half-transparent mid gray
    let result = applied(Tone(brightness: 1), flat(60, 60, 60, 128))
    #expect(result[3] == 128)
    #expect(result[0] <= 128 && result[0] > 60)
    #expect(applied(Tone(brightness: 1), flat(0, 0, 0, 0)) == flat(0, 0, 0, 0))
}

@Test func automaticBrightensOnlyDimPhotos() {
    #expect(Tone.automatic(photoHighlight: 0.95).brightness == 0)
    #expect(Tone.automatic(photoHighlight: 0.5).brightness > 0.2)
    #expect(Tone.automatic(photoHighlight: 0.05).brightness <= 0.6)
    #expect(Tone.automatic(photoHighlight: 0.5).warmth == 0)
    #expect(Tone.automatic(photoHighlight: 0.5).shine == 0)
}
