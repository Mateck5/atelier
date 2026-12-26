import Foundation
import Testing
@testable import WardrobeKit

private let ours = "group.app.atelier.closet"

/// A signing profile is a plist wrapped in binary signature data.
private func profile(groups: [String]) -> Data {
    let list = groups.map { "<string>\($0)</string>" }.joined()
    let plist = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0"><dict><key>Name</key><string>Test</string><key>Entitlements</key><dict>\
    <key>com.apple.security.application-groups</key><array>\(list)</array></dict></dict></plist>
    """
    return Data([0x30, 0x82, 0xFF, 0x00, 0x06]) + Data(plist.utf8) + Data([0xA0, 0x82, 0x00, 0xFE])
}

@Test func findsTheRenamedGroupInTheSigningProfile() {
    let found = AppGroup.candidates(info: [:], profile: profile(groups: ["\(ours).TEAM123456"]), fallback: ours)
    #expect(found.first == "\(ours).TEAM123456")
}

@Test func usesTheNameOlderSideloadersRecord() {
    let found = AppGroup.candidates(info: ["ALTAppGroups": ["\(ours).ABC123"]], profile: nil, fallback: ours)
    #expect(found.first == "\(ours).ABC123")
}

@Test func fallsBackWhenNotRenamed() {
    #expect(AppGroup.candidates(info: [:], profile: nil, fallback: ours) == [ours])
}

@Test func picksOurGroupWhenSeveralAreListed() {
    let found = AppGroup.candidates(info: [:], profile: profile(groups: ["group.com.other.app.XYZ", "\(ours).XYZ"]), fallback: ours)
    #expect(found.first == "\(ours).XYZ")
}

@Test func survivesADamagedProfile() {
    #expect(AppGroup.candidates(info: [:], profile: Data([1, 2, 3]), fallback: ours) == [ours])
    #expect(AppGroup.candidates(info: [:], profile: Data("<?xml broken </plist>".utf8), fallback: ours) == [ours])
}
