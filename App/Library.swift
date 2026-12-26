// SPDX-License-Identifier: GPL-3.0-or-later
import CoreGraphics
import Foundation
import Observation
import WardrobeKit

/// The scanned pieces. Photos are saved first and cut out afterward, one at a time, so scanning never has to wait.
@MainActor @Observable
final class Library {
    private(set) var items: [TrialItem] = []
    private(set) var isCutting = false
    var problem: String?

    let store = TrialStore(folder: URL.applicationSupportDirectory.appending(path: "Pieces"))
    private let recognizer = Recognizer()
    private var corrections = Library.savedCorrections()
    private var lightFix = Library.savedLightFix()

    /// Finished pieces the owner hasn't checked yet, oldest first.
    var unchecked: [TrialItem] { items.reversed().filter { !$0.isReviewed && !$0.needsRetake && $0.colors != nil } }

    /// Loads everything and finishes any piece that was interrupted.
    func open() async {
        await reload()
        await cutOutWaiting()
        // Pieces from earlier versions have no colors or fingerprint yet.
        for item in items where !item.needsRetake && !isWaiting(item) {
            if item.edges != Self.edgeVersion { await refreshEdges(of: item) }
            if item.fingerprint == nil { await identify(item.id) }
        }
    }

    /// Returns true once the photo is safely saved.
    @discardableResult
    func add(photo: Data, light: Double? = nil) async -> Bool {
        do {
            _ = try await store.add(photo: photo, light: light)
        } catch {
            problem = "Couldn\u{2019}t save that photo. Check that your iPhone has free storage."
            return false
        }
        await reload()
        Task { await cutOutWaiting() }
        return true
    }

    func delete(_ item: TrialItem) async {
        try? await store.delete(item.id)
        await reload()
    }

    func isWaiting(_ item: TrialItem) -> Bool {
        !item.needsRetake && !FileManager.default.fileExists(atPath: store.maskURL(item.id).path)
    }

    private func reload() async {
        items = (try? await store.items()) ?? []
    }

    private func cutOutWaiting() async {
        guard !isCutting else { return }
        isCutting = true
        defer { isCutting = false }
        while let next = try? await store.unfinished().first {
            let started = Date.now
            let fix = lightFix.flatMap { $0.covers(light: next.light, date: next.created) ? $0.warmth : nil }
            let result = await Self.cutOut(store.photoURL(next.id), tone: next.tone, light: next.light, fix: fix)
            ScanStats.recordCutOut(seconds: Date.now.timeIntervalSince(started))
            do {
                if let result {
                    try await store.setCutOut(result.picture, mask: result.mask, tone: result.tone, photo: result.photo, for: next.id)
                    await change(next.id) { $0.edges = Self.edgeVersion }
                    await identify(next.id)
                } else {
                    try await store.markForRetake(next.id)
                }
            } catch {
                // Deleted while it was being cut out, or no storage left. Stop rather than repeat forever.
                await reload()
                if items.contains(where: { $0.id == next.id }) {
                    problem = "Couldn\u{2019}t save a cut-out. Your photo is safe."
                    return
                }
            }
            await reload()
        }
    }

    /// Saves a touched-up piece. Returns false if it couldn't be saved.
    func save(_ picture: Data, mask: Data, tone: Tone, photo: Data? = nil, for item: TrialItem) async -> Bool {
        do {
            try await store.setCutOut(picture, mask: mask, tone: tone, photo: photo, for: item.id)
        } catch {
            return false
        }
        await identify(item.id)
        return true
    }

    /// Goes up when the edge cleanup improves, so older pieces are cut out again once.
    nonisolated private static let edgeVersion = 2

    /// Cuts out an older piece again from its photo. Its light, color, and anything erased or brought back by hand stay as they are.
    private func refreshEdges(of item: TrialItem) async {
        if let result = await Self.cutOutAgain(store.photoURL(item.id), store.maskURL(item.id), item.tone ?? Tone()) {
            _ = await save(result.picture, mask: result.mask, tone: result.tone, photo: result.photo, for: item)
        }
        await change(item.id) { $0.edges = Self.edgeVersion }
    }

    // MARK: Names and types

    func rename(_ id: UUID, _ text: String) async {
        await change(id) { $0.rename(text) }
    }

    func choose(_ type: ClothingType, for id: UUID) async {
        await change(id) { $0.choose(type, color: $0.colorName ?? "") }
    }

    /// The owner says the type is right. Similar pieces will be recognized the same way.
    func confirm(_ id: UUID) async {
        await change(id) { $0.reviewed = .now }
        guard let item = items.first(where: { $0.id == id }), let type = item.type, let fingerprint = item.fingerprint else { return }
        corrections.learn(fingerprint, is: type)
        try? JSONEncoder().encode(corrections).write(to: Self.correctionsFile, options: .atomic)
    }

    /// Finds a piece's colors and what it is. A type the owner confirmed is never changed.
    private func identify(_ id: UUID) async {
        guard let look = await Self.look(at: store.imageURL(id)) else { return }
        let fingerprint = await recognizer.fingerprint(of: look.picture)
        var guesses: [Guess] = []
        if let fingerprint { guesses = corrections.adjust(await recognizer.guesses(for: fingerprint), for: fingerprint) }
        let types = guesses.prefix(3).map(\.type), color = look.colors.first?.name ?? ""
        await change(id) { item in
            item.colors = look.colors
            item.fingerprint = fingerprint
            if !types.isEmpty { item.guessFashion = types }
            item.choose(item.isReviewed ? item.type : types.first ?? item.type, color: color)
        }
    }

    private func change(_ id: UUID, _ edit: @Sendable (inout TrialItem) -> Void) async {
        do { try await store.change(id, edit) } catch {
            await reload()
            if items.contains(where: { $0.id == id }) { problem = "Couldn\u{2019}t save that change. Check that your iPhone has free storage." }
            return
        }
        await reload()
    }

    // MARK: Set White

    /// Other pieces photographed in the same light as this one.
    func piecesSharingLight(with item: TrialItem) -> [TrialItem] {
        let fix = LightFix(warmth: 0, light: item.light, date: item.created)
        return items.filter { $0.id != item.id && !$0.needsRetake && !isWaiting($0) && fix.covers(light: $0.light, date: $0.created) }
    }

    /// Uses a Set White correction for the rest of the pile, including pieces still to be scanned.
    func remember(warmth: Double, from item: TrialItem) {
        let fix = LightFix(warmth: warmth, light: item.light, date: item.created)
        lightFix = fix
        UserDefaults.standard.set(try? JSONEncoder().encode(fix), forKey: "lightFix")
    }

    /// Applies a correction to several pieces, keeping their other adjustments. Returns how many couldn't be changed.
    func setWarmth(_ warmth: Double, for pieces: [TrialItem]) async -> Int {
        var failed = 0
        for piece in pieces {
            var tone = piece.tone ?? Tone()
            tone.warmth = warmth
            guard let result = await Self.redraw(store.photoURL(piece.id), store.maskURL(piece.id), tone),
                  await save(result.picture, mask: result.mask, tone: tone, for: piece) else { failed += 1; continue }
        }
        return failed
    }

    private static let correctionsFile = URL.applicationSupportDirectory.appending(path: "corrections.json")

    private static func savedCorrections() -> Corrections {
        (try? JSONDecoder().decode(Corrections.self, from: Data(contentsOf: correctionsFile))) ?? Corrections()
    }

    private static func savedLightFix() -> LightFix? {
        UserDefaults.standard.data(forKey: "lightFix").flatMap { try? JSONDecoder().decode(LightFix.self, from: $0) }
    }

    private struct Look: @unchecked Sendable { var picture: CGImage, colors: [ClothingColor] }

    private nonisolated static func look(at file: URL) async -> Look? {
        ImageFiles.load(file, maxPixels: 448).map { Look(picture: $0, colors: CutOut.mainColors(of: $0)) }
    }

    private nonisolated static func redraw(_ photoFile: URL, _ maskFile: URL, _ tone: Tone) async -> Finished? {
        guard let photo = ImageFiles.load(photoFile, maxPixels: photoSize), let gray = ImageFiles.load(maskFile, maxPixels: photoSize),
              let mask = Mask(gray, width: photo.width, height: photo.height) else { return nil }
        return finish(photo, mask, tone)
    }

    private nonisolated static func cutOutAgain(_ photoFile: URL, _ maskFile: URL, _ tone: Tone) async -> Finished? {
        guard let saved = ImageFiles.load(photoFile, maxPixels: photoSize), let gray = ImageFiles.load(maskFile, maxPixels: photoSize),
              let old = Mask(gray, width: saved.width, height: saved.height), let fresh = try? await CutOut.run(on: saved) else { return nil }
        let mask = fresh.keepingEdits(from: old), photo = CutOut.removingTint(from: saved, mask: mask)
        var result = finish(photo, mask, tone)
        result?.photo = ImageFiles.heic(photo)
        return result
    }

    private nonisolated static func finish(_ photo: CGImage, _ mask: Mask, _ tone: Tone) -> Finished? {
        guard let gray = mask.image.flatMap(ImageFiles.png), let result = try? CutOut.render(photo, mask: mask, tone: tone),
              let picture = ImageFiles.png(result.image) else { return nil }
        return Finished(picture: picture, mask: gray, tone: tone)
    }

    private struct Finished: Sendable {
        var picture: Data, mask: Data, tone: Tone
        var photo: Data? = nil
    }

    nonisolated static let photoSize = 2400

    private nonisolated static func cutOut(_ file: URL, tone: Tone?, light: Double?, fix: Double?) async -> Finished? {
        guard let original = ImageFiles.load(file, maxPixels: photoSize), let mask = try? await CutOut.run(on: original) else { return nil }
        let photo = CutOut.removingTint(from: original, mask: mask)
        var automatic = Tone.automatic(photoHighlight: CutOut.highlight(of: photo), light: light)
        if let fix { automatic.warmth = fix }
        let tone = tone ?? automatic
        guard let result = try? CutOut.render(photo, mask: mask, tone: tone), let picture = ImageFiles.png(result.image),
              let maskData = mask.image.flatMap(ImageFiles.png) else { return nil }
        return Finished(picture: picture, mask: maskData, tone: tone, photo: ImageFiles.heic(photo))
    }
}

/// How the scanner performs on this phone, for the results screen.
enum ScanStats {
    static func recordCutOut(seconds: Double) { append(seconds, to: "cutOutSeconds") }
    static func recordOutline(framesPerSecond: Double) { append(framesPerSecond, to: "outlineRate") }
    static var averageCutOutSeconds: Double? { average("cutOutSeconds") }
    static var averageOutlineRate: Double? { average("outlineRate") }

    private static func append(_ value: Double, to key: String) {
        let values = UserDefaults.standard.array(forKey: key) as? [Double] ?? []
        UserDefaults.standard.set(Array((values + [value]).suffix(50)), forKey: key)
    }

    private static func average(_ key: String) -> Double? {
        guard let values = UserDefaults.standard.array(forKey: key) as? [Double], !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}
