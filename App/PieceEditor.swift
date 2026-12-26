// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit

/// Names a piece and says what it is.
struct PieceEditor: View {
    let item: TrialItem
    let rename: (String) -> Void
    let choose: (ClothingType) -> Void
    @State private var name = ""
    @FocusState private var isNaming: Bool

    private var suggestions: [ClothingType] {
        let guesses = Array(item.guessFashion.prefix(3))
        guard let type = item.type, !guesses.contains(type) else { return guesses }
        return [type] + guesses.prefix(2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField("Name", text: $name)
                .font(.title3.weight(.semibold))
                .submitLabel(.done)
                .focused($isNaming)
                .padding(.horizontal, 14)
                .frame(minHeight: 48)
                .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(suggestions, id: \.self) { type in chip(type) }
                    Menu {
                        ForEach(ClothingGroup.allCases, id: \.self) { group in
                            Menu(group.title) {
                                ForEach(ClothingType.allCases.filter { $0.group == group }, id: \.self) { type in
                                    Button(type.title) { choose(type) }
                                }
                            }
                        }
                    } label: {
                        Label(suggestions.isEmpty ? "Choose Type" : "More", systemImage: "chevron.down").frame(minHeight: 32)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { name = item.name }
        .onChange(of: item.name) { if !isNaming { name = item.name } }
        .onChange(of: isNaming) { if !isNaming { save() } }
        .onDisappear(perform: save)
    }

    @ViewBuilder private func chip(_ type: ClothingType) -> some View {
        if type == item.type {
            Button { choose(type) } label: { Label(type.title, systemImage: "checkmark").frame(minHeight: 32) }
                .buttonStyle(.borderedProminent)
                .accessibilityAddTraits(.isSelected)
        } else {
            Button { choose(type) } label: { Text(type.title).frame(minHeight: 32) }
                .buttonStyle(.bordered)
        }
    }

    private func save() {
        if name != item.name { rename(name) }
    }
}
