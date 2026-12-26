// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit

struct TouchUpView: View {
    private enum Tool: String, CaseIterable { case light = "Light", erase = "Erase", restore = "Bring Back" }

    @State private var model: TouchUpModel
    @State private var tool = Tool.light
    @State private var brush = 18.0
    @State private var isConfirmingCancel = false
    @State private var isSettingWhite = false
    @State private var isOfferingToFixOthers = false
    @Environment(\.dismiss) private var dismiss

    init(item: TrialItem, library: Library) {
        _model = State(initialValue: TouchUpModel(item: item, library: library))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Tool", selection: $tool) {
                    ForEach(Tool.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.panel)
                    .clipShape(.rect(cornerRadius: 24))
                if tool == .light { lightControls } else { brushControls }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .navigationTitle("Touch Up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { if model.hasChanges { isConfirmingCancel = true } else { dismiss() } }
                        .confirmationDialog("Discard your changes?", isPresented: $isConfirmingCancel, titleVisibility: .visible) {
                            Button("Discard Changes", role: .destructive) { dismiss() }
                        }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(model.preview == nil || model.isSaving)
                }
            }
        }
        .task {
            await model.open()
            #if DEBUG
            if DebugSeed.has("openWhite") { isSettingWhite = true }
            if DebugSeed.has("openErase") {
                tool = .erase
                await model.paint([CGPoint(x: 0.3, y: 0.4), CGPoint(x: 0.6, y: 0.55)], radius: 0.05, visible: false)
            }
            #endif
        }
        .alert("Fix \(model.others.count) Other \(model.others.count == 1 ? "Piece" : "Pieces") Too?", isPresented: $isOfferingToFixOthers) {
            Button("Fix Them") { Task { if await model.fixOthers() { dismiss() } } }
            Button("Not Now", role: .cancel) { dismiss() }
        } message: { Text("They were scanned around the same time, in the same light.") }
        .alert("Something Went Wrong", isPresented: Binding(get: { model.problem != nil }, set: { if !$0 { model.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(model.problem ?? "") }
    }

    @ViewBuilder private var canvas: some View {
        if tool == .light, isSettingWhite, let original = model.original {
            Image(uiImage: original)
                .resizable()
                .scaledToFit()
                .overlay {
                    GeometryReader { area in
                        Color.clear.contentShape(.rect).onTapGesture { spot in
                            if model.setWhite(at: CGPoint(x: spot.x / area.size.width, y: spot.y / area.size.height)) { isSettingWhite = false }
                        }
                    }
                }
                .accessibilityLabel("Photo. Tap something white or gray.")
        } else if tool == .light {
            if let preview = model.preview {
                Image(uiImage: preview)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
                    .padding(16)
                    .accessibilityLabel("Preview")
            } else {
                ProgressView().tint(.black)
            }
        } else if let workspace = model.workspace {
            BrushCanvas(image: workspace, brush: brush, erases: tool == .erase) { points, radius in
                let visible = tool == .restore
                Task { await model.paint(points, radius: radius, visible: visible) }
            }
            .accessibilityLabel("Painting area")
        }
    }

    private func save() async {
        guard await model.save() else { return }
        if model.others.isEmpty { dismiss() } else { isOfferingToFixOthers = true }
    }

    @ViewBuilder private var lightControls: some View {
        if isSettingWhite {
            VStack(spacing: 6) {
                Text("Tap something you know is white or gray, like a wall, a sheet of paper or a clothing tag.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("Cancel Set White") { isSettingWhite = false }.frame(minHeight: 44)
            }
        } else {
            sliders
        }
    }

    private var sliders: some View {
        VStack(spacing: 6) {
            slider("Brightness", value: $model.tone.brightness, in: -1...1)
            slider("Shadows", value: $model.tone.shadows, in: 0...1)
            slider("Reflections", value: $model.tone.shine, in: 0...1)
            slider("Warmth", value: $model.tone.warmth, in: -1...1)
            HStack {
                Button("Auto") { model.useAutomatic() }
                Spacer()
                Button("Set White", systemImage: "eyedropper") { isSettingWhite = true }.disabled(model.original == nil)
                Spacer()
                Button("Remove All") { model.removeAdjustments() }.disabled(model.tone == Tone())
            }
            .frame(minHeight: 44)
        }
    }

    private var brushControls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 14) {
                Text("Brush").frame(width: 98, alignment: .leading)
                Slider(value: $brush, in: 6...44).accessibilityLabel("Brush size")
            }
            .frame(minHeight: 44)
            HStack {
                Text("Pinch to zoom, two fingers to move").font(.footnote).foregroundStyle(.secondary)
                Spacer()
                Button("Undo", systemImage: "arrow.uturn.backward") { Task { await model.undo() } }.disabled(!model.canUndo)
            }
            .frame(minHeight: 44)
        }
    }

    private func slider(_ name: String, value: Binding<Double>, in range: ClosedRange<Double>) -> some View {
        HStack(spacing: 14) {
            Text(name).frame(width: 98, alignment: .leading)
            Slider(value: value, in: range).accessibilityLabel(name)
        }
        .frame(minHeight: 44)
    }
}
