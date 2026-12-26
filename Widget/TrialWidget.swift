// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit
import WidgetKit

struct TrialEntry: TimelineEntry {
    let date: Date
    let sharesStorage: Bool
}

struct TrialProvider: TimelineProvider {
    func placeholder(in context: Context) -> TrialEntry { TrialEntry(date: .now, sharesStorage: true) }
    func getSnapshot(in context: Context, completion: @escaping (TrialEntry) -> Void) { completion(entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TrialEntry>) -> Void) {
        completion(Timeline(entries: [entry()], policy: .never))
    }

    private func entry() -> TrialEntry {
        let file = AppGroup.container()?.appending(path: "check.txt")
        let found = file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } != nil
        return TrialEntry(date: .now, sharesStorage: found)
    }
}

@main
struct TrialWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TrialWidget", provider: TrialProvider()) { entry in
            Label(entry.sharesStorage ? "Connected to the app" : "Open the app once to connect",
                  systemImage: entry.sharesStorage ? "checkmark.circle.fill" : "tshirt")
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Atelier")
        .description("Shows a piece from your wardrobe.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
