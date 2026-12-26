// SPDX-License-Identifier: GPL-3.0-or-later
import AVFoundation
import PhotosUI
import SwiftUI
import WardrobeKit

struct ScannerView: View {
    let library: Library
    @State private var camera: CameraModel
    @State private var picked: [PhotosPickerItem] = []
    @State private var flash = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    init(library: Library) {
        self.library = library
        _camera = State(initialValue: CameraModel(library: library))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                switch camera.state {
                case .starting, .running: finder
                case .denied: denied
                case .unavailable:
                    ContentUnavailableView("Camera Isn\u{2019}t Available", systemImage: "camera", description: Text("Close other apps using the camera, or choose photos instead."))
                }
                controls
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(camera.autoCapture ? "Auto On" : "Auto Off") { camera.autoCapture.toggle() }
                        .accessibilityLabel("Take photos automatically")
                        .accessibilityValue(camera.autoCapture ? "On" : "Off")
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .navigationTitle(camera.count == 0 ? "Scan Clothes" : "\(camera.count) Scanned")
            .navigationBarTitleDisplayMode(.inline)
        }
        .preferredColorScheme(.dark)
        .task { await camera.start() }
        .onDisappear { camera.stop() }
        .onChange(of: picked) { _, chosen in addPhotos(chosen) }
        .sensoryFeedback(.success, trigger: camera.count)
        .onChange(of: camera.count) { blink() }
        .alert("Something Went Wrong", isPresented: Binding(get: { camera.problem != nil }, set: { if !$0 { camera.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(camera.problem ?? "") }
    }

    private var finder: some View {
        CameraPreview(session: camera.feed.session)
            .overlay {
                if let outline = camera.outline {
                    OutlineShape(shapes: outline.shapes)
                        .stroke(camera.hint == .holdSteady || camera.hint == .capture ? .green : .white, style: StrokeStyle(lineWidth: 4, lineJoin: .round))
                        .shadow(radius: 3)
                        .accessibilityHidden(true)
                }
            }
            .overlay { Color.white.opacity(flash ? 0.8 : 0).allowsHitTesting(false) }
            .aspectRatio(3 / 4, contentMode: .fit)
            .clipped()
            .overlay(alignment: .bottom) {
                Text(hintText)
                    .font(.headline)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .glassEffect()
                    .padding(.bottom, 16)
                    .accessibilityAddTraits(.updatesFrequently)
            }
            .frame(maxHeight: .infinity)
    }

    private var hintText: String {
        if camera.state == .starting { return "Starting the camera\u{2026}" }
        if camera.isCapturing { return "Got it" }
        switch camera.hint {
        case .findPiece: return camera.count == 0 ? "Point at one piece of clothing" : "Ready for the next piece"
        case .moveBack: return "Move back to fit it all in"
        case .moreLight: return "Needs more light"
        case .holdSteady: return "Hold steady"
        case .capture: return camera.autoCapture ? "Got it" : "Ready to take"
        }
    }

    private var denied: some View {
        ContentUnavailableView {
            Label("Camera Access Is Off", systemImage: "camera")
        } description: {
            Text("Atelier uses the camera only to scan your clothes. You can turn it on in Settings, or choose photos instead.")
        } actions: {
            Button("Open Settings") {
                if let settings = URL(string: UIApplication.openSettingsURLString) { openURL(settings) }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private var controls: some View {
        HStack {
            PhotosPicker(selection: $picked, matching: .images) {
                Image(systemName: "photo.on.rectangle")
                    .font(.title2)
                    .frame(width: 60, height: 60)
            }
            .accessibilityLabel("Choose photos")
            Spacer()
            Button { Task { await camera.capture() } } label: {
                Circle()
                    .fill(.white)
                    .frame(width: 66, height: 66)
                    .padding(5)
                    .overlay { Circle().stroke(.white, lineWidth: 3) }
            }
            .accessibilityLabel("Take photo")
            .disabled(camera.state != .running || camera.isCapturing)
            .opacity(camera.state == .running ? 1 : 0.3)
            Spacer()
            Group {
                if let latest = library.items.first, camera.count > 0 {
                    PieceImage(url: library.isWaiting(latest) || latest.needsRetake ? library.store.photoURL(latest.id) : library.store.imageURL(latest.id), version: library.isWaiting(latest))
                        .background(.white.opacity(0.15))
                        .clipShape(.rect(cornerRadius: 12))
                        .overlay(alignment: .topTrailing) {
                            Text("\(camera.count)")
                                .font(.caption.bold())
                                .padding(6)
                                .background(.blue, in: .circle)
                                .offset(x: 8, y: -8)
                        }
                        .accessibilityLabel("\(camera.count) scanned")
                } else {
                    Color.clear
                }
            }
            .frame(width: 60, height: 60)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 28)
        .padding(.vertical, 18)
    }

    private func blink() {
        flash = true
        withAnimation(.easeOut(duration: 0.35)) { flash = false }
    }

    private func addPhotos(_ chosen: [PhotosPickerItem]) {
        guard !chosen.isEmpty else { return }
        picked = []
        Task {
            var failed = 0
            for photo in chosen {
                if let data = try? await photo.loadTransferable(type: Data.self), await library.add(photo: data) { continue }
                failed += 1
            }
            if failed > 0 { camera.problem = "\(failed) of \(chosen.count) photos couldn\u{2019}t be added." } else { dismiss() }
        }
    }
}

/// Points are 0...1 from the top left, so they stretch to whatever size the preview is.
struct OutlineShape: Shape {
    var shapes: [[CGPoint]]

    func path(in rect: CGRect) -> Path {
        Path { path in
            for points in shapes where points.count > 2 {
                path.addLines(points.map { CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height) })
                path.closeSubpath()
            }
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer? { layer as? AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.preview?.session = session
        view.preview?.videoGravity = .resizeAspectFill
        view.isAccessibilityElement = true
        view.accessibilityLabel = "Camera view"
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}
}
