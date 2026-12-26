// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// Storage shared between the app and its widget.
/// SideStore renames the group when it re-signs the app, so the name is looked up, never assumed.
public enum AppGroup {
    public static let name = "group.app.atelier.closet"

    /// Names to try, best first. The signing profile lists what this copy was really given;
    /// older sideloaders also record it in Info.plist.
    static func candidates(info: [String: Any], profile: Data?, fallback: String) -> [String] {
        let granted = profile.map(groups(inProfile:)) ?? []
        let recorded = info["ALTAppGroups"] as? [String] ?? []
        let all = granted + recorded + [fallback]
        let mine = all.filter { $0.hasPrefix(fallback) }, others = all.filter { !$0.hasPrefix(fallback) }
        // A renamed group is longer than the original and only exists because it was granted, so it goes first.
        let renamed = mine.filter { $0 != fallback }
        var seen = Set<String>()
        return (renamed + mine + others).filter { seen.insert($0).inserted }
    }

    private static func groups(inProfile data: Data) -> [String] {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: Data(data[start.lowerBound..<end.upperBound]), format: nil) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any]
        else { return [] }
        return entitlements["com.apple.security.application-groups"] as? [String] ?? []
    }

    #if canImport(Darwin)
    private static var profile: Data? {
        Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision").flatMap { try? Data(contentsOf: $0) }
    }

    /// Explains a failure without showing the account's team ID.
    public static var details: String {
        guard let profile else { return "No signing profile" }
        let granted = groups(inProfile: profile)
        return "Profile lists \(granted.count), ours \(granted.contains { $0.hasPrefix(name) } ? "included" : "missing")"
    }

    public static func container() -> URL? {
        candidates(info: Bundle.main.infoDictionary ?? [:], profile: profile, fallback: name)
            .lazy.compactMap { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: $0) }.first
    }
    #endif
}
