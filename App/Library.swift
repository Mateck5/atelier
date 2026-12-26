// SPDX-License-Identifier: GPL-3.0-or-later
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

    /// Loads everything and finishes any piece that was interrupted.
    func open() async {
        await reload()
        await cutOutWaiting()
    }

    /// Returns true once the photo is safely saved.
    @discardableResult
    func add(photo: Data) async -> Bool {
        do {
            _ = try await store.add(photo: photo)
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
            let result = await Self.cutOut(store.photoURL(next.id), tone: next.tone)
            ScanStats.recordCutOut(seconds: Date.now.timeIntervalSince(started))
            do {
                if let result {
                    try await store.setCutOut(result.picture, mask: result.mask, tone: result.tone, photo: result.photo, for: next.id)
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
    func save(_ picture: Data, mask: Data, tone: Tone, for item: TrialItem) async -> Bool {
        do {
            try await store.setCutOut(picture, mask: mask, tone: tone, for: item.id)
        } catch {
            return false
        }
        await reload()
        return true
    }

    private struct Finished: Sendable {
        var picture: Data, mask: Data, tone: Tone, photo: Data?
    }

    nonisolated static let photoSize = 2400

    private nonisolated static func cutOut(_ file: URL, tone: Tone?) async -> Finished? {
        guard let photo = ImageFiles.load(file, maxPixels: photoSize), let mask = try? await CutOut.run(on: photo) else { return nil }
        let tone = tone ?? .automatic(photoHighlight: CutOut.highlight(of: photo))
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
