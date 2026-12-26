// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit

struct HomeView: View {
    @State private var library = Library()
    @State private var isScanning = false
    @State private var isCheckingSetup = false
    @State private var selected: TrialItem?

    var body: some View {
        NavigationStack {
            Group {
                if library.items.isEmpty {
                    ContentUnavailableView("No Clothes Yet", systemImage: "tshirt", description: Text("Lay a piece flat or hang it up, then scan it. Atelier cuts it out for you."))
                } else {
                    grid
                }
            }
            .navigationTitle("Wardrobe")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Setup Check", systemImage: "gearshape") { isCheckingSetup = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button { isScanning = true } label: {
                    Label("Scan Clothes", systemImage: "camera.viewfinder")
                        .font(.headline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .padding(.bottom, 8)
            }
        }
        .task {
            #if DEBUG
            isScanning = UserDefaults.standard.bool(forKey: "openScanner")
            #endif
            await library.open()
        }
        .fullScreenCover(isPresented: $isScanning) { ScannerView(library: library) }
        .sheet(isPresented: $isCheckingSetup) { SetupCheckView() }
        .sheet(item: $selected) { PieceView(item: $0, library: library) }
        .alert("Something Went Wrong", isPresented: Binding(get: { library.problem != nil && !isScanning }, set: { if !$0 { library.problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(library.problem ?? "") }
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                ForEach(library.items) { item in
                    Button { selected = item } label: { tile(item) }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) { Task { await library.delete(item) } }
                        }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
    }

    private func tile(_ item: TrialItem) -> some View {
        let waiting = library.isWaiting(item)
        return PieceImage(url: waiting || item.needsRetake ? library.store.photoURL(item.id) : library.store.imageURL(item.id), version: waiting)
            .shadow(color: .black.opacity(waiting || item.needsRetake ? 0 : 0.25), radius: 3, y: 2)
            .padding(8)
            .frame(height: 132)
            .frame(maxWidth: .infinity)
            .opacity(waiting ? 0.35 : 1)
            .background(Color(red: 0.85, green: 0.89, blue: 0.95), in: .rect(cornerRadius: 20))
            .overlay { if waiting { ProgressView().tint(.black) } }
            .overlay(alignment: .bottom) {
                if item.needsRetake {
                    Label("Retake", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.bold())
                        .padding(6)
                        .background(.regularMaterial, in: .capsule)
                        .padding(6)
                }
            }
            .accessibilityElement()
            .accessibilityLabel(waiting ? "Piece being cut out" : item.needsRetake ? "Piece that needs a retake" : "Scanned piece")
    }
}

/// Compares the cut-out with the original photo.
struct PieceView: View {
    let item: TrialItem
    let library: Library
    @State private var showsPhoto = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("Show", selection: $showsPhoto) {
                    Text("Cut-Out").tag(false)
                    Text("Photo").tag(true)
                }
                .pickerStyle(.segmented)
                PieceImage(url: showsPhoto || item.needsRetake ? library.store.photoURL(item.id) : library.store.imageURL(item.id), maxPixels: 1600)
                    .shadow(color: .black.opacity(showsPhoto || item.needsRetake ? 0 : 0.25), radius: 5, y: 3)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(red: 0.85, green: 0.89, blue: 0.95), in: .rect(cornerRadius: 28))
                if item.needsRetake {
                    Text("Atelier couldn\u{2019}t find a piece of clothing in this photo. Delete it and scan the piece again on a plainer background.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(20)
            .navigationTitle("Piece")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        Task {
                            await library.delete(item)
                            dismiss()
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
