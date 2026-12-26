// SPDX-License-Identifier: GPL-3.0-or-later
#if DEBUG
import UIKit
import WardrobeKit

/// A drawn sample piece for checking screens on a simulated iPhone, which has no camera. Not part of released versions.
enum DebugSeed {
    static func has(_ flag: String) -> Bool { UserDefaults.standard.bool(forKey: flag) }

    static func addSample(to store: TrialStore) async {
        guard (try? await store.items().isEmpty) == true else { return }
        let size = CGSize(width: 900, height: 1200), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let shirt = UIBezierPath()
        for (index, point) in [(300, 200), (450, 260), (600, 200), (800, 330), (720, 520), (640, 470), (640, 950), (260, 950), (260, 470), (180, 520), (100, 330)].enumerated() {
            index == 0 ? shirt.move(to: CGPoint(x: point.0, y: point.1)) : shirt.addLine(to: CGPoint(x: point.0, y: point.1))
        }
        shirt.close()
        func draw(_ background: UIColor, _ fill: UIColor, detail: Bool) -> CGImage? {
            UIGraphicsImageRenderer(size: size, format: format).image { context in
                background.setFill()
                context.fill(CGRect(origin: .zero, size: size))
                fill.setFill()
                shirt.fill()
                if detail {
                    UIColor.black.withAlphaComponent(0.35).setFill()
                    context.fill(CGRect(x: 260, y: 470, width: 170, height: 480))
                    UIColor.white.withAlphaComponent(0.8).setFill()
                    context.cgContext.fillEllipse(in: CGRect(x: 520, y: 600, width: 60, height: 60))
                }
            }.cgImage
        }
        guard let photo = draw(.brown, UIColor(red: 0.2, green: 0.45, blue: 0.5, alpha: 1), detail: true), let shape = draw(.black, .white, detail: false),
              let mask = Mask(shape, width: photo.width, height: photo.height)?.cleaned(), let data = ImageFiles.heic(photo) ?? ImageFiles.png(photo),
              let gray = mask.image.flatMap(ImageFiles.png),
              let picture = (try? CutOut.render(photo, mask: mask, tone: .automatic(photoHighlight: 0.7))).flatMap({ ImageFiles.png($0.image) }),
              let item = try? await store.add(photo: data) else { return }
        try? await store.setCutOut(picture, mask: gray, tone: .automatic(photoHighlight: 0.7), for: item.id)
    }
}
#endif
