import Foundation

/// A single node in a scanned file tree — either a file or a directory.
///
/// Nodes form the backbone of every feature: the treemap renders them, the
/// large-file finder flattens them, duplicate detection hashes the leaves, and
/// the cleaning engine acts on them. The type is a `final class` (reference
/// semantics) because a scanned tree is large, shared across view models, and
/// mutated incrementally as sizes roll up during a scan.
public final class FileNode: Identifiable, @unchecked Sendable {

    public let id = UUID()

    /// Absolute location on disk.
    public let url: URL

    /// Cached file name for cheap display and sorting.
    public let name: String

    public let isDirectory: Bool

    /// Symlink handling matters for safety and for accurate sizing, so it is a
    /// first-class property rather than something we re-`stat` on demand.
    public let isSymbolicLink: Bool

    /// True for dotfiles and files with the hidden flag set.
    public let isHidden: Bool

    // MARK: Metadata (populated during scanning)

    public var size: ByteCount
    public var fileCount: Int
    public var createdAt: Date?
    public var modifiedAt: Date?
    public var lastAccessedAt: Date?

    /// Assigned by `FileCategorizer`. `nil` until categorisation runs.
    public var category: FileCategory?

    /// Children, present only for directories. Populated lazily/incrementally.
    public var children: [FileNode]

    /// Weak back-pointer so features can walk up to build breadcrumbs without
    /// creating a retain cycle.
    public weak var parent: FileNode?

    public init(
        url: URL,
        name: String,
        isDirectory: Bool,
        isSymbolicLink: Bool = false,
        isHidden: Bool = false,
        size: ByteCount = .zero,
        fileCount: Int = 0,
        createdAt: Date? = nil,
        modifiedAt: Date? = nil,
        lastAccessedAt: Date? = nil,
        category: FileCategory? = nil,
        children: [FileNode] = []
    ) {
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.isSymbolicLink = isSymbolicLink
        self.isHidden = isHidden
        self.size = size
        self.fileCount = fileCount
        self.createdAt = createdAt
        self.modifiedAt = modifiedAt
        self.lastAccessedAt = lastAccessedAt
        self.category = category
        self.children = children
    }

    /// Age of the file based on its modification date.
    public func age(relativeTo now: Date = Date()) -> TimeInterval? {
        guard let modifiedAt else { return nil }
        return now.timeIntervalSince(modifiedAt)
    }

    /// Days since last access, used by the "unused files" and downloads
    /// heuristics. Falls back to modification date when access time is
    /// unavailable (some filesystems and network volumes don't track it).
    public func daysSinceLastUse(relativeTo now: Date = Date()) -> Int? {
        let reference = lastAccessedAt ?? modifiedAt
        guard let reference else { return nil }
        return Int(now.timeIntervalSince(reference) / 86_400)
    }

    /// Depth-first sequence of every descendant (excluding `self`).
    public func flattened() -> [FileNode] {
        var result: [FileNode] = []
        var stack = children
        while let node = stack.popLast() {
            result.append(node)
            stack.append(contentsOf: node.children)
        }
        return result
    }

    /// Path components from the volume root down to this node, for breadcrumbs.
    public func breadcrumb() -> [FileNode] {
        var trail: [FileNode] = []
        var current: FileNode? = self
        while let node = current {
            trail.append(node)
            current = node.parent
        }
        return trail.reversed()
    }
}

extension FileNode: Equatable {
    public static func == (lhs: FileNode, rhs: FileNode) -> Bool {
        lhs.id == rhs.id
    }
}

extension FileNode: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
