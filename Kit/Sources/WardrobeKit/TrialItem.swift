// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// One scanned piece of clothing.
public struct TrialItem: Codable, Identifiable, Sendable, Equatable {
    public var id: UUID
    public var name: String
    public var nameIsCustom: Bool
    public var type: ClothingType?
    public var guessApple: [ClothingType]
    public var guessFashion: [ClothingType]
    public var needsRetake: Bool
    public var created: Date
    /// Light adjustments. Nil until the piece is cut out.
    public var tone: Tone?
    /// Goes up each time the picture changes.
    public var revision: Int?
    /// Main colors, largest first.
    public var colors: [ClothingColor]?
    /// The color temperature of the room when the photo was taken, in kelvins.
    public var light: Double?
    /// Numbers that describe how the piece looks, for comparing it with others.
    public var fingerprint: [Float]?
    /// The color word used in the suggested name.
    public var colorName: String?
    /// Which version of the edge cleanup the cut-out has had.
    public var edges: Int?
    /// When the owner confirmed what the piece is.
    public var reviewed: Date?
    public var isReviewed: Bool { reviewed != nil }

    public init(id: UUID = UUID(), name: String = "", nameIsCustom: Bool = false, type: ClothingType? = nil,
                guessApple: [ClothingType] = [], guessFashion: [ClothingType] = [], needsRetake: Bool = false, created: Date = .now) {
        self.id = id
        self.name = name
        self.nameIsCustom = nameIsCustom
        self.type = type
        self.guessApple = guessApple
        self.guessFashion = guessFashion
        self.needsRetake = needsRetake
        self.created = created
    }

    public static func suggestedName(color: String, type: ClothingType?) -> String {
        "\(color) \(type?.title ?? "Piece")".trimmingCharacters(in: .whitespaces)
    }

    /// Sets what the piece is. A name the owner typed is kept.
    public mutating func choose(_ type: ClothingType?, color: String) {
        self.type = type
        colorName = color
        if !nameIsCustom { name = Self.suggestedName(color: color, type: type) }
    }

    /// An empty name goes back to the suggested one.
    public mutating func rename(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        nameIsCustom = !trimmed.isEmpty
        name = nameIsCustom ? trimmed : Self.suggestedName(color: colorName ?? "", type: type)
    }
}
