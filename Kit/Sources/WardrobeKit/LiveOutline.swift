// SPDX-License-Identifier: GPL-3.0-or-later
#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

/// The line drawn around a piece in the camera view. Everything is 0...1 from the top left.
public struct LiveOutline: Sendable, Equatable {
    public var box: CGRect
    public var shapes: [[CGPoint]]

    /// - Parameters:
    ///   - labels: one byte per pixel, row by row; 0 is background, 1 and up are separate things
    ///   - keep: the labels to outline
    ///   - step: keeps every nth edge point, which is plenty for drawing
    public init?(labels: [UInt8], width: Int, height: Int, keep: Set<Int>, step: Int = 3) {
        guard width > 0, height > 0, labels.count >= width * height else { return nil }
        var left = width, right = -1, top = height, bottom = -1
        var found: [[CGPoint]] = []
        for label in keep.sorted() {
            guard let piece = Self.largestPart(of: UInt8(clamping: label), in: labels, width: width, height: height) else { continue }
            left = min(left, piece.left); right = max(right, piece.right)
            top = min(top, piece.top); bottom = max(bottom, piece.bottom)
            let edge = Self.trace(piece.isInside, from: piece.start, width: width, height: height)
            found.append(stride(from: 0, to: edge.count, by: max(1, step)).map { index in
                let pixel = edge[index]
                return CGPoint(x: (Double(pixel % width) + 0.5) / Double(width), y: (Double(pixel / width) + 0.5) / Double(height))
            })
        }
        guard !found.isEmpty else { return nil }
        shapes = found
        box = CGRect(x: Double(left) / Double(width), y: Double(top) / Double(height),
                     width: Double(right - left + 1) / Double(width), height: Double(bottom - top + 1) / Double(height))
    }

    private struct Part {
        var isInside: [Bool]
        var start: Int
        var left: Int, right: Int, top: Int, bottom: Int
    }

    /// The biggest connected area of a label, so stray specks don't stretch the outline.
    private static func largestPart(of label: UInt8, in labels: [UInt8], width: Int, height: Int) -> Part? {
        var visited = [Bool](repeating: false, count: width * height)
        var best: [Int] = []
        var stack: [Int] = []
        for first in 0..<(width * height) where labels[first] == label && !visited[first] {
            var area: [Int] = []
            stack.append(first)
            visited[first] = true
            while let pixel = stack.popLast() {
                area.append(pixel)
                let x = pixel % width
                func visit(_ next: Int) {
                    guard labels[next] == label, !visited[next] else { return }
                    visited[next] = true
                    stack.append(next)
                }
                if x > 0 { visit(pixel - 1) }
                if x < width - 1 { visit(pixel + 1) }
                if pixel >= width { visit(pixel - width) }
                if pixel < width * (height - 1) { visit(pixel + width) }
            }
            if area.count > best.count { best = area }
        }
        guard let start = best.min() else { return nil }
        var part = Part(isInside: [Bool](repeating: false, count: width * height), start: start, left: width, right: 0, top: height, bottom: 0)
        for pixel in best {
            part.isInside[pixel] = true
            part.left = min(part.left, pixel % width); part.right = max(part.right, pixel % width)
            part.top = min(part.top, pixel / width); part.bottom = max(part.bottom, pixel / width)
        }
        return part
    }

    /// Walks clockwise around the edge, always keeping the background on the left (Moore neighbor tracing).
    private static func trace(_ inside: [Bool], from start: Int, width: Int, height: Int) -> [Int] {
        let around = [(-1, 0), (-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1)]
        var edge = [start], pixel = start, cameFrom = 0
        // The limit only matters if the shape is damaged; a real edge always returns to its start.
        for _ in 0..<(inside.count * 4) {
            var next: Int?
            for turn in 1...8 {
                let direction = (cameFrom + turn) % 8
                let x = pixel % width + around[direction].0, y = pixel / width + around[direction].1
                if x >= 0, x < width, y >= 0, y < height, inside[y * width + x] {
                    next = y * width + x
                    // Start the next search from the last background pixel seen.
                    cameFrom = (direction + 5) % 8
                    if direction % 2 == 1 { cameFrom = (direction + 4) % 8 }
                    break
                }
            }
            guard let next, next != start else { break }
            edge.append(next)
            pixel = next
        }
        return edge
    }
}
