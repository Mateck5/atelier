import Foundation
import Testing
@testable import WardrobeKit

private func temporaryFolder() -> URL {
    FileManager.default.temporaryDirectory.appending(path: "store-\(UUID().uuidString)")
}

@Test func savesPhotoBeforeCuttingOut() async throws {
    let folder = temporaryFolder()
    let item = try await TrialStore(folder: folder).add(photo: Data("photo".utf8))
    let reopened = TrialStore(folder: folder)
    #expect(try await reopened.items().map(\.id) == [item.id])
    #expect(try await reopened.unfinished().map(\.id) == [item.id])
}

@Test func failedCutOutKeepsThePhoto() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try await store.setCutOut(nil, for: item.id)
    #expect(try await store.items().first?.needsRetake == true)
    #expect(try Data(contentsOf: store.photoURL(item.id)) == Data("photo".utf8))
    #expect(try await store.unfinished().isEmpty)
}

@Test func savedCutOutFinishesTheItem() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try await store.setCutOut(Data("cut".utf8), for: item.id)
    #expect(try Data(contentsOf: store.imageURL(item.id)) == Data("cut".utf8))
    #expect(try await store.unfinished().isEmpty)
    #expect(try await store.items().first?.needsRetake == false)
}

@Test func ignoresOneDamagedItem() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let good = try await store.add(photo: Data("a".utf8))
    let bad = try await store.add(photo: Data("b".utf8))
    try Data("{broken".utf8).write(to: store.photoURL(bad.id).deletingLastPathComponent().appending(path: "item.json"))
    #expect(try await store.items().map(\.id) == [good.id])
}

@Test func keepsEditsAfterReopening() async throws {
    let folder = temporaryFolder()
    let store = TrialStore(folder: folder)
    var item = try await store.add(photo: Data("a".utf8))
    item.name = "Favorite Pullover"
    item.nameIsCustom = true
    item.type = .quarterZip
    try await store.update(item)
    let saved = try await TrialStore(folder: folder).items().first
    #expect(saved?.name == "Favorite Pullover")
    #expect(saved?.type == .quarterZip)
}

@Test func startsEmpty() async throws {
    #expect(try await TrialStore(folder: temporaryFolder()).items().isEmpty)
}
