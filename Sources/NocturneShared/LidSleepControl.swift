import Foundation
import Security

/// Names shared by the app, the helper and the launchd plist.
public enum HelperIdentity {
    public static let appIdentifier = "io.github.bcollard.Nocturne"
    public static let helperIdentifier = "io.github.bcollard.Nocturne.helper"
    /// Mach service the helper listens on. Also the launchd label.
    public static let machService = "io.github.bcollard.Nocturne.helper"
    /// File name in Contents/Library/LaunchDaemons.
    public static let plistName = "io.github.bcollard.Nocturne.helper.plist"
}

/// What the app may ask the root helper to do. Nothing else is exposed.
@objc public protocol LidSleepControl {
    /// Runs `pmset -a disablesleep 1` or `0`. The helper undoes `1` on its own
    /// when the connection that asked for it goes away.
    func setLidSleepDisabled(_ disabled: Bool, reply: @escaping (Bool) -> Void)
}

public enum CodeSigning {
    /// The Team ID this process is signed with, or nil for an ad-hoc build.
    public static func ownTeamIdentifier() -> String? {
        var code: SecCode?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code else { return nil }
        var staticCode: SecStaticCode?
        guard SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let dictionary = info as? [String: Any] else { return nil }
        return dictionary[kSecCodeInfoTeamIdentifier as String] as? String
    }

    /// A requirement the peer must satisfy: the given identifier, signed by the
    /// same team as this process. Ad-hoc development builds have no team, so
    /// they fall back to the identifier alone.
    public static func requirement(forPeer identifier: String) -> String {
        if let team = ownTeamIdentifier() {
            return "identifier \"\(identifier)\" and anchor apple generic and certificate leaf[subject.OU] = \"\(team)\""
        }
        return "identifier \"\(identifier)\""
    }
}
