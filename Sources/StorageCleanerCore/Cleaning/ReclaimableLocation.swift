import Foundation

/// A well-known location that commonly holds reclaimable space (a cache, a
/// developer artifact directory, a package manager download store …).
///
/// Locations are described declaratively — a display name, the path relative to
/// the user's home, and metadata about how safe/aggressive removal is. This
/// keeps the dozens of supported caches as *data* rather than dozens of bespoke
/// functions, which is what makes the list maintainable and testable.
public struct ReclaimableLocation: Identifiable, Sendable {
    public enum Kind: String, Sendable, CaseIterable {
        case userCache
        case browserCache
        case developerCache
        case developerArtifact
        case packageManagerCache
        case logs
        case trash

        public var displayName: String {
            switch self {
            case .userCache:            return "User Cache"
            case .browserCache:         return "Browser Cache"
            case .developerCache:       return "Developer Cache"
            case .developerArtifact:    return "Developer Artifact"
            case .packageManagerCache:  return "Package Manager Cache"
            case .logs:                 return "Logs"
            case .trash:                return "Trash"
            }
        }
    }

    public let id: String
    public let name: String
    public let kind: Kind
    /// Path relative to the user's home directory (e.g.
    /// "Library/Caches/com.apple.Safari").
    public let relativePath: String
    /// Whether removing this affects active sessions/logins (browser cookies,
    /// local storage). The UI surfaces this as an explicit warning.
    public let affectsSessions: Bool
    /// Human explanation shown in the UI so the user knows exactly what a given
    /// item is before choosing to remove it.
    public let explanation: String

    public init(
        id: String,
        name: String,
        kind: Kind,
        relativePath: String,
        affectsSessions: Bool = false,
        explanation: String
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.relativePath = relativePath
        self.affectsSessions = affectsSessions
        self.explanation = explanation
    }

    /// Resolves the absolute URL under a given home directory.
    public func url(relativeTo home: URL) -> URL {
        home.appendingPathComponent(relativePath)
    }
}
