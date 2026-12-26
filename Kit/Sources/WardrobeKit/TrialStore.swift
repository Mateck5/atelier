// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Keeps each piece in its own folder: its photo, its cut-out and its details.
/// The photo is saved before anything else, so closing the app never loses a piece.
public actor TrialStore {
    private let folder: URL

    public init(folder: URL) {
        self.folder = folder
    }

    /// - Parameter light: the color temperature of the room, in kelvins, if known.
    public func add(photo: Data, light: Double? = nil) throws -> TrialItem {
        var item = TrialItem()
        item.light = light
        try FileManager.default.createDirectory(at: itemFolder(item.id), withIntermediateDirectories: true)
        try photo.write(to: photoURL(item.id), options: .atomic)
        try update(item)
        return item
    }

    /// Saves a finished cut-out with what's needed to edit it later.
    public func setCutOut(_ png: Data, mask: Data, tone: Tone, photo: Data? = nil, for id: UUID) throws {
        var item = try read(id)
        if let photo { try photo.write(to: photoURL(id), options: .atomic) }
        try png.write(to: imageURL(id), options: .atomic)
        try mask.write(to: maskURL(id), options: .atomic)
        item.needsRetake = false
        item.tone = tone
        item.revision = (item.revision ?? 0) + 1
        try update(item)
    }

    /// Nothing could be cut out. The photo stays, and the piece is marked for a retake.
    public func markForRetake(_ id: UUID) throws {
        var item = try read(id)
        item.needsRetake = true
        try update(item)
    }

    /// Changes a piece's details without losing changes made elsewhere in the meantime.
    @discardableResult
    public func change(_ id: UUID, _ edit: @Sendable (inout TrialItem) -> Void) throws -> TrialItem {
        var item = try read(id)
        edit(&item)
        try update(item)
        return item
    }

    public func update(_ item: TrialItem) throws {
        try JSONEncoder().encode(item).write(to: detailsURL(item.id), options: .atomic)
    }

    /// Every readable piece, newest first. A damaged one is skipped, not fatal.
    public func items() throws -> [TrialItem] {
        guard FileManager.default.fileExists(atPath: folder.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(atPath: folder.path)
            .compactMap(UUID.init(uuidString:))
            .compactMap { try? read($0) }
            .sorted { $0.created > $1.created }
    }

    /// Pieces photographed but not cut out yet, oldest first.
    public func unfinished() throws -> [TrialItem] {
        try items().reversed().filter { !$0.needsRetake && !FileManager.default.fileExists(atPath: maskURL($0.id).path) }
    }

    public func delete(_ id: UUID) throws {
        try FileManager.default.removeItem(at: itemFolder(id))
    }

    public nonisolated func imageURL(_ id: UUID) -> URL { itemFolder(id).appending(path: "cutout.png") }
    public nonisolated func maskURL(_ id: UUID) -> URL { itemFolder(id).appending(path: "mask.png") }
    public nonisolated func photoURL(_ id: UUID) -> URL { itemFolder(id).appending(path: "photo.heic") }
    private nonisolated func detailsURL(_ id: UUID) -> URL { itemFolder(id).appending(path: "item.json") }
    private nonisolated func itemFolder(_ id: UUID) -> URL { folder.appending(path: id.uuidString) }

    private func read(_ id: UUID) throws -> TrialItem {
        try JSONDecoder().decode(TrialItem.self, from: Data(contentsOf: detailsURL(id)))
    }
}
