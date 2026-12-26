// SPDX-License-Identifier: GPL-3.0-or-later
import SwiftUI
import WardrobeKit
import WidgetKit

@main
struct TrialApp: App {
    var body: some Scene {
        WindowGroup { SetupCheckView() }
    }
}

/// Confirms the app installed properly and can share storage with its widget.
struct SetupCheckView: View {
    @State private var storageWorks: Bool?

    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?" }

    var body: some View {
        NavigationStack {
            List {
                LabeledContent("App version", value: version)
                LabeledContent("iOS version", value: UIDevice.current.systemVersion)
                LabeledContent("Shared storage") {
                    switch storageWorks {
                    case true?: Label("Working", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    case false?: Label("Not available", systemImage: "xmark.circle.fill").foregroundStyle(.red)
                    case nil: ProgressView()
                    }
                }
                if storageWorks == false {
                    LabeledContent("Details", value: AppGroup.details)
                }
            }
            .navigationTitle("Atelier")
        }
        .task {
            storageWorks = Self.checkStorage()
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func checkStorage() -> Bool {
        guard let folder = AppGroup.container() else { return false }
        let file = folder.appending(path: "check.txt")
        let text = UUID().uuidString
        try? text.write(to: file, atomically: true, encoding: .utf8)
        return (try? String(contentsOf: file, encoding: .utf8)) == text
    }
}
