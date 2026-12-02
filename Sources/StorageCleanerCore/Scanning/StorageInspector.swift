import Foundation

/// Reports mounted volumes and builds the dashboard's category breakdown.
///
/// Volume capacity comes straight from the OS (`URLResourceValues`) — fast and
/// exact. The category breakdown is derived from a scan of the volume, folding
/// every node into its `FileCategory` bucket. Separating capacity (cheap, OS
/// truth) from the breakdown (expensive, derived) means the dashboard can show
/// real free/used numbers instantly and fill in the breakdown as the scan
/// completes.
public struct StorageInspector: StorageInspecting {

    private let scanner: FileSystemScanning

    // `FileManager` is not `Sendable`, so a `Sendable` service must not *store*
    // one. `FileManager.default` is a process-wide singleton and is accessed
    // inline instead.
    private var fileManager: FileManager { .default }

    public init(scanner: FileSystemScanning = FileSystemScanner()) {
        self.scanner = scanner
    }

    private static let volumeKeys: Set<URLResourceKey> = [
        .volumeNameKey,
        .volumeTotalCapacityKey,
        .volumeAvailableCapacityForImportantUsageKey,
        .volumeAvailableCapacityKey,
        .volumeIsRemovableKey,
        .volumeIsInternalKey,
        .volumeIsLocalKey
    ]

    public func mountedVolumes() throws -> [VolumeInfo] {
        let urls = fileManager.mountedVolumeURLs(
            includingResourceValuesForKeys: Array(Self.volumeKeys),
            options: [.skipHiddenVolumes]
        ) ?? []

        return urls.compactMap { url -> VolumeInfo? in
            guard let v = try? url.resourceValues(forKeys: Self.volumeKeys) else { return nil }
            let total = Int64(v.volumeTotalCapacity ?? 0)
            guard total > 0 else { return nil }   // skip pseudo-volumes

            // "Available for important usage" reflects what the user can
            // actually reclaim (accounts for purgeable space) and matches the
            // figure Finder shows; fall back to raw available.
            let available = Int64(
                v.volumeAvailableCapacityForImportantUsage
                ?? Int64(v.volumeAvailableCapacity ?? 0)
            )
            let isLocal = v.volumeIsLocal ?? true

            return VolumeInfo(
                url: url,
                name: v.volumeName ?? url.lastPathComponent,
                totalCapacity: ByteCount(total),
                availableCapacity: ByteCount(available),
                isRemovable: v.volumeIsRemovable ?? false,
                isInternal: v.volumeIsInternal ?? isLocal,
                isNetwork: !(isLocal)
            )
        }
    }

    public func overview(for volume: VolumeInfo) async throws -> StorageOverview {
        // A category breakdown for an entire volume would take minutes; the
        // dashboard scans the user's home directory (where reclaimable space
        // overwhelmingly lives) and reports that. The capacity figures remain
        // whole-volume truth from the OS.
        let root = fileManager.homeDirectoryForCurrentUser
        let config = ScanConfiguration(root: root, includeHidden: true)
        let result = try await scanner.scan(config, onProgress: { _ in })

        var totals: [FileCategory: (ByteCount, Int)] = [:]
        for node in result.root.flattened() where !node.isDirectory {
            let category = node.category ?? .other
            var entry = totals[category] ?? (.zero, 0)
            entry.0 += node.size
            entry.1 += 1
            totals[category] = entry
        }

        let usage = totals.map { CategoryUsage(category: $0.key, size: $0.value.0, itemCount: $0.value.1) }
        return StorageOverview(volume: volume, categoryUsage: usage)
    }
}
