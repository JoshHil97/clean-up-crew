import Foundation

/// Pure, composable queries over a scanned `FileNode` tree.
///
/// These power the Large File Finder, the "empty / zero-byte / broken link"
/// detectors and the search engine. They are all free functions on an immutable
/// tree so they are deterministic and unit-testable with a hand-built tree — no
/// disk access required.
public enum NodeAnalysis {

    /// Every regular file in the tree at or above a size threshold, largest
    /// first.
    public static func largeFiles(in root: FileNode, minimum: ByteCount) -> [FileNode] {
        root.flattened()
            .filter { !$0.isDirectory && $0.size >= minimum }
            .sorted { $0.size > $1.size }
    }

    /// Directories containing no files anywhere beneath them.
    public static func emptyFolders(in root: FileNode) -> [FileNode] {
        root.flattened().filter { $0.isDirectory && $0.fileCount == 0 }
    }

    /// Regular files of exactly zero bytes.
    public static func zeroByteFiles(in root: FileNode) -> [FileNode] {
        root.flattened().filter { !$0.isDirectory && $0.size.bytes == 0 && !$0.isSymbolicLink }
    }

    /// Symlinks whose destination no longer exists.
    public static func brokenSymlinks(in root: FileNode, fileManager: FileManager = .default) -> [FileNode] {
        root.flattened().filter { node in
            guard node.isSymbolicLink else { return false }
            let resolved = node.url.resolvingSymlinksInPath()
            return !fileManager.fileExists(atPath: resolved.path)
        }
    }

    /// Files not modified (or, where available, not accessed) in at least
    /// `days` days.
    public static func oldFiles(in root: FileNode, olderThanDays days: Int, now: Date = Date()) -> [FileNode] {
        root.flattened().filter { node in
            guard !node.isDirectory, let age = node.daysSinceLastUse(relativeTo: now) else { return false }
            return age >= days
        }
    }

    /// Applies a sort key (and direction) to a list of nodes.
    public static func sort(_ nodes: [FileNode], by key: FileSortKey, ascending: Bool = false) -> [FileNode] {
        let sorted: [FileNode]
        switch key {
        case .size:
            sorted = nodes.sorted { $0.size < $1.size }
        case .age, .modifiedDate:
            sorted = nodes.sorted { ($0.modifiedAt ?? .distantPast) < ($1.modifiedAt ?? .distantPast) }
        case .lastAccessed:
            sorted = nodes.sorted { ($0.lastAccessedAt ?? .distantPast) < ($1.lastAccessedAt ?? .distantPast) }
        case .name:
            sorted = nodes.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        case .location:
            sorted = nodes.sorted { $0.url.path.localizedCaseInsensitiveCompare($1.url.path) == .orderedAscending }
        case .fileExtension:
            sorted = nodes.sorted { $0.url.pathExtension.localizedCaseInsensitiveCompare($1.url.pathExtension) == .orderedAscending }
        }
        // `Array.reversed()` yields a `ReversedCollection`, so wrap it back into
        // an `Array` to keep both ternary branches the same `[FileNode]` type.
        return ascending ? sorted : Array(sorted.reversed())
    }
}
