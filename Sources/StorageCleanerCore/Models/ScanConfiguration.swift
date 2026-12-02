import Foundation

/// Everything the scanner needs to know before it walks a tree.
///
/// Kept as an immutable value type so a scan is fully described by its inputs
/// and can be logged, replayed, or diffed. Defaults are deliberately safe and
/// conservative.
public struct ScanConfiguration: Sendable {

    /// The root the scan starts from.
    public let root: URL

    /// Absolute paths (or prefixes) that must never be descended into. Merged
    /// with the built-in system protections in `ProtectedPaths`.
    public let ignoredPaths: Set<String>

    /// File extensions to skip entirely (lower-cased, without the dot).
    public let ignoredExtensions: Set<String>

    /// When false, dotfiles and hidden-flagged files are not reported.
    public let includeHidden: Bool

    /// When false, symlinks are recorded but never followed — the safe default
    /// that prevents cycles and prevents a scan of `/Users` from wandering into
    /// `/System` through a link.
    public let followSymlinks: Bool

    /// Directories whose subtree we don't recurse into but still size as a unit
    /// (e.g. `node_modules`, `.git`). Sizing-without-descending keeps large,
    /// uninteresting trees fast while still reporting their footprint.
    public let opaqueDirectoryNames: Set<String>

    /// Cooperative batch size: after this many entries the scanner yields to
    /// check for cancellation and publish progress. Tuned for responsiveness.
    public let progressBatchSize: Int

    public init(
        root: URL,
        ignoredPaths: Set<String> = [],
        ignoredExtensions: Set<String> = [],
        includeHidden: Bool = true,
        followSymlinks: Bool = false,
        opaqueDirectoryNames: Set<String> = ScanConfiguration.defaultOpaqueDirectories,
        progressBatchSize: Int = 512
    ) {
        self.root = root
        self.ignoredPaths = ignoredPaths
        self.ignoredExtensions = ignoredExtensions
        self.includeHidden = includeHidden
        self.followSymlinks = followSymlinks
        self.opaqueDirectoryNames = opaqueDirectoryNames
        self.progressBatchSize = progressBatchSize
    }

    /// Directories that are almost always more useful as a single sized unit
    /// than as thousands of individual entries.
    public static let defaultOpaqueDirectories: Set<String> = [
        "node_modules", ".git", "Pods", "DerivedData",
        ".venv", "venv", "target", ".gradle"
    ]

    /// True if `url` should be skipped based on this configuration.
    public func shouldIgnore(_ url: URL) -> Bool {
        if ignoredPaths.contains(url.path) { return true }
        for prefix in ignoredPaths where url.path.hasPrefix(prefix + "/") {
            return true
        }
        let ext = url.pathExtension.lowercased()
        if !ext.isEmpty, ignoredExtensions.contains(ext) { return true }
        return false
    }
}
