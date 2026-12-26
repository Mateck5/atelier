// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import UIKit

/// Paint with one finger, zoom and move with two.
struct BrushCanvas: UIViewRepresentable {
    let image: UIImage
    /// On-screen size of the brush, so zooming in paints finer.
    let brush: Double
    let erases: Bool
    /// Points are 0...1 from the top left; the radius is a share of the picture's width.
    let onStroke: ([CGPoint], Double) -> Void

    func makeUIView(context: Context) -> CanvasView { CanvasView() }

    func updateUIView(_ view: CanvasView, context: Context) {
        view.picture.brush = brush
        view.picture.erases = erases
        view.picture.onStroke = onStroke
        view.show(image)
    }
}

final class CanvasView: UIScrollView, UIScrollViewDelegate {
    let picture = PictureView()
    private var fittedSize = CGSize.zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 8
        delaysContentTouches = false
        panGestureRecognizer.minimumNumberOfTouches = 2
        showsHorizontalScrollIndicator = false
        showsVerticalScrollIndicator = false
        addSubview(picture)
    }

    required init?(coder: NSCoder) { nil }

    func show(_ image: UIImage) {
        guard picture.image !== image else { return }
        picture.image = image
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != fittedSize, let image = picture.image, bounds.width > 0, bounds.height > 0 {
            fittedSize = bounds.size
            zoomScale = 1
            let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
            picture.frame = CGRect(x: 0, y: 0, width: image.size.width * scale, height: image.size.height * scale)
            contentSize = picture.frame.size
        }
        center()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { picture }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        picture.zoom = zoomScale
        center()
    }

    private func center() {
        let x = max(0, (bounds.width - picture.frame.width) / 2), y = max(0, (bounds.height - picture.frame.height) / 2)
        if contentInset.left != x || contentInset.top != y { contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x) }
    }
}

final class PictureView: UIImageView {
    var brush = 18.0
    var erases = true
    var zoom = 1.0
    var onStroke: ([CGPoint], Double) -> Void = { _, _ in }
    private var points: [CGPoint] = []
    private let line = CAShapeLayer()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = true
        isMultipleTouchEnabled = true
        line.fillColor = nil
        line.lineCap = .round
        line.lineJoin = .round
        layer.addSublayer(line)
    }

    required init?(coder: NSCoder) { nil }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        // A second finger means zooming, not painting.
        guard event?.allTouches?.count == 1, let touch = touches.first else { return clear() }
        points = [touch.location(in: self)]
        draw()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !points.isEmpty, event?.allTouches?.count == 1, let touch = touches.first else { return clear() }
        points += (event?.coalescedTouches(for: touch) ?? [touch]).map { $0.location(in: self) }
        draw()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !points.isEmpty, bounds.width > 0, bounds.height > 0 else { return clear() }
        let size = bounds.size
        onStroke(points.map { CGPoint(x: $0.x / size.width, y: $0.y / size.height) }, brush / zoom / size.width)
        // The line stays until the new picture replaces it, so there's no flicker.
        points = []
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { clear() }

    override var image: UIImage? { didSet { clear() } }

    private func clear() {
        points = []
        line.path = nil
    }

    private func draw() {
        let path = UIBezierPath()
        path.move(to: points[0])
        if points.count == 1 { path.addLine(to: points[0]) }
        for point in points.dropFirst() { path.addLine(to: point) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        line.lineWidth = brush / zoom * 2
        line.strokeColor = (erases ? UIColor.systemRed : UIColor.systemGreen).withAlphaComponent(0.45).cgColor
        line.path = path.cgPath
        CATransaction.commit()
    }
}
