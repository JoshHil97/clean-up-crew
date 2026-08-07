import Foundation

/// A set of files with identical content (same SHA-256 digest).
///
/// Explicitly `Sendable` (not just implicitly): it is produced by
/// `DuplicateDetector` off the main actor and delivered back to a `@MainActor`
/// view model, so it crosses an actor boundary across module lines where
/// implicit conformance would not be visible.
public struct DuplicateGroup: Identifiable, Sendable {
    public let id = UUID()

    /// Hex SHA-256 shared by every file in the group.
    public let contentHash: String

    /// The identical files, ordered oldest-first by modification date.
    public let files: [FileNode]

    public init(contentHash: String, files: [FileNode]) {
        self.contentHash = contentHash
        self.files = files.sorted {
            ($0.modifiedAt ?? .distantPast) < ($1.modifiedAt ?? .distantPast)
        }
    }

    /// Size of a single copy.
    public var unitSize: ByteCount { files.first?.size ?? .zero }

    /// How much could be reclaimed by keeping one copy and removing the rest.
    public var reclaimableSize: ByteCount {
        guard files.count > 1 else { return .zero }
        return ByteCount(unitSize.bytes * Int64(files.count - 1))
    }

    /// The copy a "keep original" strategy would preserve (the oldest).
    public var oldest: FileNode? { files.first }

    /// The copy a "keep newest" strategy would preserve.
    public var newest: FileNode? { files.last }

    /// Applies a keep-strategy and returns the files that would be removed.
    public func filesToRemove(keeping strategy: DuplicateKeepStrategy) -> [FileNode] {
        guard files.count > 1 else { return [] }
        switch strategy {
        case .keepNewest:
            return Array(files.dropLast())        // all but newest
        case .keepOldest, .keepOriginal:
            return Array(files.dropFirst())       // all but oldest
        }
    }
}

/// Which copy to preserve when resolving a duplicate group.
public enum DuplicateKeepStrategy: String, CaseIterable, Identifiable, Sendable {
    case keepNewest
    case keepOldest
    case keepOriginal   // synonym for oldest; the first-created copy

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .keepNewest:   return "Keep Newest"
        case .keepOldest:   return "Keep Oldest"
        case .keepOriginal: return "Keep Original"
        }
    }
}
