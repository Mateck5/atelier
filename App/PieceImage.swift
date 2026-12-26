// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI

/// Shows a saved picture, loaded small and off the main thread.
struct PieceImage: View {
    let url: URL
    /// Changes when the file at `url` may have changed.
    var version = false
    var maxPixels = 500
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFit()
            } else {
                Color.clear
            }
        }
        .task(id: "\(url.path)\(version)") { image = await Self.load(url, maxPixels) }
    }

    private nonisolated static func load(_ url: URL, _ maxPixels: Int) async -> UIImage? {
        ImageFiles.load(url, maxPixels: maxPixels).map { UIImage(cgImage: $0) }
    }
}
