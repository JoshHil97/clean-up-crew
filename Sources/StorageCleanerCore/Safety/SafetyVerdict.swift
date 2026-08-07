import Foundation

/// The result of asking "may this path be cleaned?".
///
/// A three-state verdict (rather than a bare `Bool`) lets the UI distinguish
/// between *never touch this* and *this is fine but confirm loudly*, which is
/// central to the safety-first philosophy.
public enum SafetyVerdict: Equatable, Sendable {

    /// Safe to offer for cleaning with normal confirmation.
    case allowed

    /// May be cleaned, but the UI must show a prominent warning first
    /// (e.g. browser sessions, `.env` files, anything under Documents).
    case requiresExplicitConsent(reason: String)

    /// Must never be offered. Protected system location or irreplaceable data.
    case blocked(reason: String)

    /// Convenience: is any form of deletion permitted at all?
    public var isDeletable: Bool {
        switch self {
        case .allowed, .requiresExplicitConsent: return true
        case .blocked:                           return false
        }
    }

    /// Convenience: does this need the extra-consent UI treatment?
    public var needsExplicitConsent: Bool {
        if case .requiresExplicitConsent = self { return true }
        return false
    }
}
