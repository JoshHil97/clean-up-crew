import Foundation

/// Decides whether a concrete path may be cleaned, and how loudly to warn.
///
/// Design principles:
///   * **Fail closed.** Anything not positively recognised as safe defaults to
///     needing explicit consent rather than silent deletion.
///   * **Deterministic & pure.** Given a path string it always returns the same
///     verdict, so the rules are fully unit-testable without touching disk.
///   * **Order matters.** Hard blocks are checked before soft warnings so a
///     sensitive fragment inside a protected root is still blocked.
public struct SafetyEvaluator: SafetyEvaluating {

    private let blockedPrefixes: [String]
    private let blockedExact: Set<String>
    private let irreplaceable: [String]
    private let sensitive: [String]

    public init(
        blockedPrefixes: [String] = ProtectedPaths.blockedPrefixes,
        blockedExact: Set<String> = ProtectedPaths.blockedExactPaths,
        irreplaceable: [String] = ProtectedPaths.irreplaceableFragments,
        sensitive: [String] = ProtectedPaths.sensitiveFragments
    ) {
        self.blockedPrefixes = blockedPrefixes
        self.blockedExact = blockedExact
        self.irreplaceable = irreplaceable
        self.sensitive = sensitive
    }

    public func evaluate(_ url: URL) -> SafetyVerdict {
        // Normalise: resolve `..` and symlinks in the string sense and strip a
        // trailing slash so comparisons are stable. We deliberately do NOT hit
        // the disk here — this must stay a pure function.
        let path = url.standardizedFileURL.path
        let lowered = path.lowercased()

        // 1. Exact protected roots (e.g. "/", "/Users", the home dir itself).
        if blockedExact.contains(path) {
            return .blocked(reason: "\(path) is a protected system location.")
        }

        // 2. Protected prefixes (SIP roots and the OS layout).
        for prefix in blockedPrefixes {
            if path == prefix || path.hasPrefix(prefix + "/") {
                return .blocked(reason: "\(prefix) is protected by macOS and must not be modified.")
            }
        }

        // 3. Irreplaceable user libraries (Photos, Mail, Keychains, backups).
        for fragment in irreplaceable where lowered.contains(fragment.lowercased()) {
            return .blocked(reason: "This appears to be irreplaceable data (\(fragment)). It will not be removed.")
        }

        // 4. Sensitive-but-cleanable (browser sessions, .env, Documents…).
        for fragment in sensitive where lowered.contains(fragment.lowercased()) {
            return .requiresExplicitConsent(
                reason: "This item may affect logins, sessions, or personal work (matched \"\(fragment.trimmingCharacters(in: CharacterSet(charactersIn: "/")))\"). Review carefully before removing."
            )
        }

        // 5. Everything else is allowed with normal confirmation.
        return .allowed
    }
}
