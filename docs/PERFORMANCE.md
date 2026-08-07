# Performance Notes

The two expensive operations are the recursive scan and content hashing for
duplicate detection. Both are engineered to stay responsive and
memory-bounded on large disks.

## Scanning (`FileSystemScanner`)

**Iterative traversal.** The walk uses an explicit work stack, not recursion, so
memory is proportional to the *frontier* (open directories) rather than tree
depth, and a pathologically deep tree can't overflow the call stack.

**Batched `stat`.** For each entry we fetch all needed attributes
(`isDirectory`, sizes, three timestamps, hidden/symlink flags) in a single
`resourceValues(forKeys:)` call, avoiding repeated syscalls per property.

**Allocated vs. logical size.** We prefer `totalFileAllocatedSize` so the
reported footprint reflects true on-disk usage (APFS clones, compression,
sparse files) and matches what the user reclaims — not the logical byte length.

**Opaque directories.** Trees that are individually uninteresting but huge
(`node_modules`, `.git`, `Pods`, `DerivedData`, `target`, `.gradle`) are sized
as a unit with a fast enumerator instead of being expanded into tens of
thousands of nodes. This is the single biggest win on developer machines.

**Cooperative cancellation & progress.** Every `progressBatchSize` (default 512)
entries the scanner checks `Task.isCancelled` and publishes a `ScanProgress`
snapshot, then `Task.yield()`s. Cancel is near-instant; progress is honest
(real counters, not a faked percentage).

**Errors as data.** An unreadable directory is recorded in
`inaccessiblePaths` and the walk continues — one permission-denied folder never
aborts a whole-disk scan.

### Cost model
Scan time is dominated by directory-enumeration syscalls, so it scales with the
number of filesystem entries, not total bytes. Opaque-directory sizing keeps the
node count low; a typical home folder with several large `node_modules` scans in
seconds rather than expanding millions of files.

## Duplicate detection (`DuplicateDetector`)

Hashing every file would read the entire disk. Instead a three-stage funnel
ensures we only ever fully hash genuine candidates:

1. **Group by exact size** — O(n), no I/O. Unique sizes are discarded
   immediately, eliminating the vast majority of files for free.
2. **Head hash (4 KiB)** — cheap SHA-256 of the first 4 KiB splits same-sized
   files that merely collide on length.
3. **Full SHA-256** — only files agreeing on size *and* head prefix are fully
   hashed to confirm byte-for-byte identity.

**Streaming hashes.** Full hashing reads the file in 1 MiB chunks via a
`FileHandle`, wrapped in `autoreleasepool`, so a 10 GB file is hashed with ~1 MiB
of resident memory, never loaded whole.

**Ordering by payoff.** Results are sorted by reclaimable size so the biggest
wins surface first.

### Why SHA-256
Collision resistance matters when the decision is "delete this copy". SHA-256 is
cryptographically strong, so a full-hash match is treated as identical content
without a byte-by-byte re-compare. (A future optimisation could add an optional
final `memcmp` for the truly paranoid; the size+head+SHA funnel already makes a
false positive astronomically unlikely.)

## UI responsiveness

- Engine work runs inside actors; only immutable snapshots hop to `@MainActor`.
- The dashboard shows real OS capacity figures instantly (a cheap
  `URLResourceValues` read) while the category breakdown fills in from the scan.
- A single shared `ScanStore` means the disk is walked **once** and every screen
  reads the same tree — no per-tab rescans.

## Future performance work
- Concurrent hashing across cores via a bounded `TaskGroup` (head/full stages).
- Incremental/indexed rescans that only re-walk changed directories (FSEvents).
- Persisted scan cache so relaunch is instant.
