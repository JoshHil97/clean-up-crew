import Foundation

/// The authoritative list of locations the application must never delete.
///
/// This is intentionally a standalone, data-only type with no dependencies so
/// it can be exhaustively unit-tested and audited in isolation during a
/// security review. `SafetyEvaluator` consults it before anything is ever
/// removed; nothing in the app deletes a path without passing through here.
public enum ProtectedPaths {

    /// Absolute directory prefixes that are entirely off-limits. Anything at or
    /// beneath these paths is `blocked`. Covers SIP-protected roots and the
    /// core OS layout.
    public static let blockedPrefixes: [String] = [
        "/System",
        "/usr",
        "/bin",
        "/sbin",
        "/private/var/db",
        "/private/etc",
        "/Library/Apple",
        "/Applications/Utilities",       // system utilities
        "/cores",
        "/Network",
        "/Volumes/Recovery"
    ]

    /// Path *fragments* that, when present, mark irreplaceable user data. These
    /// are matched case-insensitively against the full path. They are blocked
    /// unless the user has explicitly navigated to and selected the item, at
    /// which point the UI upgrades them to `requiresExplicitConsent`.
    public static let irreplaceableFragments: [String] = [
        "/Photos Library.photoslibrary",
        "/Library/Mail",
        "/Library/Keychains",
        "/Library/Application Support/MobileSync",   // iOS device backups
        ".photoslibrary",
        ".keychain",
        ".keychain-db"
    ]

    /// Locations that are cleanable but demand a loud warning because deleting
    /// them logs the user out, destroys credentials, or removes work files.
    public static let sensitiveFragments: [String] = [
        "/Cookies",
        "/Login Data",
        "/Local Storage",
        "/Session Storage",
        ".env",
        "/Documents/",
        "/Desktop/"
    ]

    /// The user's home directory, resolved once. Deleting the home root itself
    /// (as opposed to items within it) is always blocked.
    public static let homeDirectory: String =
        FileManager.default.homeDirectoryForCurrentUser.path

    /// Root-level directories under `/` that should never be offered.
    public static let blockedExactPaths: Set<String> = [
        "/", "/Users", "/Library", "/Applications", "/private", "/opt", "/var",
        ProtectedPaths.homeDirectory
    ]
}
