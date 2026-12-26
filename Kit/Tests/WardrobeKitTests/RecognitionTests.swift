import Foundation
import Testing
@testable import WardrobeKit

private func guess(_ type: ClothingType, _ confidence: Double) -> Guess { Guess(type: type, confidence: confidence) }

@Test func correctionMovesSimilarPiecesUp() {
    var corrections = Corrections()
    corrections.learn([1, 0, 0, 0.1], is: .quarterZip)
    let adjusted = corrections.adjust([guess(.sweater, 0.6), guess(.quarterZip, 0.2), guess(.hoodie, 0.1)], for: [0.98, 0.05, 0, 0.12])
    #expect(adjusted.first?.type == .quarterZip)
}

@Test func correctionCanAddATypeTheGuessesMissed() {
    var corrections = Corrections()
    corrections.learn([1, 0, 0], is: .polo)
    #expect(corrections.adjust([guess(.tee, 0.9)], for: [1, 0, 0]).first?.type == .polo)
}

@Test func correctionLeavesDifferentPiecesAlone() {
    var corrections = Corrections()
    corrections.learn([1, 0, 0], is: .quarterZip)
    let guesses = [guess(.jeans, 0.7), guess(.chinos, 0.2)]
    #expect(corrections.adjust(guesses, for: [0.1, 1, 0]).map(\.type) == [.jeans, .chinos])
}

@Test func correctionsSurviveSaving() throws {
    var corrections = Corrections()
    corrections.learn([0, 1], is: .boots)
    let restored = try JSONDecoder().decode(Corrections.self, from: JSONEncoder().encode(corrections))
    #expect(restored.adjust([], for: [0, 1]).first?.type == .boots)
}

@Test func ignoresUnusableFingerprints() {
    var corrections = Corrections()
    corrections.learn([], is: .tee)
    corrections.learn([0, 0], is: .tee)
    #expect(corrections.adjust([guess(.jeans, 0.5)], for: [0, 0]).map(\.type) == [.jeans])
}

@Test func comparesFingerprintsWithDescriptions() {
    let ranked = Guess.rank([1, 0], against: [.tee: [0.9, 0.1], .jeans: [0, 1], .boots: [-1, 0]])
    #expect(ranked.map(\.type) == [.tee, .jeans, .boots])
    #expect(abs(ranked.map(\.confidence).reduce(0, +) - 1) < 0.001)
}

@Test func suggestsReadableNames() {
    #expect(TrialItem.suggestedName(color: "Burgundy", type: .quarterZip) == "Burgundy Quarter-Zip")
    #expect(TrialItem.suggestedName(color: "Black", type: .sunglasses) == "Black Sunglasses")
    #expect(TrialItem.suggestedName(color: "Gray", type: nil) == "Gray Piece")
}

@Test func customNameSurvivesTypeChange() {
    var item = TrialItem()
    item.choose(.sweater, color: "Gray")
    #expect(item.name == "Gray Sweater")
    item.choose(.quarterZip, color: "Gray")
    #expect(item.name == "Gray Quarter-Zip")
    item.rename("  Dad's old zip  ")
    item.choose(.sweater, color: "Gray")
    #expect(item.name == "Dad's old zip")
    item.rename("   ")
    #expect(item.name == "Gray Sweater")
    #expect(!item.nameIsCustom)
}

@Test func everyTypeHasATitleAndGroup() {
    #expect(Set(ClothingType.allCases.map(\.title)).count == ClothingType.allCases.count)
    #expect(Set(ClothingType.allCases.map(\.group)) == Set(ClothingGroup.allCases))
}

@Test func savedTypesNeverDisappear() {
    // every type released up to 0.6
    for name in ["tee", "longSleeve", "polo", "quarterZip", "shirt", "sweater", "fineKnit", "workoutTop", "overshirt", "denimJacket", "bomber", "blazer", "coat", "hoodie", "vest",
                 "jeans", "chinos", "trousers", "shorts", "skirt", "dress", "sneakers", "boots", "dressShoes", "runningShoes", "golfShoes", "sandals", "heels",
                 "bag", "hat", "jewelry", "belt", "tie", "watch", "sunglasses", "scarf"] {
        #expect(ClothingType(rawValue: name) != nil, "\(name) is gone")
    }
}

@Test func everyGroupHasTypes() {
    for group in ClothingGroup.allCases { #expect(!group.types.isEmpty) }
}

@Test func uncommonTypesNeedAClearMatch() {
    // nearly a tie goes to the everyday type, a clear match still wins
    #expect(Guess.rank([1, 0.02], against: [.golfPants: [1, 0.02], .chinos: [1, 0.12]]).first?.type == .chinos)
    #expect(Guess.rank([1, 0], against: [.golfPants: [1, 0], .chinos: [1, 0.6]]).first?.type == .golfPants)
}
