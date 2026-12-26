// SPDX-License-Identifier: GPL-3.0-or-later
import Observation
import UIKit
import WardrobeKit

/// Edits one piece. Nothing is saved until Save, and the photo itself never changes.
@MainActor @Observable
final class TouchUpModel {
    private(set) var preview: UIImage?
    private(set) var workspace: UIImage?
    private(set) var original: UIImage?
    private(set) var whiteWasSet = false
    private(set) var canUndo = false
    private(set) var isSaving = false
    var problem: String?
    var tone: Tone { didSet { if tone != oldValue { drawPreview() } } }

    private let item: TrialItem
    private let library: Library
    private let startingTone: Tone
    private var photo: CGImage?
    private var mask: Mask?
    private var history: [Mask] = []
    private var automatic = Tone()
    private var small: (photo: CGImage, mask: Mask)?
    private var drawing: Task<Void, Never>?
    private var needsRedraw = false

    init(item: TrialItem, library: Library) {
        self.item = item
        self.library = library
        tone = item.tone ?? Tone()
        startingTone = item.tone ?? Tone()
    }

    var hasChanges: Bool { canUndo || tone != startingTone }

    func open() async {
        guard photo == nil else { return }
        guard let loaded = await Self.load(photo: library.store.photoURL(item.id), mask: library.store.maskURL(item.id)) else {
            problem = "Couldn\u{2019}t open this piece."
            return
        }
        photo = loaded.photo
        mask = loaded.mask
        automatic = loaded.automatic
        automatic.warmth = item.light.map(Tone.warmth(forLight:)) ?? 0
        await maskChanged()
    }

    func useAutomatic() { tone = automatic }
    func removeAdjustments() { tone = Tone() }

    /// Corrects the color so the tapped spot becomes neutral. The point is 0...1 from the top left of the photo.
    func setWhite(at point: CGPoint) -> Bool {
        guard let photo, let spot = CutOut.color(in: photo, at: point) else { return false }
        guard spot.canSetWhite else {
            problem = "That spot won\u{2019}t work. Tap something plain that you know is white or gray, and not too bright or dark."
            return false
        }
        tone.warmth = Tone.warmth(makingNeutral: spot)
        whiteWasSet = true
        return true
    }

    /// Pieces that could use the same correction.
    var others: [TrialItem] { whiteWasSet ? library.piecesSharingLight(with: item) : [] }

    func fixOthers() async -> Bool {
        isSaving = true
        defer { isSaving = false }
        let failed = await library.setWarmth(tone.warmth, for: others)
        if failed > 0 { problem = "Couldn\u{2019}t fix \(failed) of the pieces." }
        return failed == 0
    }

    /// Points are 0...1 from the top left; the radius is a share of the photo's width.
    func paint(_ points: [CGPoint], radius: Double, visible: Bool) async {
        guard let photo, let before = mask else { return }
        let width = Double(photo.width), height = Double(photo.height)
        let after = await Self.painted(before, points.map { CGPoint(x: $0.x * width, y: $0.y * height) }, radius: radius * width, visible: visible)
        history = (history + [before]).suffix(12)
        canUndo = true
        mask = after
        await maskChanged()
    }

    func undo() async {
        guard let last = history.popLast() else { return }
        mask = last
        canUndo = !history.isEmpty
        await maskChanged()
    }

    func save() async -> Bool {
        guard let photo, let mask, !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        guard let result = await Self.finish(photo, mask, tone) else {
            problem = "There\u{2019}s nothing left to save. Undo or bring some back first."
            return false
        }
        if await library.save(result.picture, mask: result.mask, tone: tone, for: item) {
            if whiteWasSet { library.remember(warmth: tone.warmth, from: item) }
            return true
        }
        problem = "Couldn\u{2019}t save your changes. Check that your iPhone has free storage."
        return false
    }

    private func maskChanged() async {
        guard let photo, let mask else { return }
        workspace = await Self.drawWorkspace(photo, mask)
        small = await Self.shrink(photo, mask)
        original = small.map { UIImage(cgImage: $0.photo) }
        drawPreview()
    }

    /// Redraws with the latest settings, one at a time, so dragging a slider stays smooth.
    private func drawPreview() {
        needsRedraw = true
        guard drawing == nil else { return }
        drawing = Task {
            while needsRedraw, let small {
                needsRedraw = false
                if let image = await Self.drawPreview(small.photo, small.mask, tone) { preview = image }
            }
            drawing = nil
        }
    }

    private struct Loaded: @unchecked Sendable { var photo: CGImage, mask: Mask, automatic: Tone }

    private nonisolated static func load(photo: URL, mask: URL) async -> Loaded? {
        guard let picture = ImageFiles.load(photo, maxPixels: Library.photoSize),
              let gray = ImageFiles.load(mask, maxPixels: Library.photoSize),
              let mask = Mask(gray, width: picture.width, height: picture.height) else { return nil }
        return Loaded(photo: picture, mask: mask, automatic: .automatic(photoHighlight: CutOut.highlight(of: picture)))
    }

    private nonisolated static func painted(_ mask: Mask, _ points: [CGPoint], radius: Double, visible: Bool) async -> Mask {
        var copy = mask
        copy.paint(along: points, radius: radius, visible: visible)
        return copy
    }

    private nonisolated static func drawWorkspace(_ photo: CGImage, _ mask: Mask) async -> UIImage? {
        CutOut.workspace(photo, mask: mask).map { UIImage(cgImage: $0) }
    }

    private nonisolated static func shrink(_ photo: CGImage, _ mask: Mask) async -> (photo: CGImage, mask: Mask)? {
        let scale = min(1, 900 / Double(max(photo.width, photo.height)))
        let width = Int(Double(photo.width) * scale), height = Int(Double(photo.height) * scale)
        guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(photo, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let small = context.makeImage(), let smallMask = mask.image.flatMap({ Mask($0, width: width, height: height) }) else { return nil }
        return (small, smallMask)
    }

    private nonisolated static func drawPreview(_ photo: CGImage, _ mask: Mask, _ tone: Tone) async -> UIImage? {
        (try? CutOut.render(photo, mask: mask, tone: tone)).map { UIImage(cgImage: $0.image) }
    }

    private nonisolated static func finish(_ photo: CGImage, _ mask: Mask, _ tone: Tone) async -> (picture: Data, mask: Data)? {
        guard let result = try? CutOut.render(photo, mask: mask, tone: tone), let picture = ImageFiles.png(result.image),
              let gray = mask.image.flatMap(ImageFiles.png) else { return nil }
        return (picture, gray)
    }
}
