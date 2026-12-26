#if canImport(CoreGraphics)
import CoreGraphics
import CoreVideo
import Foundation
import Testing
@testable import WardrobeKit

private func solidImage(_ width: Int, _ height: Int) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 0.5, green: 0.1, blue: 0.2, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()!
}

/// A mask in Vision's format: 32-bit float, 1 where the clothing is.
private func mask(_ width: Int, _ height: Int, inside: (Int, Int) -> Bool) -> CVPixelBuffer {
    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_OneComponent32Float, nil, &buffer)
    CVPixelBufferLockBaseAddress(buffer!, [])
    let row = CVPixelBufferGetBytesPerRow(buffer!)
    for y in 0..<height {
        let line = (CVPixelBufferGetBaseAddress(buffer!)! + y * row).assumingMemoryBound(to: Float.self)
        for x in 0..<width { line[x] = inside(x, y) ? 1 : 0 }
    }
    CVPixelBufferUnlockBaseAddress(buffer!, [])
    return buffer!
}

private func kept(_ width: Int, _ height: Int, _ inside: (Int, Int) -> Bool) -> Mask { Mask(mask(width, height, inside: inside)) }

@Test func cropsToThePiece() throws {
    let result = try CutOut.render(solidImage(100, 100), mask: kept(100, 100) { (20..<60).contains($0) && (20..<60).contains($1) })
    #expect(result.image.width == 56)
    #expect(result.image.height == 56)
}

@Test func emptyMaskThrowsNothingFound() {
    #expect(throws: CutOutError.nothingFound) { try CutOut.render(solidImage(100, 100), mask: kept(100, 100) { _, _ in false }) }
}

@Test func savedMaskReadsBackTheSame() throws {
    let original = kept(90, 60) { x, y in x < 40 && y < 20 }
    let image = try #require(original.image)
    #expect(Mask(image, width: 90, height: 60) == original)
}

@Test func toldApartDimRoomsFromDarkClothes() {
    #expect(CutOut.highlight(of: solidImage(50, 50)) < 0.6)
}

@Test func workspaceShowsWhatWasCutAway() throws {
    let image = try #require(CutOut.workspace(twoToneImage(100, 60), mask: kept(100, 60) { x, _ in x < 50 }))
    #expect(pixel(image, 20, 10) == [255, 0, 0, 255])   // kept: full color, right way up
    let faded = pixel(image, 80, 10)
    #expect(faded[0] > 200 && faded[1] > 120)           // cut away: faded
}

@Test func readsTheColorUnderATap() throws {
    let photo = twoToneImage(100, 60)
    let top = try #require(CutOut.color(in: photo, at: CGPoint(x: 0.5, y: 0.1)))
    #expect(top.red > 0.95 && top.blue < 0.05)
    let bottom = try #require(CutOut.color(in: photo, at: CGPoint(x: 0.5, y: 0.9)))
    #expect(bottom != top)
    #expect(CutOut.color(in: photo, at: CGPoint(x: 3, y: 3)) == nil)
}

@Test func findsTheColorOfAPiece() throws {
    let piece = try CutOut.render(twoToneImage(100, 60), mask: kept(100, 60) { _, y in y < 20 })
    #expect(CutOut.mainColors(of: piece.image).map(\.name) == ["Red"])
}

/// Red on the top half, blue on the bottom half.
private func twoToneImage(_ width: Int, _ height: Int) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height / 2))
    context.setFillColor(CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    context.fill(CGRect(x: 0, y: height / 2, width: width, height: height - height / 2))
    return context.makeImage()!
}

private func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> [UInt8] {
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let data = context.data!.assumingMemoryBound(to: UInt8.self)
    return (0..<4).map { data[(y * image.width + x) * 4 + $0] }
}

@Test func keepsThePieceUpright() throws {
    // the clothing is only in the red top half
    let result = try CutOut.render(twoToneImage(100, 60), mask: kept(100, 60) { x, y in x < 50 && y < 20 })
    #expect(result.image.width == 66)
    #expect(result.image.height == 36)
    #expect(pixel(result.image, 33, 18) == [255, 0, 0, 255])
    #expect(pixel(result.image, 2, 2)[3] == 0)
}

private func labels(_ width: Int, _ height: Int, _ value: (Int, Int) -> UInt8) -> CVPixelBuffer {
    var buffer: CVPixelBuffer?
    CVPixelBufferCreate(nil, width, height, kCVPixelFormatType_OneComponent8, nil, &buffer)
    CVPixelBufferLockBaseAddress(buffer!, [])
    let row = CVPixelBufferGetBytesPerRow(buffer!)
    for y in 0..<height {
        let line = (CVPixelBufferGetBaseAddress(buffer!)! + y * row).assumingMemoryBound(to: UInt8.self)
        for x in 0..<width { line[x] = value(x, y) }
    }
    CVPixelBufferUnlockBaseAddress(buffer!, [])
    return buffer!
}

@Test func keepsBothShoesOfAPair() {
    let pair = labels(100, 100) { x, y in (40..<60).contains(y) ? ((20..<45).contains(x) ? 1 : (55..<80).contains(x) ? 2 : 0) : 0 }
    #expect(CutOut.choose(in: pair, at: nil) == [1, 2])
}

@Test func ignoresClutterAtTheEdge() {
    let scene = labels(100, 100) { x, y in (25..<75).contains(x) && (25..<75).contains(y) ? 1 : x < 12 && y < 40 ? 2 : 0 }
    #expect(CutOut.choose(in: scene, at: nil) == [1])
}

@Test func tappingPicksThatPiece() {
    let scene = labels(100, 100) { x, _ in x < 50 ? 1 : 2 }
    #expect(CutOut.choose(in: scene, at: CGPoint(x: 0.8, y: 0.5)) == [2])
}
#endif
