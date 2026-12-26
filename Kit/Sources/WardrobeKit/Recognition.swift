// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// What a piece might be. The confidences of a full set of guesses add up to 1.
public struct Guess: Codable, Sendable, Equatable {
    public var type: ClothingType
    public var confidence: Double

    public init(type: ClothingType, confidence: Double) {
        self.type = type
        self.confidence = confidence
    }

    /// Compares a picture's fingerprint with the fingerprint of each type's description, best match first.
    public static func rank(_ fingerprint: [Float], against descriptions: [ClothingType: [Float]]) -> [Guess] {
        let scores = descriptions.compactMap { type, description in similarity(fingerprint, description).map { (type, exp(($0 - 1) * 100) * (type.isUncommon ? 0.3 : 1)) } }
        let total = scores.map(\.1).reduce(0, +)
        guard total > 0 else { return [] }
        return scores.sorted { ($0.1, $1.0.rawValue) > ($1.1, $0.0.rawValue) }.map { Guess(type: $0.0, confidence: $0.1 / total) }
    }
}

/// Remembers what the owner said pieces are, so similar pieces are recognized next time.
public struct Corrections: Codable, Sendable {
    private struct Example: Codable, Sendable {
        var fingerprint: [Float]
        var type: ClothingType
    }

    private static let limit = 500
    private var examples: [Example] = []

    public init() {}

    public mutating func learn(_ fingerprint: [Float], is type: ClothingType) {
        guard similarity(fingerprint, fingerprint) != nil else { return }
        examples.removeAll { $0.fingerprint == fingerprint }
        examples = (examples + [Example(fingerprint: fingerprint, type: type)]).suffix(Self.limit)
    }

    /// Puts the type of the most similar remembered piece first, if one is close enough.
    public func adjust(_ guesses: [Guess], for fingerprint: [Float], closeness: Double = 0.9) -> [Guess] {
        let matches = examples.compactMap { example in similarity(example.fingerprint, fingerprint).map { (example.type, $0) } }
        guard let best = matches.max(by: { $0.1 < $1.1 }), best.1 >= closeness else { return guesses }
        let rest = guesses.filter { $0.type != best.0 }.map { Guess(type: $0.type, confidence: $0.confidence * (1 - best.1)) }
        return [Guess(type: best.0, confidence: best.1)] + rest
    }
}

/// Cosine similarity, or nil when the two can't be compared.
private func similarity(_ a: [Float], _ b: [Float]) -> Double? {
    guard a.count == b.count, !a.isEmpty else { return nil }
    var product = 0.0, lengthA = 0.0, lengthB = 0.0
    for i in a.indices {
        product += Double(a[i]) * Double(b[i])
        lengthA += Double(a[i]) * Double(a[i])
        lengthB += Double(b[i]) * Double(b[i])
    }
    guard lengthA > 0, lengthB > 0 else { return nil }
    return product / (lengthA * lengthB).squareRoot()
}
