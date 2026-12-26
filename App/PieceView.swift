// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit

/// One piece, large.
struct PieceView: View {
    let id: UUID
    let library: Library
    @State private var isTouchingUp = false
    @State private var isConfirmingDelete = false
    @Environment(\.dismiss) private var dismiss

    private var item: TrialItem? { library.items.first { $0.id == id } }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let item {
                    PieceImage(url: item.needsRetake ? library.store.photoURL(id) : library.store.imageURL(id), version: item.revision ?? 0, maxPixels: 1600)
                        .shadow(color: .black.opacity(item.needsRetake ? 0 : 0.25), radius: 5, y: 3)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.panel, in: .rect(cornerRadius: 28))
                        .accessibilityElement()
                        .accessibilityLabel(item.needsRetake ? "Photo that couldn\u{2019}t be cut out" : item.name)
                    if item.needsRetake {
                        Text("Atelier couldn\u{2019}t find a piece of clothing here. Delete it and scan the piece again on a plainer background.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        PieceEditor(item: item, rename: { text in Task { await library.rename(id, text) } }, choose: { type in
                            Task {
                                await library.choose(type, for: id)
                                await library.confirm(id)
                            }
                        })
                        Button { isTouchingUp = true } label: {
                            Label("Touch Up", systemImage: "wand.and.sparkles").frame(maxWidth: .infinity).padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(library.isWaiting(item))
                    }
                }
            }
            .padding(20)
            .navigationTitle("Piece")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Delete", systemImage: "trash", role: .destructive) { isConfirmingDelete = true }
                        .confirmationDialog("Delete this piece?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                            Button("Delete", role: .destructive) {
                                Task {
                                    if let item { await library.delete(item) }
                                    dismiss()
                                }
                            }
                        }
                }
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            #if DEBUG
            .task { if DebugSeed.has("openTouchUp") { isTouchingUp = true } }
            #endif
            .fullScreenCover(isPresented: $isTouchingUp) {
                if let item { TouchUpView(item: item, library: library) }
            }
        }
    }
}

extension Color {
    /// The pale blue that pieces sit on, the same in light and dark so clothing colors always look alike.
    static let panel = Color(red: 0.85, green: 0.89, blue: 0.95)
}
