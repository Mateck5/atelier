#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing
@testable import WardrobeKit

private func mask(_ width: Int, _ height: Int, _ inside: (Int, Int) -> Bool) -> Mask {
    Mask(width: width, height: height, alpha: (0..<height).flatMap { y in (0..<width).map { x in inside(x, y) ? 255 : 0 } })
}
private func at(_ m: Mask, _ x: Int, _ y: Int) -> UInt8 { m.alpha[y * m.width + x] }

@Test func boundsFitThePiece() {
    let bounds = mask(50, 40) { x, y in (10..<20).contains(x) && (5..<30).contains(y) }.bounds
    #expect(bounds == PixelBounds(left: 10, top: 5, right: 19, bottom: 29))
    #expect(mask(5, 5) { _, _ in false }.bounds == nil)
}

@Test func cleaningDropsSpecksAndKeepsThePiece() {
    let cleaned = mask(200, 200) { x, y in (50..<150).contains(x) && (50..<150).contains(y) || (x < 6 && y < 6) }.cleaned()
    #expect(at(cleaned, 2, 2) == 0)
    #expect(at(cleaned, 100, 100) == 255)
}

@Test func cleaningKeepsBothShoes() {
    let cleaned = mask(200, 100) { x, y in (20..<80).contains(y) && ((10..<80).contains(x) || (120..<190).contains(x)) }.cleaned()
    #expect(at(cleaned, 40, 50) == 255)
    #expect(at(cleaned, 150, 50) == 255)
}

@Test func cleaningFillsPinholesButNotRealGaps() {
    let cleaned = mask(200, 200) { x, y in
        let body = (20..<180).contains(x) && (20..<180).contains(y)
        return body && !((60..<62).contains(x) && (60..<62).contains(y)) && !((90..<130).contains(x) && (90..<130).contains(y))
    }.cleaned()
    #expect(at(cleaned, 61, 61) == 255)
    #expect(at(cleaned, 110, 110) == 0)
}

@Test func cleaningSmoothsAJaggedEdge() {
    // teeth three pixels deep along the right side
    let jagged = mask(300, 300) { x, y in x >= 50 && x < 200 + (y / 3 % 2 == 0 ? 3 : 0) && y >= 50 && y < 250 }
    func edge(_ m: Mask, _ y: Int) -> Double { (180..<230).reduce(0.0) { $0 + Double(at(m, $1, y)) / 255 } }
    func roughness(_ m: Mask) -> Double { let e = (100..<200).map { edge(m, $0) }; return e.max()! - e.min()! }
    #expect(roughness(jagged) == 3)
    #expect(roughness(jagged.cleaned()) < 1.5)
}

@Test func cleaningKeepsThinLaces() {
    let cleaned = mask(2400, 400) { x, y in (100..<900).contains(x) && (50..<350).contains(y) || ((900..<1200).contains(x) && (200..<208).contains(y)) }.cleaned()
    #expect(at(cleaned, 1100, 204) > 150)
}

@Test func erasingAndBringingBack() {
    var m = mask(100, 100) { _, _ in true }
    m.paint(along: [CGPoint(x: 20, y: 50), CGPoint(x: 80, y: 50)], radius: 8, visible: false)
    #expect(at(m, 50, 50) == 0)
    #expect(at(m, 50, 80) == 255)
    m.paint(along: [CGPoint(x: 50, y: 50)], radius: 8, visible: true)
    #expect(at(m, 50, 50) == 255)
    #expect(at(m, 25, 50) == 0)
}

@Test func paintingOutsideTheEdgeIsSafe() {
    var m = mask(20, 20) { _, _ in true }
    m.paint(along: [CGPoint(x: -30, y: -30), CGPoint(x: 60, y: 60)], radius: 5, visible: false)
    #expect(at(m, 10, 10) == 0)
}

@Test func bodyWidthIgnoresSleeves() {
    let m = mask(100, 100) { x, y in y < 40 ? (10..<90).contains(x) : (30..<70).contains(x) }
    #expect(abs(m.bodyWidth - 0.5) < 0.02)
}

@Test func redoingEdgesRepairsBitesAndKeepsErasing() {
    let fresh = mask(1000, 1000) { x, y in (100..<900).contains(x) && (100..<900).contains(y) }
    let old = mask(1000, 1000) { x, y in
        let bite = x < 110 && (300..<340).contains(y)           // a shallow bite from the 0.6 cleanup
        let hole = (500..<540).contains(x) && (500..<540).contains(y) // a hole it widened
        let erased = x > 780 && y > 780                         // a corner the owner erased
        let restored = (300..<400).contains(x) && (40..<100).contains(y) // a part the owner brought back
        return ((100..<900).contains(x) && (100..<900).contains(y) && !bite && !hole && !erased) || restored
    }
    let result = fresh.keepingEdits(from: old)
    #expect(at(result, 104, 320) == 255)
    #expect(at(result, 520, 520) == 255)
    #expect(at(result, 850, 850) == 0)
    #expect(at(result, 350, 70) == 255)
}
