// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit

/// Goes through newly scanned pieces one at a time to check what Atelier thinks they are.
struct ReviewView: View {
    let library: Library
    @State private var queue: [UUID] = []
    @State private var position = 0
    @Environment(\.dismiss) private var dismiss

    private var item: TrialItem? {
        guard queue.indices.contains(position) else { return nil }
        return library.items.first { $0.id == queue[position] }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if let item {
                    PieceImage(url: library.store.imageURL(item.id), version: item.revision ?? 0, maxPixels: 1200)
                        .shadow(color: .black.opacity(0.25), radius: 5, y: 3)
                        .padding(16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.panel, in: .rect(cornerRadius: 28))
                        .accessibilityElement()
                        .accessibilityLabel(item.name)
                    PieceEditor(item: item, rename: { text in Task { await library.rename(item.id, text) } }, choose: { type in Task { await library.choose(type, for: item.id) } })
                        .id(item.id)
                    Button {
                        Task {
                            await library.confirm(item.id)
                            next()
                        }
                    } label: {
                        Text(item.type == nil ? "Choose What It Is" : "Looks Right").frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(item.type == nil)
                }
            }
            .padding(20)
            .navigationTitle("\(min(position + 1, max(1, queue.count))) of \(max(1, queue.count))")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { Button("Skip") { next() } }
            }
        }
        .onAppear { if queue.isEmpty { queue = library.unchecked.map(\.id) } }
    }

    private func next() {
        if position + 1 < queue.count { position += 1 } else { dismiss() }
    }
}
