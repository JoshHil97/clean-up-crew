import Foundation

/// The engine is defined entirely in terms of protocols so that:
///   * view models depend on abstractions, not concrete file-system code
///     (Dependency Inversion),
///   * every service can be replaced with an in-memory fake in tests, and
///   * alternate back-ends (e.g. a sandboxed XPC helper) can be dropped in
///     without touching the UI.

/// Streams a recursive scan as async progress updates, then returns a result.
public protocol FileSystemScanning: Sendable {
    /// Scans `configuration.root`, emitting progress. Honours task
    /// cancellation and never throws for individual unreadable entries —
    /// those are collected into `ScanResult.inaccessiblePaths`.
    func scan(
        _ configuration: ScanConfiguration,
        onProgress: @Sendable @escaping (ScanProgress) -> Void
    ) async throws -> ScanResult
}

/// Reports mounted volumes and the high-level storage breakdown.
public protocol StorageInspecting: Sendable {
    func mountedVolumes() throws -> [VolumeInfo]
    func overview(for volume: VolumeInfo) async throws -> StorageOverview
}

/// Assigns a `FileCategory` to a file.
public protocol FileCategorizing: Sendable {
    func category(for url: URL, isDirectory: Bool) -> FileCategory
}

/// Decides whether a given node may be offered for cleaning.
public protocol SafetyEvaluating: Sendable {
    func evaluate(_ url: URL) -> SafetyVerdict
}

/// Finds groups of identical files.
public protocol DuplicateDetecting: Sendable {
    func findDuplicates(
        in nodes: [FileNode],
        onProgress: @Sendable @escaping (Double) -> Void
    ) async throws -> [DuplicateGroup]
}

/// Performs the actual reclamation (trash / delete) with safety enforced.
public protocol CleaningExecuting: Sendable {
    func perform(_ plan: CleaningPlan) async -> CleaningReport
}

/// Produces prioritised, human-readable savings suggestions.
public protocol RecommendationProducing: Sendable {
    func recommendations(from result: ScanResult) -> [Recommendation]
}
