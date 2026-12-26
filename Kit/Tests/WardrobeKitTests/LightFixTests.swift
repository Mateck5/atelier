import Foundation
import Testing
@testable import WardrobeKit

private let now = Date(timeIntervalSince1970: 1_000_000)

@Test func setWhiteCarriesOverToThePile() {
    let fix = LightFix(warmth: -0.7, light: 2900, date: now)
    #expect(fix.covers(light: 3000, date: now + 600))
    #expect(fix.covers(light: 2800, date: now - 600))
}

@Test func setWhiteStopsWhenTheLightChanges() {
    let fix = LightFix(warmth: -0.7, light: 2900, date: now)
    #expect(!fix.covers(light: 5200, date: now + 60))
    #expect(!fix.covers(light: 2900, date: now + 3 * 3600))
}

@Test func piecesWithNoLightReadingGoByTime() {
    #expect(LightFix(warmth: -0.7, light: nil, date: now).covers(light: nil, date: now + 600))
    #expect(!LightFix(warmth: -0.7, light: 2900, date: now).covers(light: nil, date: now + 600))
}

@Test func onlyUsableSpotsSetWhite() {
    #expect(ClothingColor(red: 0.6, green: 0.55, blue: 0.48).canSetWhite)
    #expect(!ClothingColor(red: 1, green: 1, blue: 1).canSetWhite)       // blown out, the true color is lost
    #expect(!ClothingColor(red: 0.08, green: 0.07, blue: 0.06).canSetWhite)
    #expect(!ClothingColor(red: 0.8, green: 0.2, blue: 0.1).canSetWhite) // clearly not white or gray
}

@Test func automaticUsesTheRoomLight() {
    #expect(Tone.automatic(photoHighlight: 0.95, light: 2800).warmth == Tone.warmth(forLight: 2800))
    #expect(Tone.automatic(photoHighlight: 0.95).warmth == 0)
}
