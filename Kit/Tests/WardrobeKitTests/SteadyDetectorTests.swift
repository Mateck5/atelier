#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing
@testable import WardrobeKit

private let shirt = CGRect(x: 0.2, y: 0.2, width: 0.5, height: 0.5)

private func reading(_ box: CGRect?, at time: Double, brightness: Double = 0.6) -> FrameReading {
    FrameReading(box: box, brightness: brightness, time: time)
}

/// Feeds the same box every 0.1 s from `start` through `end` and returns the last hint.
private func hold(_ detector: inout SteadyDetector, _ box: CGRect?, from start: Int, through end: Int) -> ScanHint {
    var hint = ScanHint.findPiece
    for tick in start...end { hint = detector.update(reading(box, at: Double(tick) / 10)) }
    return hint
}

@Test func capturesAfterBeingSteady() {
    var detector = SteadyDetector()
    #expect(hold(&detector, shirt, from: 0, through: 7) == .holdSteady)
    #expect(detector.update(reading(shirt, at: 0.8)) == .capture)
}

@Test func movementRestartsTheClock() {
    var detector = SteadyDetector()
    _ = hold(&detector, shirt, from: 0, through: 6)
    let moved = shirt.offsetBy(dx: 0.05, dy: 0)
    #expect(hold(&detector, moved, from: 7, through: 14) == .holdSteady)
    #expect(detector.update(reading(moved, at: 1.5)) == .capture)
}

@Test func slowDriftIsNotSteady() {
    var detector = SteadyDetector()
    var hint = ScanHint.findPiece
    for tick in 0...12 {
        hint = detector.update(reading(shirt.offsetBy(dx: Double(tick) * 0.02, dy: 0), at: Double(tick) / 10))
        #expect(hint != .capture)
    }
}

@Test func asksToMoveBackWhenCutOff() {
    var detector = SteadyDetector()
    let cutOff = CGRect(x: 0.005, y: 0.2, width: 0.5, height: 0.5)
    #expect(hold(&detector, cutOff, from: 0, through: 10) == .moveBack)
}

@Test func asksForLight() {
    var detector = SteadyDetector()
    #expect(detector.update(reading(shirt, at: 0, brightness: 0.1)) == .moreLight)
}

@Test func asksForAPieceWhenNothingIsThere() {
    var detector = SteadyDetector()
    #expect(detector.update(reading(nil, at: 0)) == .findPiece)
}

@Test func doesNotCaptureTheSamePieceTwice() {
    var detector = SteadyDetector()
    #expect(hold(&detector, shirt, from: 0, through: 8) == .capture)
    detector.captured()
    #expect(hold(&detector, shirt, from: 9, through: 40) == .findPiece)
}

@Test func capturesTheNextPieceAfterTheLastIsTakenAway() {
    var detector = SteadyDetector()
    _ = hold(&detector, shirt, from: 0, through: 8)
    detector.captured()
    _ = hold(&detector, nil, from: 9, through: 14)
    #expect(hold(&detector, shirt, from: 15, through: 23) == .capture)
}
