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
    try await store.markForRetake(item.id)
    #expect(try await store.items().first?.needsRetake == true)
    #expect(try Data(contentsOf: store.photoURL(item.id)) == Data("photo".utf8))
    #expect(try await store.unfinished().isEmpty)
}

@Test func savedCutOutFinishesTheItem() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try await store.setCutOut(Data("cut".utf8), mask: Data("mask".utf8), tone: Tone(shadows: 0.3), for: item.id)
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

@Test func editsKeepTheirSettingsAndMarkANewPicture() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try await store.setCutOut(Data("1".utf8), mask: Data("m".utf8), tone: Tone(), photo: Data("smaller".utf8), for: item.id)
    try await store.setCutOut(Data("2".utf8), mask: Data("m".utf8), tone: Tone(warmth: -0.4), for: item.id)
    let saved = try await store.items().first
    #expect(saved?.tone == Tone(warmth: -0.4))
    #expect(saved?.revision == 2)
    #expect(try Data(contentsOf: store.photoURL(item.id)) == Data("smaller".utf8))
}

@Test func piecesFromEarlierVersionsGetFinishedAgain() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try Data("old cut-out".utf8).write(to: store.imageURL(item.id)) // 0.4 saved no mask
    #expect(try await store.unfinished().map(\.id) == [item.id])
}

@Test func remembersTheRoomLight() async throws {
    let store = TrialStore(folder: temporaryFolder())
    _ = try await store.add(photo: Data("photo".utf8), light: 2900)
    #expect(try await store.items().first?.light == 2900)
}

@Test func changesToDifferentDetailsDontOverwriteEachOther() async throws {
    let store = TrialStore(folder: temporaryFolder())
    let item = try await store.add(photo: Data("photo".utf8))
    try await store.change(item.id) { $0.rename("Favorite") }
    try await store.change(item.id) { $0.fingerprint = [1, 2] }
    let saved = try await store.items().first
    #expect(saved?.name == "Favorite")
    #expect(saved?.fingerprint == [1, 2])
}

@Test func piecesFrom05StillOpen() throws {
    let old = #"{"id":"8C7D8A7E-0D43-4B0E-9A53-0F6C0D1B2A3C","name":"","nameIsCustom":false,"guessApple":[],"guessFashion":[],"needsRetake":false,"created":1000,"revision":1}"#
    let item = try JSONDecoder().decode(TrialItem.self, from: Data(old.utf8))
    #expect(item.light == nil && item.fingerprint == nil && !item.isReviewed)
}
