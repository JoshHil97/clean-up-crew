import Foundation

/// Recursive, cancellable, memory-conscious file-system scanner.
///
/// ## Design
/// * **Iterative, not recursive** — the walk uses an explicit stack so a deep
///   tree can't blow the call stack, and memory stays proportional to the
///   frontier rather than the tree.
/// * **Cooperative cancellation** — `Task.checkCancellation()` is polled every
///   `progressBatchSize` entries so a scan stops promptly when the user hits
///   Cancel.
/// * **Errors are data** — an unreadable directory (permissions, a drive that
///   was unplugged mid-scan) is recorded in `inaccessiblePaths`, never thrown.
///   A single bad folder must not abort a full-disk scan.
/// * **`actor`** — the mutable counters are isolated so progress can be sampled
///   safely while the walk runs.
///
/// The scanner intentionally does not hash file contents or categorise; those
/// are separate, composable passes (`DuplicateDetector`, `FileCategorizer`) so
/// each stays single-responsibility and independently testable.
public actor FileSystemScanner: FileSystemScanning {

    private let fileManager: FileManager
    private let categorizer: FileCategorizing

    public init(
        fileManager: FileManager = .default,
        categorizer: FileCategorizing = FileCategorizer()
    ) {
        self.fileManager = fileManager
        self.categorizer = categorizer
    }

    /// Keys we fetch in one `resourceValues` call per entry — batching avoids
    /// repeated `stat` syscalls.
    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey, .isSymbolicLinkKey, .isHiddenKey,
        .fileAllocatedSizeKey, .totalFileAllocatedSizeKey, .fileSizeKey,
        .creationDateKey, .contentModificationDateKey, .contentAccessDateKey
    ]

    public func scan(
        _ configuration: ScanConfiguration,
        onProgress: @Sendable @escaping (ScanProgress) -> Void
    ) async throws -> ScanResult {

        let start = Date()
        var filesScanned = 0
        var directoriesScanned = 0
        var bytes = ByteCount.zero
        var inaccessible: [String] = []
        var sinceLastYield = 0

        let rootNode = try makeNode(for: configuration.root, configuration: configuration)
            ?? FileNode(url: configuration.root,
                        name: configuration.root.lastPathComponent,
                        isDirectory: true)

        // Explicit work stack of (directory node) pairs to expand.
        var stack: [FileNode] = rootNode.isDirectory ? [rootNode] : []

        while let dir = stack.popLast() {
            try Task.checkCancellation()

            let contents: [URL]
            do {
                contents = try fileManager.contentsOfDirectory(
                    at: dir.url,
                    includingPropertiesForKeys: Array(Self.resourceKeys),
                    options: configuration.includeHidden ? [] : [.skipsHiddenFiles]
                )
            } catch {
                // Permission denied / vanished. Record and move on.
                inaccessible.append(dir.url.path)
                Log.scanning.debug("Skipping unreadable directory: \(dir.url.path, privacy: .public)")
                continue
            }

            directoriesScanned += 1

            for childURL in contents {
                if configuration.shouldIgnore(childURL) { continue }
                guard let child = try makeNode(for: childURL, configuration: configuration) else {
                    inaccessible.append(childURL.path)
                    continue
                }

                child.parent = dir
                dir.children.append(child)

                if child.isDirectory && !child.isSymbolicLink {
                    let isOpaque = configuration.opaqueDirectoryNames.contains(child.name)
                    if isOpaque {
                        // Size the opaque tree as a unit without descending.
                        let (opaqueBytes, opaqueFiles) = try directorySize(of: child.url, configuration: configuration)
                        child.size = opaqueBytes
                        child.fileCount = opaqueFiles
                        filesScanned += opaqueFiles
                        bytes += opaqueBytes
                    } else {
                        stack.append(child)
                    }
                } else {
                    filesScanned += 1
                    bytes += child.size
                }

                sinceLastYield += 1
                if sinceLastYield >= configuration.progressBatchSize {
                    sinceLastYield = 0
                    try Task.checkCancellation()
                    let snapshot = ScanProgress(
                        filesScanned: filesScanned,
                        directoriesScanned: directoriesScanned,
                        bytesAccumulated: bytes,
                        currentPath: childURL.path
                    )
                    onProgress(snapshot)
                    await Task.yield()   // keep the actor cooperative
                }
            }
        }

        // Roll sizes and counts up the tree so every directory reflects its
        // subtree. Done once, bottom-up, after the walk.
        rollUpSizes(rootNode)

        onProgress(ScanProgress(
            filesScanned: filesScanned,
            directoriesScanned: directoriesScanned,
            bytesAccumulated: rootNode.size,
            currentPath: nil
        ))

        return ScanResult(
            root: rootNode,
            filesScanned: filesScanned,
            directoriesScanned: directoriesScanned,
            inaccessiblePaths: inaccessible,
            duration: Date().timeIntervalSince(start)
        )
    }

    // MARK: - Node construction

    /// Builds a `FileNode` from a URL's resource values. Returns `nil` if the
    /// entry can't be stat'd (caller records it as inaccessible).
    private func makeNode(for url: URL, configuration: ScanConfiguration) throws -> FileNode? {
        guard let values = try? url.resourceValues(forKeys: Self.resourceKeys) else {
            return nil
        }
        let isDir = values.isDirectory ?? false
        let isLink = values.isSymbolicLink ?? false

        // Prefer allocated size (actual on-disk footprint, incl. APFS clones /
        // compression) and fall back to logical size.
        let sizeBytes = Int64(
            values.totalFileAllocatedSize
            ?? values.fileAllocatedSize
            ?? values.fileSize
            ?? 0
        )

        let node = FileNode(
            url: url,
            name: url.lastPathComponent,
            isDirectory: isDir,
            isSymbolicLink: isLink,
            isHidden: values.isHidden ?? false,
            size: isDir ? .zero : ByteCount(sizeBytes),
            fileCount: isDir ? 0 : 1,
            createdAt: values.creationDate,
            modifiedAt: values.contentModificationDate,
            lastAccessedAt: values.contentAccessDate
        )
        node.category = categorizer.category(for: url, isDirectory: isDir)
        return node
    }

    /// Fast, non-tree-building size of an opaque directory using an enumerator.
    /// Errors are swallowed per-entry so a partial read still yields a useful
    /// figure.
    private func directorySize(of url: URL, configuration: ScanConfiguration) throws -> (ByteCount, Int) {
        var total = ByteCount.zero
        var count = 0
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: configuration.followSymlinks ? [] : [.skipsPackageDescendants]
        ) else { return (.zero, 0) }

        var polled = 0
        for case let child as URL in enumerator {
            polled += 1
            if polled % configuration.progressBatchSize == 0 {
                try Task.checkCancellation()
            }
            guard let v = try? child.resourceValues(
                forKeys: [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
            ) else { continue }
            if v.isRegularFile == true {
                total += ByteCount(Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0))
                count += 1
            }
        }
        return (total, count)
    }

    /// Post-order roll-up of subtree size and file counts.
    private func rollUpSizes(_ node: FileNode) {
        guard node.isDirectory, !node.children.isEmpty else { return }
        var total = ByteCount.zero
        var count = 0
        for child in node.children {
            if child.isDirectory && child.children.isEmpty && child.size.bytes > 0 {
                // Opaque directory already sized; keep as-is.
            } else if child.isDirectory {
                rollUpSizes(child)
            }
            total += child.size
            count += child.fileCount
        }
        node.size = total
        node.fileCount = count
    }
}
