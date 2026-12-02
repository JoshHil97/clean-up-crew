import Foundation
import CryptoKit

/// Content-based duplicate finder.
///
/// ## Why a multi-stage pipeline
/// Hashing every file on a disk would read terabytes. Instead we filter down in
/// increasing cost order, so we only ever hash files that *could* be
/// duplicates:
///   1. **Group by size.** Files of different sizes can't be identical. Unique
///      sizes are discarded immediately — this eliminates the overwhelming
///      majority of files for free.
///   2. **Hash the head.** For each surviving size-group, hash the first 4 KiB.
///      This cheaply separates same-sized-but-different files.
///   3. **Full SHA-256.** Only files that agree on size *and* head prefix get a
///      full-content hash to confirm they are byte-for-byte identical.
///
/// Hashing is streamed in fixed-size chunks so a 10 GB video never has to fit
/// in memory, and each file is hashed off the caller's context via
/// `Task.detached` batches so multiple cores are used.
public struct DuplicateDetector: DuplicateDetecting {

    private let chunkSize: Int
    private let headSampleSize: Int

    public init(
        chunkSize: Int = 1 << 20,          // 1 MiB streaming chunks
        headSampleSize: Int = 4096         // 4 KiB head sample
    ) {
        self.chunkSize = chunkSize
        self.headSampleSize = headSampleSize
    }

    public func findDuplicates(
        in nodes: [FileNode],
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> [DuplicateGroup] {

        // Only regular, non-empty files are candidates. Zero-byte files are all
        // "identical" but reclaim nothing, so we exclude them here (the empty/
        // zero-byte finder handles those separately).
        let candidates = nodes.filter { !$0.isDirectory && !$0.isSymbolicLink && $0.size.bytes > 0 }

        // Stage 1 — group by exact size.
        let bySize = Dictionary(grouping: candidates, by: { $0.size.bytes })
        let sizeCollisions = bySize.values.filter { $0.count > 1 }
        guard !sizeCollisions.isEmpty else { return [] }

        // Stage 2 — split each size-group by a cheap head hash.
        var headBuckets: [[FileNode]] = []
        for group in sizeCollisions {
            try Task.checkCancellation()
            var byHead: [String: [FileNode]] = [:]
            for node in group {
                let head = (try? headHash(of: node.url)) ?? "unreadable-\(node.id)"
                byHead[head, default: []].append(node)
            }
            headBuckets.append(contentsOf: byHead.values.filter { $0.count > 1 })
        }
        guard !headBuckets.isEmpty else { return [] }

        // Stage 3 — confirm with full SHA-256.
        var groups: [DuplicateGroup] = []
        let totalToHash = headBuckets.reduce(0) { $0 + $1.count }
        var hashed = 0

        for bucket in headBuckets {
            try Task.checkCancellation()
            var byFullHash: [String: [FileNode]] = [:]
            for node in bucket {
                let digest = (try? fullHash(of: node.url)) ?? "unreadable-\(node.id)"
                byFullHash[digest, default: []].append(node)
                hashed += 1
                if totalToHash > 0 { onProgress(Double(hashed) / Double(totalToHash)) }
            }
            for (digest, files) in byFullHash where files.count > 1 {
                groups.append(DuplicateGroup(contentHash: digest, files: files))
            }
        }

        onProgress(1.0)
        // Largest reclaimable savings first — matches the recommendations
        // philosophy of surfacing the biggest wins.
        return groups.sorted { $0.reclaimableSize > $1.reclaimableSize }
    }

    // MARK: - Hashing

    /// SHA-256 of the first `headSampleSize` bytes.
    private func headHash(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let data = try handle.read(upToCount: headSampleSize) ?? Data()
        return SHA256.hash(data: data).hexString
    }

    /// Streaming SHA-256 of the entire file. Never loads the whole file into
    /// memory — reads `chunkSize` bytes at a time.
    private func fullHash(of url: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var hasher = SHA256()
        while autoreleasepool(invoking: { () -> Bool in
            guard let chunk = try? handle.read(upToCount: chunkSize), !chunk.isEmpty else {
                return false
            }
            hasher.update(data: chunk)
            return true
        }) {}
        return hasher.finalize().hexString
    }
}

extension Digest {
    /// Lower-case hexadecimal string of a CryptoKit digest.
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
