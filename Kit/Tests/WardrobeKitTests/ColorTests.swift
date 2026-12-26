import Foundation
import Testing
@testable import WardrobeKit

@Test(arguments: [
    (20, 20, 22, "Black"), (250, 250, 248, "White"), (150, 152, 155, "Gray"), (42, 54, 84, "Navy"), (63, 111, 181, "Blue"), (169, 196, 230, "Light Blue"),
    (31, 143, 134, "Teal"), (63, 122, 85, "Green"), (102, 112, 74, "Olive"), (227, 185, 58, "Yellow"), (217, 119, 47, "Orange"), (200, 69, 59, "Red"),
    (76, 36, 39, "Burgundy"), (233, 169, 180, "Pink"), (122, 75, 154, "Purple"), (107, 65, 40, "Brown"), (193, 148, 95, "Tan"), (239, 230, 210, "Cream"),
    (45, 30, 22, "Brown"),
])
func namesColors(_ red: Int, _ green: Int, _ blue: Int, _ name: String) {
    #expect(ClothingColor(red: Double(red) / 255, green: Double(green) / 255, blue: Double(blue) / 255).name == name)
}

private func pixels(_ parts: [(count: Int, color: [UInt8])]) -> [UInt8] { parts.flatMap { part in (0..<part.count).flatMap { _ in part.color } } }

@Test func mainColorIgnoresStripesAndEmptySpace() {
    let shirt = pixels([(500, [0, 0, 0, 0]), (300, [225, 212, 195, 255]), (90, [30, 28, 40, 255])])
    let colors = ClothingColor.main(in: shirt)
    #expect(colors.first?.name == "Cream")
    #expect(colors.dropFirst().first?.name == "Black")
}

@Test func plainPieceHasOneColor() {
    #expect(ClothingColor.main(in: pixels([(300, [120, 30, 45, 255]), (5, [240, 240, 240, 255])])).count == 1)
    #expect(ClothingColor.main(in: pixels([(50, [0, 0, 0, 0])])).isEmpty)
}

@Test func daylightNeedsNoCorrection() {
    #expect(Tone.warmth(forLight: 5600) == 0)
    #expect(Tone.warmth(forLight: 7500) == 0)
}

@Test func lampLightIsCooledButNotCompletely() {
    let lamp = Tone.warmth(forLight: 2800)
    #expect(lamp < -0.35 && lamp > -0.72)
    #expect(Tone.warmth(forLight: 4000) > lamp)
    #expect(Tone.warmth(forLight: 1500) >= -0.72)
}

@Test func setWhiteMakesATappedGrayNeutral() {
    // the owner's gray sweater as photographed under a warm lamp
    let warmth = Tone.warmth(makingNeutral: ClothingColor(red: 117.0 / 255, green: 108.0 / 255, blue: 93.0 / 255))
    var sweater: [UInt8] = (0..<16).flatMap { _ in [117, 108, 93, 255] as [UInt8] }
    Tone(warmth: warmth).apply(to: &sweater, width: 4, height: 4)
    #expect(abs(Int(sweater[0]) - Int(sweater[2])) <= 3)
}

@Test func setWhiteOnBlackOrStrongColorStaysSafe() {
    #expect(Tone.warmth(makingNeutral: ClothingColor(red: 0, green: 0, blue: 0)) == 0)
    #expect(Tone.warmth(makingNeutral: ClothingColor(red: 1, green: 0.1, blue: 0)) == -1)
}

@Test func whiteShirtInShadeIsStillWhite() {
    // the owner's shirt: mostly shade, with sun across the bottom
    #expect(ClothingColor.main(in: pixels([(300, [192, 191, 186, 255]), (120, [220, 226, 235, 255])])).first?.name == "White")
    #expect(ClothingColor.main(in: pixels([(400, [150, 150, 148, 255]), (30, [190, 190, 188, 255])])).first?.name == "Gray")
}
