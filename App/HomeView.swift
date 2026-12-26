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
            isScanning = DebugSeed.has("openScanner")
            if DebugSeed.has("addSample") { await DebugSeed.addSample(to: library.store) }
            #endif
            await library.open()
            #if DEBUG
            if DebugSeed.has("openPiece") { selected = library.items.first }
            #endif
        }
        .fullScreenCover(isPresented: $isScanning) { ScannerView(library: library) }
        .sheet(isPresented: $isCheckingSetup) { SetupCheckView() }
        .sheet(item: $selected) { PieceView(id: $0.id, library: library) }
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
        return PieceImage(url: waiting || item.needsRetake ? library.store.photoURL(item.id) : library.store.imageURL(item.id), version: item.revision ?? 0)
            .shadow(color: .black.opacity(waiting || item.needsRetake ? 0 : 0.25), radius: 3, y: 2)
            .padding(8)
            .frame(height: 132)
            .frame(maxWidth: .infinity)
            .opacity(waiting ? 0.35 : 1)
            .background(Color.panel, in: .rect(cornerRadius: 20))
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
