// SPDX-License-Identifier: GPL-3.0-or-later
import CoreML
import WardrobeKit

/// Works out what a piece is with a fashion model that runs on the phone. Without the model it knows nothing, and the owner chooses.
actor Recognizer {
    private static let size = 224
    private var model: MLModel?
    private var words: [ClothingType: [Float]] = [:]
    private var hasTried = false

    /// Numbers that describe how a piece looks. Nil if the model isn't there or can't run.
    func fingerprint(of piece: CGImage) -> [Float]? {
        load()
        guard let model, let page = Self.page(with: piece),
              let constraint = model.modelDescription.inputDescriptionsByName["image"]?.imageConstraint,
              let value = try? MLFeatureValue(cgImage: page, constraint: constraint),
              let input = try? MLDictionaryFeatureProvider(dictionary: ["image": value]),
              let numbers = try? model.prediction(from: input).featureValue(for: "fingerprint")?.multiArrayValue else { return nil }
        return (0..<numbers.count).map { numbers[$0].floatValue }
    }

    func guesses(for fingerprint: [Float]) -> [Guess] {
        load()
        return Guess.rank(fingerprint, against: words)
    }

    private func load() {
        guard !hasTried else { return }
        hasTried = true
        guard let file = Bundle.main.url(forResource: "FashionImage", withExtension: "mlmodelc"),
              let list = Bundle.main.url(forResource: "FashionWords", withExtension: "json"),
              let saved = try? JSONDecoder().decode([String: [Float]].self, from: Data(contentsOf: list)) else { return }
        words = Dictionary(uniqueKeysWithValues: saved.compactMap { key, value in ClothingType(rawValue: key).map { ($0, value) } })
        model = try? MLModel(contentsOf: file)
    }

    /// The piece centered on white, which is how the model was tested.
    private static func page(with piece: CGImage) -> CGImage? {
        guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let scale = Double(size) / Double(max(piece.width, piece.height))
        let width = Double(piece.width) * scale, height = Double(piece.height) * scale
        context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        context.interpolationQuality = .high
        context.draw(piece, in: CGRect(x: (Double(size) - width) / 2, y: (Double(size) - height) / 2, width: width, height: height))
        return context.makeImage()
    }
}
