#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing
@testable import WardrobeKit

private func map(_ width: Int, _ height: Int, _ value: (Int, Int) -> UInt8) -> [UInt8] {
    (0..<height).flatMap { y in (0..<width).map { x in value(x, y) } }
}

@Test func boxCoversThePieceFromTheTopLeft() throws {
    let labels = map(100, 50) { x, y in (20..<60).contains(x) && (5..<30).contains(y) ? 1 : 0 }
    let outline = try #require(LiveOutline(labels: labels, width: 100, height: 50, keep: [1]))
    #expect(abs(outline.box.minX - 0.2) < 0.001)
    #expect(abs(outline.box.minY - 0.1) < 0.001)
    #expect(abs(outline.box.width - 0.4) < 0.001)
    #expect(abs(outline.box.height - 0.5) < 0.001)
}

@Test func lineFollowsTheEdge() throws {
    let labels = map(40, 40) { x, y in (10..<30).contains(x) && (10..<30).contains(y) ? 1 : 0 }
    let outline = try #require(LiveOutline(labels: labels, width: 40, height: 40, keep: [1], step: 1))
    #expect(outline.shapes.count == 1)
    let points = try #require(outline.shapes.first)
    #expect(points.count == 76) // the 20 x 20 square's outer pixels
    #expect(points.allSatisfy { p in
        let x = Int((p.x * 40).rounded(.down)), y = Int((p.y * 40).rounded(.down))
        return x == 10 || x == 29 || y == 10 || y == 29
    })
}

@Test func ignoresSpecksOfTheSameLabel() throws {
    let labels = map(60, 60) { x, y in (20..<50).contains(x) && (20..<50).contains(y) || (x == 1 && y == 1) ? 1 : 0 }
    let outline = try #require(LiveOutline(labels: labels, width: 60, height: 60, keep: [1]))
    #expect(outline.box.minX > 0.3)
}

@Test func outlinesBothShoes() throws {
    let labels = map(100, 40) { x, y in (10..<30).contains(y) ? ((10..<40).contains(x) ? 1 : (60..<90).contains(x) ? 2 : 0) : 0 }
    let outline = try #require(LiveOutline(labels: labels, width: 100, height: 40, keep: [1, 2]))
    #expect(outline.shapes.count == 2)
    #expect(abs(outline.box.width - 0.8) < 0.001)
}

@Test func nothingToOutline() {
    #expect(LiveOutline(labels: map(10, 10) { _, _ in 0 }, width: 10, height: 10, keep: [1]) == nil)
    #expect(LiveOutline(labels: [], width: 0, height: 0, keep: [1]) == nil)
}

@Test func handlesAPieceThatFillsTheFrame() throws {
    let outline = try #require(LiveOutline(labels: map(12, 12) { _, _ in 1 }, width: 12, height: 12, keep: [1]))
    #expect(outline.box == CGRect(x: 0, y: 0, width: 1, height: 1))
}

@Test func followsEveryBranchOfAThinCorner() throws {
    // two thin arms meeting at the first pixel: one runs right, the other runs down
    let labels = map(20, 20) { x, y in (y == 2 && (2..<18).contains(x)) || (x == 2 && (2..<18).contains(y)) ? 1 : 0 }
    let outline = try #require(LiveOutline(labels: labels, width: 20, height: 20, keep: [1], step: 1))
    #expect(outline.shapes[0].map(\.x).max()! > 0.85)
    #expect(outline.shapes[0].map(\.y).max()! > 0.85)
}
