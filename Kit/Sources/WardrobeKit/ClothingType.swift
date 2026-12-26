// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

public enum ClothingGroup: String, CaseIterable, Codable, Sendable {
    case tops, layers, bottoms, onePieces, suits, shoes, bags, jewelry, accessories, swimAndSleep, traditional

    public var title: String {
        switch self {
        case .tops: "Tops"
        case .layers: "Layers"
        case .bottoms: "Bottoms"
        case .onePieces: "Dresses & One-Pieces"
        case .suits: "Suits"
        case .shoes: "Shoes"
        case .bags: "Bags"
        case .jewelry: "Jewelry & Watches"
        case .accessories: "Accessories"
        case .swimAndSleep: "Swim & Sleep"
        case .traditional: "Traditional"
        }
    }

    public var types: [ClothingType] { ClothingType.allCases.filter { $0.group == self } }
}

/// What a piece can be. The names of the cases are saved with people's clothes, so never rename or remove one.
/// The words that recognition looks for are in scripts/model/fashion_model.py.
public enum ClothingType: String, CaseIterable, Codable, Sendable {
    // Tops
    case tee, vNeck, graphicTee, longSleeve, henley, polo, tankTop, shirt, shortSleeveShirt
    case flannel, denimShirt, sweatshirt, hoodie, quarterZip, sweater, fineKnit, turtleneck, sweaterVest
    case jersey, workoutTop, blouse, camisole, cropTop, bodysuit, tunic, corset, offShoulder
    case sportsBra, otherTop
    // Layers
    case cardigan, overshirt, blazer, denimJacket, leatherJacket, bomber, trackJacket, fleece, zipHoodie
    case windbreaker, rainJacket, puffer, parka, coat, trenchCoat, peacoat, vest, cape
    case shawl, kimono, bolero, otherLayer
    // Bottoms
    case jeans, chinos, trousers, cargoPants, corduroys, linenPants, golfPants, joggers, sweatpants
    case trackPants, wideLeg, leggings, capris, shorts, denimShorts, gymShorts, bikeShorts, skirt
    case miniSkirt, midiSkirt, maxiSkirt, skort, otherBottom
    // Dresses & One-Pieces
    case dress, sundress, shirtDress, sweaterDress, cocktailDress, maxiDress, gown, jumpsuit, romper
    case overalls, otherOnePiece
    // Suits
    case suit, suitJacket, suitPants, suitVest, tuxedo, pantsuit, otherSuit
    // Shoes
    case sneakers, highTops, runningShoes, golfShoes, cleats, dressShoes, loafers, boatShoes, slipOns
    case boots, chelseaBoots, hikingBoots, ankleBoots, kneeBoots, cowboyBoots, rainBoots, sandals, slides
    case flipFlops, flats, heels, wedges, clogs, espadrilles, slippers, otherShoes
    // Bags
    case bag, handbag, tote, crossbody, clutch, backpack, briefcase, messengerBag, duffel
    case beltBag, wallet, otherBag
    // Jewelry & Watches
    case jewelry, necklace, chain, bracelet, ring, earrings, watch, brooch, cufflinks
    case tieClip, anklet
    // Accessories
    case belt, tie, bowTie, pocketSquare, suspenders, hat, cap, beanie, bucketHat
    case sunHat, fedora, visor, sunglasses, eyeglasses, scarf, bandana, gloves, golfGlove
    case headband, hairAccessory, tights, umbrella, otherAccessory
    // Swim & Sleep
    case swimTrunks, swimsuit, bikini, rashGuard, coverUp, pajamas, nightgown, robe, loungewear
    // Traditional
    case kurta, sari, lehenga, salwar, sherwani, abaya, thobe, hijab, kimonoRobe
    case hanbok, cheongsam, aoDai, dashiki, kilt, guayabera, otherTraditional

    public var title: String {
        switch self {
        case .tee: "T-Shirt"
        case .vNeck: "V-Neck Tee"
        case .graphicTee: "Graphic Tee"
        case .longSleeve: "Long-Sleeve Tee"
        case .henley: "Henley"
        case .polo: "Polo"
        case .tankTop: "Tank Top"
        case .shirt: "Shirt"
        case .shortSleeveShirt: "Short-Sleeve Shirt"
        case .flannel: "Flannel Shirt"
        case .denimShirt: "Denim Shirt"
        case .sweatshirt: "Sweatshirt"
        case .hoodie: "Hoodie"
        case .quarterZip: "Quarter-Zip"
        case .sweater: "Sweater"
        case .fineKnit: "Fine Knit"
        case .turtleneck: "Turtleneck"
        case .sweaterVest: "Sweater Vest"
        case .jersey: "Sports Jersey"
        case .workoutTop: "Workout Top"
        case .blouse: "Blouse"
        case .camisole: "Camisole"
        case .cropTop: "Crop Top"
        case .bodysuit: "Bodysuit"
        case .tunic: "Tunic"
        case .corset: "Corset Top"
        case .offShoulder: "Off-Shoulder Top"
        case .sportsBra: "Sports Bra"
        case .otherTop: "Other Top"
        case .cardigan: "Cardigan"
        case .overshirt: "Overshirt"
        case .blazer: "Blazer"
        case .denimJacket: "Denim Jacket"
        case .leatherJacket: "Leather Jacket"
        case .bomber: "Bomber"
        case .trackJacket: "Track Jacket"
        case .fleece: "Fleece"
        case .zipHoodie: "Zip Hoodie"
        case .windbreaker: "Windbreaker"
        case .rainJacket: "Rain Jacket"
        case .puffer: "Puffer Jacket"
        case .parka: "Parka"
        case .coat: "Coat"
        case .trenchCoat: "Trench Coat"
        case .peacoat: "Peacoat"
        case .vest: "Vest"
        case .cape: "Cape or Poncho"
        case .shawl: "Shawl or Wrap"
        case .kimono: "Kimono Jacket"
        case .bolero: "Bolero"
        case .otherLayer: "Other Layer"
        case .jeans: "Jeans"
        case .chinos: "Chinos"
        case .trousers: "Dress Pants"
        case .cargoPants: "Cargo Pants"
        case .corduroys: "Corduroys"
        case .linenPants: "Linen Pants"
        case .golfPants: "Golf Pants"
        case .joggers: "Joggers"
        case .sweatpants: "Sweatpants"
        case .trackPants: "Track Pants"
        case .wideLeg: "Wide-Leg Pants"
        case .leggings: "Leggings"
        case .capris: "Capris"
        case .shorts: "Shorts"
        case .denimShorts: "Denim Shorts"
        case .gymShorts: "Gym Shorts"
        case .bikeShorts: "Bike Shorts"
        case .skirt: "Skirt"
        case .miniSkirt: "Mini Skirt"
        case .midiSkirt: "Midi Skirt"
        case .maxiSkirt: "Maxi Skirt"
        case .skort: "Skort"
        case .otherBottom: "Other Bottom"
        case .dress: "Dress"
        case .sundress: "Sundress"
        case .shirtDress: "Shirt Dress"
        case .sweaterDress: "Sweater Dress"
        case .cocktailDress: "Cocktail Dress"
        case .maxiDress: "Maxi Dress"
        case .gown: "Gown"
        case .jumpsuit: "Jumpsuit"
        case .romper: "Romper"
        case .overalls: "Overalls"
        case .otherOnePiece: "Other One-Piece"
        case .suit: "Suit"
        case .suitJacket: "Suit Jacket"
        case .suitPants: "Suit Pants"
        case .suitVest: "Suit Vest"
        case .tuxedo: "Tuxedo"
        case .pantsuit: "Pantsuit"
        case .otherSuit: "Other Suit"
        case .sneakers: "Sneakers"
        case .highTops: "High-Tops"
        case .runningShoes: "Running Shoes"
        case .golfShoes: "Golf Shoes"
        case .cleats: "Cleats"
        case .dressShoes: "Dress Shoes"
        case .loafers: "Loafers"
        case .boatShoes: "Boat Shoes"
        case .slipOns: "Slip-Ons"
        case .boots: "Boots"
        case .chelseaBoots: "Chelsea Boots"
        case .hikingBoots: "Hiking Boots"
        case .ankleBoots: "Ankle Boots"
        case .kneeBoots: "Knee-High Boots"
        case .cowboyBoots: "Cowboy Boots"
        case .rainBoots: "Rain Boots"
        case .sandals: "Sandals"
        case .slides: "Slides"
        case .flipFlops: "Flip-Flops"
        case .flats: "Flats"
        case .heels: "Heels"
        case .wedges: "Wedges"
        case .clogs: "Clogs"
        case .espadrilles: "Espadrilles"
        case .slippers: "Slippers"
        case .otherShoes: "Other Shoes"
        case .bag: "Bag"
        case .handbag: "Handbag"
        case .tote: "Tote"
        case .crossbody: "Crossbody Bag"
        case .clutch: "Clutch"
        case .backpack: "Backpack"
        case .briefcase: "Briefcase"
        case .messengerBag: "Messenger Bag"
        case .duffel: "Duffel Bag"
        case .beltBag: "Belt Bag"
        case .wallet: "Wallet"
        case .otherBag: "Other Bag"
        case .jewelry: "Jewelry"
        case .necklace: "Necklace"
        case .chain: "Chain"
        case .bracelet: "Bracelet"
        case .ring: "Ring"
        case .earrings: "Earrings"
        case .watch: "Watch"
        case .brooch: "Brooch or Pin"
        case .cufflinks: "Cufflinks"
        case .tieClip: "Tie Clip"
        case .anklet: "Anklet"
        case .belt: "Belt"
        case .tie: "Tie"
        case .bowTie: "Bow Tie"
        case .pocketSquare: "Pocket Square"
        case .suspenders: "Suspenders"
        case .hat: "Hat"
        case .cap: "Cap"
        case .beanie: "Beanie"
        case .bucketHat: "Bucket Hat"
        case .sunHat: "Sun Hat"
        case .fedora: "Fedora"
        case .visor: "Visor"
        case .sunglasses: "Sunglasses"
        case .eyeglasses: "Eyeglasses"
        case .scarf: "Scarf"
        case .bandana: "Bandana"
        case .gloves: "Gloves"
        case .golfGlove: "Golf Glove"
        case .headband: "Headband"
        case .hairAccessory: "Hair Accessory"
        case .tights: "Tights"
        case .umbrella: "Umbrella"
        case .otherAccessory: "Other Accessory"
        case .swimTrunks: "Swim Trunks"
        case .swimsuit: "Swimsuit"
        case .bikini: "Bikini"
        case .rashGuard: "Rash Guard"
        case .coverUp: "Cover-Up"
        case .pajamas: "Pajamas"
        case .nightgown: "Nightgown"
        case .robe: "Robe"
        case .loungewear: "Loungewear"
        case .kurta: "Kurta"
        case .sari: "Sari"
        case .lehenga: "Lehenga"
        case .salwar: "Salwar Kameez"
        case .sherwani: "Sherwani"
        case .abaya: "Abaya"
        case .thobe: "Thobe"
        case .hijab: "Hijab"
        case .kimonoRobe: "Kimono"
        case .hanbok: "Hanbok"
        case .cheongsam: "Cheongsam"
        case .aoDai: "Áo Dài"
        case .dashiki: "Dashiki"
        case .kilt: "Kilt"
        case .guayabera: "Guayabera"
        case .otherTraditional: "Other Traditional"
        }
    }

    /// Types few people own, or that are easily confused with an everyday one. They're only guessed when the match is clear.
    public var isUncommon: Bool {
        switch self {
        case .golfPants, .golfGlove, .cleats, .sweaterVest, .guayabera, .corset, .bolero, .kimono, .cape, .shawl, .skort, .capris, .bikeShorts,
             .nightgown, .coverUp, .rashGuard, .swimTrunks, .loungewear, .robe, .tuxedo, .pantsuit, .clogs, .espadrilles, .slippers, .boatShoes,
             .beltBag, .tieClip, .cufflinks, .brooch, .headband, .hairAccessory, .bandana, .pocketSquare, .umbrella, .visor,
             .kurta, .sari, .lehenga, .salwar, .sherwani, .abaya, .thobe, .hijab, .kimonoRobe, .hanbok, .cheongsam, .aoDai, .dashiki, .kilt: true
        default: false
        }
    }

    public var group: ClothingGroup {
        switch self {
        case .tee, .vNeck, .graphicTee, .longSleeve, .henley, .polo, .tankTop, .shirt, .shortSleeveShirt,
             .flannel, .denimShirt, .sweatshirt, .hoodie, .quarterZip, .sweater, .fineKnit, .turtleneck, .sweaterVest,
             .jersey, .workoutTop, .blouse, .camisole, .cropTop, .bodysuit, .tunic, .corset, .offShoulder,
             .sportsBra, .otherTop: .tops
        case .cardigan, .overshirt, .blazer, .denimJacket, .leatherJacket, .bomber, .trackJacket, .fleece, .zipHoodie,
             .windbreaker, .rainJacket, .puffer, .parka, .coat, .trenchCoat, .peacoat, .vest, .cape,
             .shawl, .kimono, .bolero, .otherLayer: .layers
        case .jeans, .chinos, .trousers, .cargoPants, .corduroys, .linenPants, .golfPants, .joggers, .sweatpants,
             .trackPants, .wideLeg, .leggings, .capris, .shorts, .denimShorts, .gymShorts, .bikeShorts, .skirt,
             .miniSkirt, .midiSkirt, .maxiSkirt, .skort, .otherBottom: .bottoms
        case .dress, .sundress, .shirtDress, .sweaterDress, .cocktailDress, .maxiDress, .gown, .jumpsuit, .romper,
             .overalls, .otherOnePiece: .onePieces
        case .suit, .suitJacket, .suitPants, .suitVest, .tuxedo, .pantsuit, .otherSuit: .suits
        case .sneakers, .highTops, .runningShoes, .golfShoes, .cleats, .dressShoes, .loafers, .boatShoes, .slipOns,
             .boots, .chelseaBoots, .hikingBoots, .ankleBoots, .kneeBoots, .cowboyBoots, .rainBoots, .sandals, .slides,
             .flipFlops, .flats, .heels, .wedges, .clogs, .espadrilles, .slippers, .otherShoes: .shoes
        case .bag, .handbag, .tote, .crossbody, .clutch, .backpack, .briefcase, .messengerBag, .duffel,
             .beltBag, .wallet, .otherBag: .bags
        case .jewelry, .necklace, .chain, .bracelet, .ring, .earrings, .watch, .brooch, .cufflinks,
             .tieClip, .anklet: .jewelry
        case .belt, .tie, .bowTie, .pocketSquare, .suspenders, .hat, .cap, .beanie, .bucketHat,
             .sunHat, .fedora, .visor, .sunglasses, .eyeglasses, .scarf, .bandana, .gloves, .golfGlove,
             .headband, .hairAccessory, .tights, .umbrella, .otherAccessory: .accessories
        case .swimTrunks, .swimsuit, .bikini, .rashGuard, .coverUp, .pajamas, .nightgown, .robe, .loungewear: .swimAndSleep
        case .kurta, .sari, .lehenga, .salwar, .sherwani, .abaya, .thobe, .hijab, .kimonoRobe,
             .hanbok, .cheongsam, .aoDai, .dashiki, .kilt, .guayabera, .otherTraditional: .traditional
        }
    }
}
