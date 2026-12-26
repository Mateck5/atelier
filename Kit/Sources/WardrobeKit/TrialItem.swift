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
}
