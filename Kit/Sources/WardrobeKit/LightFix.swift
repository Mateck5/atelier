// SPDX-License-Identifier: GPL-3.0-or-later
import Foundation

/// A Set White correction, reused for other pieces photographed in the same light.
public struct LightFix: Codable, Sendable, Equatable {
    public var warmth: Double
    /// The color temperature it was made for, in kelvins, if the camera recorded it.
    public var light: Double?
    /// When the piece it was made on was photographed.
    public var date: Date

    public init(warmth: Double, light: Double?, date: Date) {
        self.warmth = warmth
        self.light = light
        self.date = date
    }

    /// True for a piece photographed within an hour, in light that measured about the same.
    public func covers(light otherLight: Double?, date otherDate: Date) -> Bool {
        guard abs(otherDate.timeIntervalSince(date)) <= 3600 else { return false }
        switch (light, otherLight) {
        case (nil, nil): return true
        case let (mine?, theirs?): return abs(mine - theirs) <= 300
        default: return false
        }
    }
}
