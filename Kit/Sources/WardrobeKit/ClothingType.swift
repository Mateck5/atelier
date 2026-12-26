// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum ClothingGroup: String, CaseIterable, Codable, Sendable {
    case tops, layers, bottoms, dresses, shoes, accessories
    public var title: String { rawValue.capitalized }
}

public enum ClothingType: String, CaseIterable, Codable, Sendable {
    case tee, longSleeve, polo, quarterZip, shirt, sweater, fineKnit, workoutTop
    case overshirt, denimJacket, bomber, blazer, coat, hoodie, vest
    case jeans, chinos, trousers, shorts, skirt, dress
    case sneakers, boots, dressShoes, runningShoes, golfShoes, sandals, heels
    case bag, hat, jewelry, belt, tie, watch, sunglasses, scarf

    public var title: String {
        switch self {
        case .tee: "T-Shirt"
        case .longSleeve: "Long-Sleeve Tee"
        case .polo: "Polo"
        case .quarterZip: "Quarter-Zip"
        case .shirt: "Shirt"
        case .sweater: "Sweater"
        case .fineKnit: "Fine Knit"
        case .workoutTop: "Workout Top"
        case .overshirt: "Overshirt"
        case .denimJacket: "Denim Jacket"
        case .bomber: "Bomber"
        case .blazer: "Blazer"
        case .coat: "Coat"
        case .hoodie: "Hoodie"
        case .vest: "Vest"
        case .jeans: "Jeans"
        case .chinos: "Chinos"
        case .trousers: "Dress Pants"
        case .shorts: "Shorts"
        case .skirt: "Skirt"
        case .dress: "Dress"
        case .sneakers: "Sneakers"
        case .boots: "Boots"
        case .dressShoes: "Dress Shoes"
        case .runningShoes: "Running Shoes"
        case .golfShoes: "Golf Shoes"
        case .sandals: "Sandals"
        case .heels: "Heels"
        case .bag: "Bag"
        case .hat: "Hat"
        case .jewelry: "Jewelry"
        case .belt: "Belt"
        case .tie: "Tie"
        case .watch: "Watch"
        case .sunglasses: "Sunglasses"
        case .scarf: "Scarf"
        }
    }

    public var group: ClothingGroup {
        switch self {
        case .tee, .longSleeve, .polo, .quarterZip, .shirt, .sweater, .fineKnit, .workoutTop: .tops
        case .overshirt, .denimJacket, .bomber, .blazer, .coat, .hoodie, .vest: .layers
        case .jeans, .chinos, .trousers, .shorts, .skirt: .bottoms
        case .dress: .dresses
        case .sneakers, .boots, .dressShoes, .runningShoes, .golfShoes, .sandals, .heels: .shoes
        case .bag, .hat, .jewelry, .belt, .tie, .watch, .sunglasses, .scarf: .accessories
        }
    }
}
